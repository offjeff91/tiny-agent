module TinyAgent
  class Agent
    # One execution of the loop for one question: talks to the model until it
    # stops asking for tools, then turns the last response into a Result.
    class Run
      # The messages sent so far and the number of model calls, for inspection.
      attr_reader :messages, :turns

      def initialize(question, client:, model:, toolbox:, max_tokens:, max_turns:)
        @client = client
        @model = model
        @toolbox = toolbox
        @max_tokens = max_tokens
        @max_turns = max_turns
        @messages = [{role: "user", content: question}]
        @turns = 0
      end

      def call
        response = send_message
        while expecting_tool?(response)
          return Result.new(status: :turn_limit, text: "") if turns >= max_turns
          add_tool_turn(response, run_tools(response))
          response = send_message
        end
        Result.from(response)
      end

      private

      attr_reader :client, :model, :toolbox, :max_tokens, :max_turns

      def send_message
        @turns += 1
        client.messages.create(model:, max_tokens:, tools: toolbox.definitions, messages:)
      end

      def expecting_tool?(response)
        response.stop_reason == :tool_use
      end

      def run_tools(response)
        calls = response.content.select { |block| block.type == :tool_use }
        calls.map { |call| toolbox.find(call.name).result_for(call) }
      end

      # Records the model's tool_use response and the user turn that answers it.
      def add_tool_turn(response, tool_results)
        messages << {role: "assistant", content: response.content}
        messages << {role: "user", content: tool_results}
      end
    end
  end
end
