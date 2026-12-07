require "test_helper"

class BusyRetryTest < Minitest::Test
  # Answers chat from a script; a Busy in it is raised.
  Below = Module.new do
    private

    def chat(**)
      @asked += 1
      answer = @script.shift
      answer.is_a?(Exception) ? raise(answer) : answer
    end
  end

  class Host
    include Below
    include TinyAgent::Agent::Run::BusyRetry

    attr_reader :clock, :asked

    def initialize(*script, time_left: 75)
      @script = script
      @time_left = time_left
      @asked = 0
      @clock = FakeClock.new(step: 0)
    end

    def chat! = chat

    private

    attr_reader :time_left
  end

  def busy(retry_after: nil) = TinyAgent::Providers::Busy.new("overloaded", retry_after:)

  def test_asks_again_after_1_then_2_seconds
    host = Host.new(busy, busy, :answer)

    assert_equal :answer, host.chat!
    assert_equal [1, 2], host.clock.sleeps
  end

  def test_waits_as_long_as_the_provider_asked
    host = Host.new(busy(retry_after: 5), :answer)

    assert_equal :answer, host.chat!
    assert_equal [5], host.clock.sleeps
  end

  def test_gives_up_after_two_retries
    host = Host.new(busy, busy, busy, :answer)

    assert_raises(TinyAgent::Providers::Busy) { host.chat! }
    assert_equal 3, host.asked
  end

  def test_does_not_wait_past_the_deadline
    host = Host.new(busy, :answer, time_left: 0.5)

    assert_raises(TinyAgent::Providers::Busy) { host.chat! }
    assert_empty host.clock.sleeps
  end

  def test_other_errors_are_not_retried
    host = Host.new(IOError.new("reset"), :answer)

    assert_raises(IOError) { host.chat! }
    assert_equal 1, host.asked
  end
end
