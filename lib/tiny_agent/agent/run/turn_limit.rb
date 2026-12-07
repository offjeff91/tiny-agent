module TinyAgent
  class Agent
    class Run
      # A model still asking for tools after max_calls calls ends :turn_limit.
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
