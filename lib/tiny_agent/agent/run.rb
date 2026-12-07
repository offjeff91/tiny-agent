module TinyAgent
  class Agent
    # One question: ask the model, run the tools it asks for, repeat until it
    # answers. Each limit, in run/, wraps one of the hooks below: ask_model,
    # chat, run_tools, run_tool.
    # messages are Message::User, Message::Assistant and Message::Tool.
    class Run
      extend Forwardable

      # The last one prepended runs first.
      prepend Deadline
      prepend BusyRetry
      prepend TurnLimit
      prepend ResultCap

      attr_reader :messages, :turns

      def initialize(question, setup:, history: [])
        @setup = setup
        @question = question
        @history_size = history.size
        @messages = history + [Message::User.new(text: question)]
        @turns = 0
      end

      def call
        catch(:stop) do
          response = ask_model
          while response.tool_use?
            add_tool_turn(response, run_tools(response))
            response = ask_model
          end
          conclude(response)
        end
      end

      private

      def_delegators :@setup, :llm, :toolbox, :limits, :clock

      def ask_model
        @turns += 1
        chat
      end

      def chat(**options) = llm.chat(messages:, tools: toolbox.definitions, **options)

      def run_tools(response) = response.tool_calls.map { |call| run_tool(call) }

      def run_tool(call) = toolbox.find(call.name).result_for(call)

      def stop(status) = throw(:stop, Result.new(status:, text: ""))

      def add_tool_turn(response, results)
        messages << Message::Assistant.new(text: response.text, tool_calls: response.tool_calls)
        messages << Message::Tool.new(results:)
      end

      def conclude(response)
        messages << Message::Assistant.new(text: response.text) if response.stop == :done
        Result.from(response)
      end
    end
  end
end
