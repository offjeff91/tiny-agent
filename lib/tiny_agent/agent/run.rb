module TinyAgent
  class Agent
    # The loop for one question: ask the model, run the tools it asks for,
    # repeat until it answers. Each limit is a module in run/, prepended here.
    # messages: {role: :user, text:}, {role: :assistant, text:, tool_calls:},
    # {role: :tool, results:}.
    class Run
      # Read from the bottom up: the last one prepended runs first.
      prepend Deadline     # 75 s for the whole question; each model call gets the time left
      prepend BusyRetry    # a busy model is asked again, within the deadline
      prepend TurnLimit    # max_calls model calls at most
      prepend ResultCap    # each tool result cut to 12,000 bytes

      attr_reader :messages, :turns

      def initialize(question, llm:, toolbox:, limits: Limits.new, history: [], clock: Clock)
        @llm = llm
        @toolbox = toolbox
        @limits = limits
        @clock = clock
        @question = question
        @history_size = history.size
        @messages = history + [{role: :user, text: question}]
        @turns = 0
      end

      def call
        catch(:stop) do
          response = ask_model
          while expecting_tool?(response)
            add_tool_turn(response, run_tools(response))
            response = ask_model
          end
          conclude(response)
        end
      end

      private

      attr_reader :llm, :toolbox, :limits, :clock

      # Hooks for the limits: ask_model, chat, chat_options, run_tools, run_tool.
      def ask_model = send_message

      def send_message
        @turns += 1
        chat
      end

      def chat = llm.chat(messages:, tools: toolbox.definitions, **chat_options)

      def chat_options = {}

      def run_tools(response) = response.tool_calls.map { |call| run_tool(call) }

      def run_tool(call) = toolbox.find(call.name).result_for(call)

      def stop(status) = throw(:stop, Result.new(status:, text: ""))

      def conclude(response)
        add_answer(response) if response.stop == :done
        Result.from(response)
      end

      def expecting_tool?(response)
        response.stop == :tool_use
      end

      def add_tool_turn(response, tool_results)
        messages << {role: :assistant, text: response.text, tool_calls: response.tool_calls}
        messages << {role: :tool, results: tool_results}
      end

      def add_answer(response)
        messages << {role: :assistant, text: response.text, tool_calls: []}
      end
    end
  end
end
