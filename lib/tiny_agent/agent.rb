module TinyAgent
  # What you configure: the model adapter, tools and limits. It holds no
  # state of any question, so one agent can serve the whole app: run builds
  # a Run with this configuration, and ask is the shortcut for a question
  # on its own. For questions that share a history, use a Conversation.
  #
  # llm is any adapter with chat(messages:, tools:) returning a Response,
  # usually built with Providers.build from the app's configuration. The
  # tools come from the app too; without a toolbox the agent has none.
  class Agent
    # max_calls is a safety net only: a normal question ends with stop :done.
    def initialize(llm:, toolbox: Toolbox.new([]), max_calls: 6)
      @llm = llm
      @toolbox = toolbox
      @max_calls = max_calls
    end

    # A Run for one question, not started yet. Call it, then read its
    # messages and turns to see what happened.
    def run(question, history: [])
      Run.new(question, llm:, toolbox:, max_calls:, history:)
    end

    def ask(question)
      run(question).call
    end

    private

    attr_reader :llm, :toolbox, :max_calls
  end
end
