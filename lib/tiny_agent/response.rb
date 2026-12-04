module TinyAgent
  # What a provider adapter returns for one model call, in the gem's own terms.
  # stop is :tool_use, :done, :truncated, :refused, or :other for anything else.
  Response = Data.define(:stop, :text, :tool_calls) do
    def initialize(stop:, text: "", tool_calls: [])
      super
    end
  end

  # One tool the model asked to run.
  ToolCall = Data.define(:id, :name, :input)

  # The answer to one ToolCall. error is true when the tool failed or does not exist.
  ToolResult = Data.define(:tool_call_id, :content, :error) do
    def initialize(tool_call_id:, content:, error: false)
      super
    end
  end
end
