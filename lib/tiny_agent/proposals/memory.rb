module TinyAgent
  # Where proposals wait between the question and the user's confirmation,
  # which in a web app are two requests. A store is any object with:
  #
  #   save(proposal)
  #   take(id, owner:)  # the Proposal, now taken; or :not_found,
  #                     # :wrong_owner, :already_taken
  #
  # take must mark it taken before returning it, in one step, so two
  # confirmations at once get it once.
  module Proposals
    # The default: in this process's memory, so one process only, and
    # proposals never expire.
    class Memory
      def initialize
        @pending = {}
        @taken = {}
        @lock = Mutex.new
      end

      def save(proposal)
        @lock.synchronize { @pending[proposal.id] = proposal }
      end

      def take(id, owner:)
        @lock.synchronize do
          proposal = @pending[id]
          next(@taken.key?(id) ? :already_taken : :not_found) if proposal.nil?
          next :wrong_owner unless proposal.owner == owner
          @taken[id] = @pending.delete(id)
        end
      end
    end
  end
end
