require "json"
require "fileutils"
require "time"

module Storytelling
  module Recorders
    # Saves each subject as one line of JSON in a file, and reads them back:
    #
    #   {"recorded_at":"2026-12-04T10:00:00.000000Z","record":{...subject.to_h...}}
    #
    # With keep_for (in days), every save also deletes the lines recorded
    # longer ago than that; without it, the file only grows. records reads
    # them back, each hash (with symbol keys) passed to load if given:
    #
    #   recorder = JsonLines.new("log/orders.jsonl", keep_for: 7, load: Order.method(:from_h))
    #   recorder.records.last
    #
    # Each save rewrites the file through a temporary one, so a reader never
    # sees half a file. A lock keeps the threads of one process from saving
    # at once; several processes writing the same file are not coordinated.
    # clock is for tests: anything with call returning the current Time.
    class JsonLines
      SECONDS_PER_DAY = 86_400

      attr_reader :path

      def initialize(path, keep_for: nil, load: nil, clock: -> { Time.now })
        @path = path.to_s
        @keep_for = keep_for
        @load = load
        @clock = clock
        @lock = Mutex.new
      end

      def record(subject)
        @lock.synchronize do
          now = @clock.call
          kept = saved_lines.select { |line| recent?(line, now) }
          write(kept + [{recorded_at: now.utc.iso8601(6), record: subject.to_h}])
        end
      end

      # Every saved record, oldest first.
      def records
        saved_lines.map { |line| @load ? @load.call(line[:record]) : line[:record] }
      end

      private

      def saved_lines
        return [] unless File.exist?(path)
        File.readlines(path, chomp: true).reject(&:empty?).map { |line| JSON.parse(line, symbolize_names: true) }
      end

      def recent?(line, now)
        return true if @keep_for.nil?
        Time.iso8601(line[:recorded_at]) >= now - @keep_for * SECONDS_PER_DAY
      end

      def write(lines)
        FileUtils.mkdir_p(File.dirname(path))
        temporary = "#{path}.tmp"
        File.write(temporary, lines.map { |line| "#{JSON.generate(line)}\n" }.join)
        File.rename(temporary, path)
      end
    end
  end
end
