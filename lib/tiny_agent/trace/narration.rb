module TinyAgent
  # Tells every question asked inside a block, whoever asked it:
  #
  #   narration = TinyAgent.narrate do
  #     TinyAgent.agent.ask("What is my balance?")
  #     TinyAgent.agent.ask("How much did I spend on rent?")
  #   end
  #
  #   puts narration   # the story of each question, then the totals
  #   narration.value  # what the block returned
  #
  # The code in the block needs no setting: every Run publishes its trace
  # when it ends (Storytelling::Narrator), and the block listens
  # (Storytelling.listen).
  def self.narrate
    value = nil
    heard = Storytelling.listen { value = yield }
    Trace::Narration.new(heard.grep(Trace), value:)
  end

  class Trace
    # The traces of the questions asked inside one narrate block, and the
    # block's value.
    class Narration
      include Storytelling::Format

      attr_reader :traces, :value

      def initialize(traces, value: nil)
        @traces = traces
        @value = value
      end

      def duration
        traces.sum { |trace| trace.duration || 0 }
      end

      def usage
        traces.map(&:usage).reduce(Usage.none, :+)
      end

      # nil when no question had pricing.
      def cost
        costs = traces.filter_map(&:cost)
        costs.sum unless costs.empty?
      end

      def to_s
        return "No questions were asked." if traces.empty?
        [*traces.map(&:story), totals].join("\n\n")
      end

      private

      def totals
        parts = ["In total: #{plural(traces.size, "question")}", seconds(duration), "#{number(usage.total)} tokens"]
        parts << format("cost $%.4f", cost) if cost
        "#{parts.join(", ")}."
      end
    end
  end
end
