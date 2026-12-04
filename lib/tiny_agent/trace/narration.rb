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
  # when it ends (Storytelling::Narrator), and narrate listens for traces
  # (Storytelling::Narration).
  def self.narrate(&block)
    Trace::Narration.narrate(only: Trace, &block)
  end

  class Trace
    # Storytelling's Narration of the traces heard in a block, with the
    # questions' totals: time, tokens and cost.
    class Narration < Storytelling::Narration
      include Storytelling::Format

      def traces = subjects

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

      private

      def summary
        parts = ["In total: #{plural(traces.size, "question")}", seconds(duration), "#{number(usage.total)} tokens"]
        parts << format("cost $%.4f", cost) if cost
        "#{parts.join(", ")}."
      end

      def nothing_told = "No questions were asked."
    end
  end
end
