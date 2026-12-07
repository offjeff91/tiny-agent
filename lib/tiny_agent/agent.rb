module TinyAgent
  # keep: true makes a chat: each question goes after the earlier ones.
  # Only a question that ends :ok enters that history.
  class Agent
    attr_reader :messages, :setup

    # limits: max_calls:, deadline:.
    def initialize(llm:, toolbox: Toolbox.new([]), keep: false, **limits)
      @setup = Run::Setup.new(llm:, toolbox:, limits: Limits.new(**limits))
      @keep = keep
      @messages = []
    end

    def run(question, history: []) = Run.new(question, setup:, history:)

    def ask(question)
      question_run = run(question, history: messages)
      result = question_run.call
      @messages = question_run.messages if keep && result.status == :ok
      result
    end

    private

    attr_reader :keep
  end
end
