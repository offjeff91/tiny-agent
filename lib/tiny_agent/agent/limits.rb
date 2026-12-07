module TinyAgent
  class Agent
    # deadline is in seconds, for the whole question.
    Limits = Data.define(:max_calls, :deadline) do
      def initialize(max_calls: 6, deadline: 75)
        super
      end
    end
  end
end
