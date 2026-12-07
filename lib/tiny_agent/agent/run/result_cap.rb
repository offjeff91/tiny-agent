module TinyAgent
  class Agent
    class Run
      # Each tool result is cut to MAX_RESULT_BYTES before the model sees it,
      # with a note that it was cut. Every result is sent again on each later
      # call of the question, so its size is paid for more than once.
      module ResultCap
        MAX_RESULT_BYTES = 12_000

        private

        def run_tool(call) = super.capped(MAX_RESULT_BYTES)
      end
    end
  end
end
