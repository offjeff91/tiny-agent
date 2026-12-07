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
    # The run has no telling in it. lib/tiny_agent/storytelling.rb, the
    # script, tells storytelling that call is the story and send_message and
    # run_tool its steps; from there each run tells a story, readable as
    # story once call has started. clock is for tests: anything with call
    # returning the current Time.
    #
    # deadline is the seconds the whole question may take, counted from call:
    # every model call and tool run together. Each model call is given the
    # time left as its timeout; with none left, the question ends :timed_out
    # before the next step. A slow tool is not stopped: the time is checked
    # only between steps.
    #
    # A model call the adapter answers with Providers::Busy (too many
    # requests, overloaded) is asked again, up to MAX_RETRIES times, after a
    # pause: the wait the provider asked for, or 1, then 2 seconds. A pause
    # that would not end before the deadline is not taken: the error goes
    # on. pause is for tests, like clock: anything with call(seconds).
    class Run
      # The most bytes of one tool result sent to the model. Every result is
      # sent again on each later call of the question, so its size is paid
      # for more than once.
      MAX_RESULT_BYTES = 12_000

      # How many times a busy model call is asked again, and the first pause
      # in seconds when the provider asks for none; it doubles each time.
      MAX_RETRIES = 2
      FIRST_PAUSE = 1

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
        @ends_at = clock.call + @deadline
        return timed_out if time_left <= 0
        response = send_message
        while expecting_tool?(response) && turns < max_calls
          return timed_out if time_left <= 0
          add_tool_turn(response, response.tool_calls.map { |call| run_tool(call) })
          return timed_out if time_left <= 0
          response = send_message
        end
        conclude(response)
      end

      private

      attr_reader :llm, :toolbox, :max_calls, :clock, :pause

      def send_message
        @turns += 1
        retries = 0
        begin
          llm.chat(messages:, tools: toolbox.definitions, timeout: time_left)
        rescue Providers::Busy => e
          wait = e.retry_after || FIRST_PAUSE * 2**retries
          raise if retries == MAX_RETRIES || wait >= time_left
          retries += 1
          pause.call(wait)
          retry
        end
      end

      # Seconds until the deadline; zero or less once it has passed.
      def time_left = @ends_at - clock.call

      def timed_out = Result.new(status: :timed_out, text: "")

      def run_tool(call)
        toolbox.find(call.name).result_for(call).capped(MAX_RESULT_BYTES)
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
