module TinyAgent
  # stop is :tool_use, :done, :truncated, :refused or :other.
  Response = Data.define(:stop, :text, :tool_calls, :usage) do
    def initialize(stop:, text: "", tool_calls: [], usage: Usage.none)
      super
    end

    def tool_use? = stop == :tool_use
  end
end
