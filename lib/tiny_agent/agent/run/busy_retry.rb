module TinyAgent
  class Agent
    class Run
      # Asks a busy model again, after the wait it asked for or 1, 2 s,
      # unless the pause would pass the deadline. Needs Deadline.
      module BusyRetry
        MAX_RETRIES = 2
        FIRST_PAUSE = 1

        private

        def chat(**)
          retries = 0
          begin
            super
          rescue Providers::Busy => e
            wait = e.retry_after || FIRST_PAUSE * 2**retries
            raise if retries == MAX_RETRIES || wait >= time_left
            retries += 1
            clock.sleep(wait)
            retry
          end
        end
      end
    end
  end
end
