module TinyAgent
  # The messages of a question's history, one type per role. An adapter
  # translates each to its API.
  module Message
    # What the user asked.
    User = Data.define(:text)

    # What the model said, and the tools it asked for.
    Assistant = Data.define(:text, :tool_calls) do
      def initialize(text: "", tool_calls: [])
        super
      end
    end

    # What the tools answered, one ToolResult per ToolCall of the Assistant before it.
    Tool = Data.define(:results)
  end
end
