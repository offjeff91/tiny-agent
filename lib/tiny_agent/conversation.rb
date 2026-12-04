module TinyAgent
  # The messages of one question, in the shape the Messages API expects.
  class Conversation
    attr_reader :messages

    def initialize(question)
      @messages = [{role: "user", content: question}]
    end

    # Records the model's tool_use response and the user turn that answers it.
    def add_tool_turn(response, tool_results)
      messages << {role: "assistant", content: response.content}
      messages << {role: "user", content: tool_results}
    end
  end
end
