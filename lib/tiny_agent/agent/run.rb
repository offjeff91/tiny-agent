module TinyAgent
  class Agent
    # One execution of the loop for one question: talks to the model until it
    # stops asking for tools, then turns the last response into a Result.
    #
    # messages holds the history in the gem's own format, one hash per message:
    #   {role: :user, text:}
    #   {role: :assistant, text:, tool_calls: [ToolCall]}
    #   {role: :tool, results: [ToolResult]}
    class Run
      # The messages sent so far and the number of model calls, for inspection.
      attr_reader :messages, :turns

      def initialize(question, llm:, toolbox:, max_calls:)
        @llm = llm
        @toolbox = toolbox
        @max_calls = max_calls
        @messages = [{role: :user, text: question}]
        @turns = 0
      end

      def call
        response = send_message
        while expecting_tool?(response)
          return Result.new(status: :turn_limit, text: "") if turns >= max_calls
          add_tool_turn(response, run_tools(response))
          response = send_message
        end
        Result.from(response)
      end

      private

      attr_reader :llm, :toolbox, :max_calls

      def send_message
        @turns += 1
        llm.chat(messages:, tools: toolbox.definitions)
      end

      def expecting_tool?(response)
        response.stop == :tool_use
      end

      def run_tools(response)
        response.tool_calls.map { |call| toolbox.find(call.name).result_for(call) }
      end

      # Records the model's tool calls and the message that answers them.
      def add_tool_turn(response, tool_results)
        messages << {role: :assistant, text: response.text, tool_calls: response.tool_calls}
        messages << {role: :tool, results: tool_results}
      end
    end
  end
end
