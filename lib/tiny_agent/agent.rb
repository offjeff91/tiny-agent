module TinyAgent
  # What you configure: the model adapter, tools and limits. run builds a
  # Run with this configuration, and ask runs one.
  #
  # With conversation: true the agent is a chat session: each question is
  # sent after the earlier questions and answers, so "And on groceries?"
  # makes sense after "How much did I spend on rent?". Only questions that
  # end :ok enter the history: a truncated, refused or cut-off question is
  # dropped, so the history never ends with tool calls that have no results.
  # Such an agent holds state, so use one per chat. Without conversation,
  # every question starts from nothing and the agent holds no state.
  #
  # llm is any adapter with chat(messages:, tools:) returning a Response,
  # usually built with Providers.build from the app's configuration. The
  # tools come from the app too; without a toolbox the agent has none.
  class Agent
    # The history sent before the next question: always empty without conversation.
    attr_reader :messages

    # max_calls is a safety net only: a normal question ends with stop :done.
    def initialize(llm:, toolbox: Toolbox.new([]), max_calls: 6, conversation: false)
      @llm = llm
      @toolbox = toolbox
      @max_calls = max_calls
      @conversation = conversation
      @messages = []
    end

    # A Run for one question, not started yet. Call it, then read its
    # messages and turns to see what happened.
    def run(question, history: [])
      Run.new(question, llm:, toolbox:, max_calls:, history:)
    end

    def ask(question)
      question_run = run(question, history: messages)
      result = question_run.call
      @messages = question_run.messages if conversation && result.status == :ok
      result
    end

    private

    attr_reader :llm, :toolbox, :max_calls, :conversation
  end
end
