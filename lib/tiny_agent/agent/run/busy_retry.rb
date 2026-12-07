module TinyAgent
  class Agent
    class Run
      # A model call the adapter answers with Providers::Busy (too many
      # requests, overloaded) is asked again, up to MAX_RETRIES times, after a
      # pause: the wait the provider asked for, or FIRST_PAUSE seconds,
      # doubled each time. A pause that would not end before the deadline is
      # not taken: the error goes on. Needs Deadline, for time_left.
      module BusyRetry
        MAX_RETRIES = 2
        FIRST_PAUSE = 1

        private

        def chat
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
