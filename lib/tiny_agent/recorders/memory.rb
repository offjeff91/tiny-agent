module TinyAgent
  module Recorders
    # Keeps the last limit traces in memory, oldest first.
    #
    #   memory = TinyAgent::Recorders::Memory.new
    #   TinyAgent.configure(..., recorders: [memory])
    #   TinyAgent.agent.ask("How much did I spend on rent?")
    #   puts memory.last.story
    class Memory
      attr_reader :traces

      def initialize(limit: 100)
        @limit = limit
        @traces = []
      end

      def record(trace)
        traces << trace
        traces.shift while traces.size > @limit
      end

      def last
        traces.last
      end
    end
  end
end
