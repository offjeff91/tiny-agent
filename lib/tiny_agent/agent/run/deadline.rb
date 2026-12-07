module TinyAgent
  class Agent
    class Run
      # One deadline for the whole question, checked between steps; each
      # model call gets the time left as its timeout.
      module Deadline
        def call
          @ends_at = clock.call + limits.deadline
          super
        end

        private

        def ask_model
          stop(:timed_out) if time_left <= 0
          super
        end

        def run_tools(response)
          stop(:timed_out) if time_left <= 0
          super
        end

        def chat(**options) = super(**options, timeout: time_left)

        def time_left = @ends_at - clock.call
      end
    end
  end
end
