module TinyAgent
  # What you configure: the model adapter, tools and limits. run builds a
  # Run with this configuration, and ask runs one.
  #
  # With keep: true the agent keeps the history, like a chat: each question is
  # sent after the earlier questions and answers, so "And on groceries?"
  # makes sense after "How much did I spend on rent?". Only questions that
  # end :ok enter the history: a truncated, refused or cut-off question is
  # dropped, so the history never ends with tool calls that have no results.
  # Such an agent holds state, so use one per chat. Without keep,
  # every question starts from nothing and the agent holds no state.
  #
  # Every ask hands the run's Trace to each recorder when the question ends,
  # also when it ends in an error (see Recorders), and publishes it for any
  # TinyAgent.narrate block around it. pricing lets the trace
  # tell what the question cost.
  #
  # llm is any adapter with chat(messages:, tools:) returning a Response,
  # usually built with Providers.build from the app's configuration. The
  # tools come from the app too; without a toolbox the agent has none.
  class Agent
    # The history sent before the next question: always empty without keep.
    attr_reader :messages

    # max_calls is a safety net only: a normal question ends with stop :done.
    def initialize(llm:, toolbox: Toolbox.new([]), max_calls: 6, keep: false, pricing: nil, recorders: [])
      @llm = llm
      @toolbox = toolbox
      @max_calls = max_calls
      @keep = keep
      @pricing = pricing
      @recorders = recorders
      @messages = []
    end

    # A Run for one question, not started yet. Call it, then read its
    # messages, turns and trace to see what happened. Nothing is recorded:
    # only ask hands traces to the recorders.
    def run(question, history: [])
      Run.new(question, llm:, toolbox:, max_calls:, history:, pricing:)
    end

    def ask(question)
      question_run = run(question, history: messages)
      result = question_run.call
      @messages = question_run.messages if keep && result.status == :ok
      result
    ensure
      if question_run
        Storytelling.publish(question_run.trace)
        record(question_run.trace)
      end
    end

    private

    attr_reader :llm, :toolbox, :max_calls, :keep, :pricing, :recorders

    # A recorder that fails must not take the answer with it.
    def record(trace)
      recorders.each do |recorder|
        recorder.record(trace)
      rescue => e
        warn "tiny_agent: #{recorder.class} could not record the trace: #{e.class}: #{e.message}"
      end
    end
  end
end
