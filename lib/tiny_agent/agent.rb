module TinyAgent
  # keep: true makes a chat: each question goes after the earlier ones.
  # Only a question that ends :ok enters that history.
  class Agent
    attr_reader :messages

    # limits: max_calls:, deadline:.
    def initialize(llm:, toolbox: Toolbox.new([]), keep: false, **limits)
      @llm = llm
      @toolbox = toolbox
      @keep = keep
      @limits = Limits.new(**limits)
      @messages = []
    end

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
