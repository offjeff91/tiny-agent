require "logger"

module Storytelling
  module Recorders
    # Writes the story of each subject to a Logger, as one entry: info, or
    # warn when the subject answers ok? with false. tag, when given, starts
    # the entry, so its lines are easy to find in a shared log.
    class Log
      def initialize(logger = ::Logger.new($stdout), tag: nil)
        @logger = logger
        @tag = tag
      end

      def record(subject)
        level = (subject.respond_to?(:ok?) && !subject.ok?) ? :warn : :info
        @logger.public_send(level, [@tag && "[#{@tag}]", subject.story].compact.join("\n"))
      end
    end
  end
end
