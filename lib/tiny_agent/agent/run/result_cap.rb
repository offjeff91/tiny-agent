module TinyAgent
  class Agent
    class Run
      # Every result is resent on each later call, so its size is paid again.
      module ResultCap
        MAX_RESULT_BYTES = 12_000

        private

        def run_tools(response) = super.map { |result| result.capped(MAX_RESULT_BYTES) }
      end
    end
  end
end
