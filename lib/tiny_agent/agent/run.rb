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
    # The class itself is only the loop. Each limit is a module of its own,
    # in run/, prepended below: it wraps one of the loop's methods and calls
    # super. A limit that ends the question calls stop with its Result.
    #
    # The run has no telling in it either. lib/tiny_agent/storytelling.rb,
    # the script, tells storytelling that call is the story and send_message
    # and run_tool its steps; from there each run tells a story, readable as
    # story once call has started. clock and pause are for tests: anything
    # with call returning the current Time, and anything with call(seconds).
    class Run
      # Read from the bottom up: the last one prepended runs first.
      prepend Deadline     # 75 s for the whole question; each model call gets the time left
      prepend BusyRetry    # a busy model is asked again, within the deadline
      prepend TurnLimit    # max_calls model calls at most
      prepend ResultCap    # each tool result cut to 12,000 bytes

      # The history of this question (with the model's final answer once it
      # is done) and the number of model calls.
      attr_reader :messages, :turns

      def initialize(question, llm:, toolbox:, max_calls:, deadline:, history: [], clock: -> { Time.now }, pause: ->(seconds) { sleep(seconds) })
        @llm = llm
        @toolbox = toolbox
        @max_calls = max_calls
        @deadline = deadline
        @clock = clock
        @pause = pause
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

      attr_reader :llm, :toolbox, :max_calls, :deadline, :clock, :pause

      # Before each model call: where a limit checks whether to go on.
      def ask_model = send_message

      def send_message
        @turns += 1
        chat
      end

      # One request to the model; a limit adds options or asks again.
      def chat = llm.chat(messages:, tools: toolbox.definitions, **chat_options)

      def chat_options = {}

      def run_tools(response) = response.tool_calls.map { |call| run_tool(call) }

      def run_tool(call) = toolbox.find(call.name).result_for(call)

      # Ends the question here, with this result.
      def stop(status) = throw(:stop, Result.new(status:, text: ""))

      def conclude(response)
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
