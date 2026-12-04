module TinyAgent
  # Tokens one model call used, as the provider reports them. Prompt-cache
  # tokens are not counted: they are billed at other rates.
  Usage = Data.define(:input_tokens, :output_tokens) do
    def self.none
      new(input_tokens: 0, output_tokens: 0)
    end
  end
end
