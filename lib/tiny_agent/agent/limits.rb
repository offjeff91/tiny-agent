module TinyAgent
  class Agent
    # deadline is in seconds, for the whole question; max_result_bytes is
    # the most one tool result may send to the model.
    Limits = Data.define(:max_calls, :deadline, :max_result_bytes) do
      def initialize(max_calls: 6, deadline: 75, max_result_bytes: 12_000)
        super
      end
    end
  end
end
