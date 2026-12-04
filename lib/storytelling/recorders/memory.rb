module Storytelling
  module Recorders
    # Keeps the last limit subjects in memory, oldest first.
    #
    #   memory = Storytelling::Recorders::Memory.new
    #   ...record into it...
    #   puts memory.last.story
    class Memory
      attr_reader :records

      def initialize(limit: 100)
        @limit = limit
        @records = []
      end

      def record(subject)
        records << subject
        records.shift while records.size > @limit
      end

      def last
        records.last
      end
    end
  end
end
