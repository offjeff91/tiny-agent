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
    # The run declares its story and storytelling keeps it (see
    # Storytelling::Narrated): call is the story, recorded in a Trace built
    # when it starts; each send_message and run_tool is a step, timed and
    # turned into a ModelCall or ToolRun. The trace hears how the run ended,
    # even when the model call raises, and is published for any
    # TinyAgent.narrate block around it. The run only gives what code cannot
    # show: the question, the history size and the pricing. clock is for
    # tests: anything with call returning the current Time.
    class Run
      extend Storytelling::Narrated

      narrates :call, as: Trace, reader: :trace, clock: :clock,
        with: -> { {question:, history_size:, pricing:} }
      step :send_message, as: Trace::ModelCall
      step :run_tool, as: Trace::ToolRun

      # The history of this question (with the model's final answer once it
      # is done) and the number of model calls. trace, the record of the
      # run, is there once call has started.
      attr_reader :messages, :turns

      def initialize(question, llm:, toolbox:, max_calls:, history: [], pricing: nil, clock: -> { Time.now })
        @llm = llm
        @toolbox = toolbox
        @max_calls = max_calls
        @clock = clock
        @question = question
        @history_size = history.size
        @pricing = pricing
        @messages = history + [{role: :user, text: question}]
        @turns = 0
      end

      def call
        response = send_message
        while expecting_tool?(response) && turns < max_calls
          add_tool_turn(response, response.tool_calls.map { |call| run_tool(call) })
          response = send_message
        end
        conclude(response)
      end

      private

      attr_reader :llm, :toolbox, :max_calls, :clock, :question, :history_size, :pricing

      def send_message
        @turns += 1
        llm.chat(messages:, tools: toolbox.definitions)
      end

      def run_tool(call)
        toolbox.find(call.name).result_for(call)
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
