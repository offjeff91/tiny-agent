module TinyAgent
  # Runs a proposal once its owner has confirmed it. Only the app calls
  # this, after the user said yes; the loop never does.
  #
  #   TinyAgent::Confirmation.new(toolbox:, proposals:).call(id, owner: current_user.id)
  class Confirmation
    # status is :done, :refused (reason: :not_found, :wrong_owner,
    # :already_taken, :not_owned) or :failed. text is safe to show the user.
    Execution = Data.define(:status, :reason, :text) do
      def initialize(status:, reason: nil, text: "")
        super
      end
    end

    # What the story keeps of an action that raised; never in the Execution.
    Failure = Data.define(:error)

    FAILED = "The action could not be completed."

    def initialize(toolbox:, proposals:)
      @toolbox = toolbox
      @proposals = proposals
    end

    # Taken before it runs, so a second confirmation finds it taken.
    def call(id, owner:)
      proposal = proposals.take(id, owner:)
      return refused(proposal) unless proposal.is_a?(Proposal)
      execute(proposal, owner)
    end

    private

    attr_reader :toolbox, :proposals

    # Whether the target is still the owner's is asked again here: it may
    # have changed since the proposal.
    def execute(proposal, owner)
      tool = toolbox.find(proposal.tool)
      input = tool.permitted(proposal.input)
      return refused(:not_owned) unless tool.owns?(input, owner:)
      Execution.new(status: :done, text: tool.call(input, owner:).to_s)
    rescue => e
      failed(e)
      Execution.new(status: :failed, text: FAILED)
    end

    def refused(reason) = Execution.new(status: :refused, reason:)

    def failed(error) = Failure.new(error: "#{error.class}: #{error.message}")
  end
end
