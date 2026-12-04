module TinyAgent
  # What you configure: client, model, tools and limits. Each ask starts a
  # Run, which does the talking to the model for that one question.
  class Agent
    def initialize(client: Anthropic::Client.new, model: MODEL, toolbox: Toolbox.default)
      @client = client
      @max_tokens = 16_000
      @max_turns = 6 # safety net only: a normal question ends on :end_turn
      @toolbox = toolbox
      @model = model
    end

    def ask(question)
      @last_run = Run.new(question, client:, model:, toolbox:, max_tokens:, max_turns:)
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

    attr_reader :client, :max_tokens, :max_turns, :toolbox, :model, :last_run
  end
end
