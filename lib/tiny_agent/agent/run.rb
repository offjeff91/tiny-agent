module TinyAgent
  class Agent
    # One question: ask the model, run the tools it asks for, repeat until it
    # answers. Each limit, in run/, wraps one of the hooks below: ask_model,
    # chat, run_tools, run_tool.
    class Run
      extend Forwardable

      # The last one prepended runs first.
      prepend Deadline
      prepend BusyRetry
      prepend TurnLimit
      prepend ResultCap

      attr_reader :history, :turns

      def initialize(question, setup:, history: History.new)
        @setup = setup
        @question = question
        @history_size = history.size
        @history = history.ask(question)
        @turns = 0
      end

      def messages = history.to_a

      def call
        catch(:stop) do
          response = ask_model
          while response.tool_use?
            @history = history.tool_turn(response, run_tools(response))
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

      def conclude(response)
        @history = history.answer(response) if response.stop == :done
        Result.from(response)
      end
    end
  end
end
