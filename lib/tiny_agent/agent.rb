module TinyAgent
  # What you configure: the model adapter, tools and limits. Each ask starts
  # a Run, which does the talking to the model for that one question.
  class Agent
    def initialize(llm: Providers::Anthropic.new(model: MODEL), toolbox: Toolbox.default)
      @llm = llm
      @max_turns = 6 # safety net only: a normal question ends with stop :done
      @toolbox = toolbox
    end

    def ask(question)
      @last_run = Run.new(question, llm:, toolbox:, max_turns:)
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

    attr_reader :llm, :max_turns, :toolbox, :last_run
  end
end
