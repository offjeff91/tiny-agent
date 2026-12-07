module TinyAgent
  class Agent
    class Run
      # At most limits.max_calls model calls for one question. A model that still
      # wants tools after the last one ends the question :turn_limit, and the
      # tools it asked for do not run.
      module TurnLimit
        private

        def run_tools(response)
          stop(:turn_limit) if turns >= limits.max_calls
          super
        end
      end
    end
  end
end
