module TinyAgent
  class Trace
    # What the app pays per million tokens, from its own configuration: prices
    # change and differ by model, so the gem does not ship a table of them.
    #
    #   Pricing.new(input_per_million: 3.0, output_per_million: 15.0)
    Pricing = Data.define(:input_per_million, :output_per_million) do
      def cost(usage)
        (usage.input_tokens * input_per_million + usage.output_tokens * output_per_million) / 1_000_000.0
      end
    end
  end
end
