module TinyAgent
  # Tokens one model call used, as the provider reports them. Prompt-cache
  # tokens are not counted: they are billed at other rates.
  Usage = Data.define(:input_tokens, :output_tokens) do
    def self.none
      new(input_tokens: 0, output_tokens: 0)
    end

    # In dollars, to a hundredth of a cent, at the prices per million tokens
    # given to TinyAgent.configure(pricing:); nil without them.
    def cost
      pricing = TinyAgent.pricing or return
      ((input_tokens * pricing[:input_tokens] + output_tokens * pricing[:output_tokens]) / 1_000_000.0).round(4)
    end
  end
end
