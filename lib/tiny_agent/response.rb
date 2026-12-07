module TinyAgent
  # What a provider adapter returns for one model call, in the gem's own terms.
  # stop is :tool_use, :done, :truncated, :refused, or :other for anything else.
  # usage is the tokens the call used; an adapter that cannot tell leaves none.
  Response = Data.define(:stop, :text, :tool_calls, :usage) do
    def initialize(stop:, text: "", tool_calls: [], usage: Usage.none)
      super
    end
  end
end
