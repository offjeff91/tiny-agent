require "json"
require "fileutils"
require "time"

module TinyAgent
  module Recorders
    # Saves each trace as one line of JSON in a file, and reads them back.
    # With keep_for (in days), every save also deletes the traces that
    # started longer ago than that; without it, the file only grows.
    #
    #   recorder = TinyAgent::Recorders::JsonLines.new("log/tiny_agent.jsonl", keep_for: 7)
    #   recorder.traces.last.story
    #
    # Each save rewrites the file through a temporary one, so a reader never
    # sees half a file. A lock keeps the threads of one process from saving
    # at once; several processes writing the same file are not coordinated.
    # clock is for tests: anything with call returning the current Time.
    class JsonLines
      SECONDS_PER_DAY = 86_400

      attr_reader :path

      def initialize(path, keep_for: nil, clock: -> { Time.now })
        @path = path.to_s
        @keep_for = keep_for
        @clock = clock
        @lock = Mutex.new
      end

      def record(trace)
        @lock.synchronize do
          kept = saved_hashes.select { |hash| recent?(hash) }
          write(kept + [trace.to_h])
        end
      end

      # Every saved trace, oldest first.
      def traces
        saved_hashes.map { |hash| Trace.from_h(hash) }
      end

      private

      def saved_hashes
        return [] unless File.exist?(path)
        File.readlines(path, chomp: true).reject(&:empty?).map { |line| JSON.parse(line, symbolize_names: true) }
      end

      def recent?(hash)
        return true if @keep_for.nil?
        Time.iso8601(hash[:started_at]) >= @clock.call - @keep_for * SECONDS_PER_DAY
      end

      def write(hashes)
        FileUtils.mkdir_p(File.dirname(path))
        temporary = "#{path}.tmp"
        File.write(temporary, hashes.map { |hash| "#{JSON.generate(hash)}\n" }.join)
        File.rename(temporary, path)
      end
    end
  end
end
