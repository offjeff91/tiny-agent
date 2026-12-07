module TinyAgent
  # What you configure: the model adapter, tools and limits. run builds a
  # Run with this configuration, and ask runs one.
  #
  # With keep: true the agent keeps the history, like a chat: each question is
  # sent after the earlier questions and answers, so "And on groceries?"
  # makes sense after "How much did I spend on rent?". Only questions that
  # end :ok enter the history: a truncated, refused, cut-off or timed-out question is
  # dropped, so the history never ends with tool calls that have no results.
  # Such an agent holds state, so use one per chat. Without keep,
  # every question starts from nothing and the agent holds no state.
  #
  # llm is any adapter with chat(messages:, tools:, timeout:) returning a Response,
  # usually built with Providers.build from the app's configuration. The
  # tools come from the app too; without a toolbox the agent has none.
  class Agent
    # The history sent before the next question: always empty without keep.
    attr_reader :messages

    # limits are the keywords of Limits: max_calls:, deadline:.
    def initialize(llm:, toolbox: Toolbox.new([]), keep: false, **limits)
      @llm = llm
      @toolbox = toolbox
      @keep = keep
      @limits = Limits.new(**limits)
      @messages = []
    end

    # A Run for one question, not started yet. Call it, then read its
    # messages and turns to see what happened.
    def run(question, history: [])
      Run.new(question, llm:, toolbox:, limits:, history:)
    end

    def ask(question)
      question_run = run(question, history: messages)
      result = question_run.call
      @messages = question_run.messages if keep && result.status == :ok
      result
    end

    private

    attr_reader :llm, :toolbox, :limits, :keep
  end
end
