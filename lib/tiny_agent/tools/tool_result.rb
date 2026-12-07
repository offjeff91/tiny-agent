module TinyAgent
  # The answer to one ToolCall. error is true when the tool failed or does not exist.
  ToolResult = Data.define(:tool_call_id, :content, :error) do
    def initialize(tool_call_id:, content:, error: false)
      super
    end
  end
end
