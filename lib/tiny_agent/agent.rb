module TinyAgent
  # keep: true makes a chat: each question goes after the earlier ones.
  # Only a question that ends :ok enters that history.
  class Agent
    attr_reader :history, :setup

    # limits: max_calls:, deadline:.
    def initialize(llm:, toolbox: Toolbox.new([]), keep: false, **limits)
      @setup = Run::Setup.new(llm:, toolbox:, limits: Limits.new(**limits))
      @keep = keep
      @history = History.new
    end

    def run(question, history: History.new, owner: nil) = Run.new(question, setup:, history:, owner:)

    def messages = history.to_a

    # owner: who the question is asked for, such as the signed-in user's id.
    def ask(question, owner: nil)
      question_run = run(question, history:, owner:)
      result = question_run.call
      @history = question_run.history if keep && result.status == :ok
      result
    end

    private

    attr_reader :keep
  end
end
