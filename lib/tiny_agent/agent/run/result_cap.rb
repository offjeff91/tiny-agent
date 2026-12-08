module TinyAgent
  class Agent
    class Run
      # Every result is resent on each later call, so its size is paid again.
      module ResultCap
        private

        def run_tools(response) = super.capped(limits.max_result_bytes)
      end
    end
  end
end
