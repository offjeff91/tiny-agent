module TinyAgent
  class Agent
    # One execution of the loop for one question: talks to the model until it
    # stops asking for tools, then turns the last response into a Result.
    #
    # messages holds the history in the gem's own format, one hash per message:
    #   {role: :user, text:}
    #   {role: :assistant, text:, tool_calls: [ToolCall]}
    #   {role: :tool, results: [ToolResult]}
    #
    # history is the messages of earlier questions, when the agent is a
    # conversation; the run copies it, so it never changes the caller's array.
    #
    # trace records every model call and tool run with its duration. The
    # loop runs inside narrate (Storytelling::Narrator), which tells the
    # trace how the run ended, even when the model call raises, and then
    # publishes it for any TinyAgent.narrate block around it. pricing, when
    # given, lets the trace tell the cost. clock is for tests: anything
    # with call returning the current Time.
    class Run
      include Storytelling::Narrator

      # The history of this question (with the model's final answer once it
      # is done), the number of model calls, and the record of the run.
      attr_reader :messages, :turns, :trace

      def initialize(question, llm:, toolbox:, max_calls:, history: [], pricing: nil, clock: -> { Time.now })
        @llm = llm
        @toolbox = toolbox
        @max_calls = max_calls
        @clock = clock
        @messages = history + [{role: :user, text: question}]
        @turns = 0
        @trace = Trace.new(question:, history_size: history.size, pricing:, started_at: clock.call)
      end

      def call
        narrate(trace, clock:) do
          response = send_message
          while expecting_tool?(response) && turns < max_calls
            add_tool_turn(response, run_tools(response))
            response = send_message
          end
          conclude(response)
        end
      end

      private

      attr_reader :llm, :toolbox, :max_calls, :clock

      def send_message
        @turns += 1
        started = clock.call
        response = llm.chat(messages:, tools: toolbox.definitions)
        trace.add_model_call(response, duration: clock.call - started)
        response
      end

      # Why the loop stopped. A model that still wants tools hit max_calls.
      def conclude(response)
        return Result.new(status: :turn_limit, text: "") if expecting_tool?(response)
        add_answer(response) if response.stop == :done
        Result.from(response)
      end

      def expecting_tool?(response)
        response.stop == :tool_use
      end

      def run_tools(response)
        response.tool_calls.map do |call|
          started = clock.call
          result = toolbox.find(call.name).result_for(call)
          trace.add_tool_run(call, result, duration: clock.call - started)
          result
        end
      end

      # Records the model's tool calls and the message that answers them.
      def add_tool_turn(response, tool_results)
        messages << {role: :assistant, text: response.text, tool_calls: response.tool_calls}
        messages << {role: :tool, results: tool_results}
      end

      # Records the final answer, so a conversation can send it back next time.
      def add_answer(response)
        messages << {role: :assistant, text: response.text, tool_calls: []}
      end
    end
  end
end
