module TinyAgent
  # The real time, for a Run: call is now, and sleep waits. A test hands the
  # run a fake with the same two methods, so no test waits for real.
  module Clock
    def self.call = Time.now

    def self.sleep(seconds) = Kernel.sleep(seconds)
  end
end
