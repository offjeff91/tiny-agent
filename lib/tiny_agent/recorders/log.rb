require "logger"

module TinyAgent
  module Recorders
    # Writes the story of each trace to a Logger, as one entry: info when
    # the question ended :ok, warn otherwise.
    class Log
      def initialize(logger = ::Logger.new($stdout))
        @logger = logger
      end

      def record(trace)
        level = (trace.status == :ok) ? :info : :warn
        @logger.public_send(level, "[tiny_agent]\n#{trace.story}")
      end
    end
  end
end
