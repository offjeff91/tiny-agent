module TinyAgent
  # keep: true makes a chat: each question goes after the earlier ones.
  # Only a question that ends :ok enters that history, and only its
  # proposals are saved, in proposals, for Confirmation to take.
  class Agent
    attr_reader :history, :setup, :proposals

    # limits: max_calls:, deadline:, max_result_bytes:.
    def initialize(llm:, toolbox: Toolbox.new([]), keep: false, proposals: Proposals::Memory.new, **limits)
      @setup = Run::Setup.new(llm:, toolbox:, limits: Limits.new(**limits))
      @keep = keep
      @proposals = proposals
      @history = History.new
    end

    def run(question, history: History.new, owner: nil) = Run.new(question, setup:, history:, owner:)

    def messages = history.to_a

    # owner: who the question is asked for, such as the signed-in user's id.
    def ask(question, owner: nil)
      question_run = run(question, history:, owner:)
      result = question_run.call
      result.proposals.each { |proposal| proposals.save(proposal) }
      @history = question_run.history if keep && result.status == :ok
      result
    end

    private

    attr_reader :keep
  end
end
