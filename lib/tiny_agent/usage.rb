module TinyAgent
  # Prompt-cache tokens are left out: they are billed at other rates.
  Usage = Data.define(:input_tokens, :output_tokens) do
    def self.none
      new(input_tokens: 0, output_tokens: 0)
    end

    # Dollars, from TinyAgent.pricing; nil without it.
    def cost
      pricing = TinyAgent.pricing or return
      ((input_tokens * pricing[:input_tokens] + output_tokens * pricing[:output_tokens]) / 1_000_000.0).round(4)
    end
  end
end
