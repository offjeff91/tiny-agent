module TinyAgent
  # What you configure: the model adapter, the tools and the Limits. ask
  # runs one question as a Run.
  #
  # llm is any adapter with chat(messages:, tools:, timeout:) returning a
  # Response, usually built with Providers.build. Without a toolbox the agent
  # offers no tools.
  #
  # With keep: true the agent is a chat: each question is sent after the
  # earlier questions and answers, so "And on groceries?" makes sense after
  # "How much did I spend on rent?". Only a question that ends :ok enters the
  # history, so it never ends with tool calls that have no results. Such an
  # agent holds state: use one per chat. Without keep, it holds none.
  class Agent
    # The history sent before the next question: always empty without keep.
    attr_reader :messages

    # limits are Limits' keywords: max_calls:, deadline:.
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
