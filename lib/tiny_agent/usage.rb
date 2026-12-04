module TinyAgent
  # Tokens one model call used, as the provider reports them. Usages add up,
  # so a Trace can total the calls of a question. Prompt-cache tokens are not
  # counted: they are billed at other rates, which Pricing does not model.
  Usage = Data.define(:input_tokens, :output_tokens) do
    def self.none
      new(input_tokens: 0, output_tokens: 0)
    end

    def +(other)
      Usage.new(input_tokens: input_tokens + other.input_tokens, output_tokens: output_tokens + other.output_tokens)
    end

    def total
      input_tokens + output_tokens
    end
  end
end
