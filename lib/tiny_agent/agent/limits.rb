module TinyAgent
  class Agent
    # How far one question may go. max_calls is the most model calls, a
    # safety net only: a normal question ends with stop :done. deadline is
    # the seconds the whole question may take.
    Limits = Data.define(:max_calls, :deadline) do
      def initialize(max_calls: 6, deadline: 75)
        super
      end
    end
  end
end
