module TinyAgent
  # What you configure: the model adapter, tools and limits. Each ask starts
  # a Run, which does the talking to the model for that one question.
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

    # history is the messages of earlier questions; a Conversation passes it.
    def ask(question, history: [])
      @last_run = Run.new(question, llm:, toolbox:, max_calls:, history:)
      last_run.call
    end

    # Messages of the last ask, for inspection in the console; nil before the first ask.
    def messages
      last_run&.messages
    end

    # Model calls of the last ask, for inspection in the console; nil before the first ask.
    def turns
      last_run&.turns
    end

    private

    attr_reader :llm, :toolbox, :max_calls, :last_run
  end
end
