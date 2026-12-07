module TinyAgent
  class Agent
    class Run
      # limits.deadline is the seconds the whole question may take, counted from
      # call: every model call and tool run together. Each model call is
      # given the time left as its timeout; with none left, the question ends
      # :timed_out before the next step, and tools asked for do not run. A
      # slow tool is not stopped: the time is checked only between steps.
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

        def chat_options = super.merge(timeout: time_left)

        # Seconds until the deadline; zero or less once it has passed.
        def time_left = @ends_at - clock.call
      end
    end
  end
end
