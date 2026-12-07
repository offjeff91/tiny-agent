module TinyAgent
  # Tests pass a fake with the same two methods.
  module Clock
    def self.call = Time.now

    def self.sleep(seconds) = Kernel.sleep(seconds)
  end
end
