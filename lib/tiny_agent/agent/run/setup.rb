module TinyAgent
  class Agent
    class Run
      # What every question of an agent shares; the question and its
      # history are the run's own.
      Setup = Data.define(:llm, :toolbox, :limits, :clock) do
        def initialize(llm:, toolbox: Toolbox.new([]), limits: Limits.new, clock: Clock)
          super
        end
      end
    end
  end
end
