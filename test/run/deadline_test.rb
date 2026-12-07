require "test_helper"

class DeadlineTest < Minitest::Test
  Below = Module.new do
    def call = :called

    private

    def ask_model = :asked

    def run_tools(_response) = :ran

    def chat(**options) = options

    def stop(status) = throw(:stop, status)
  end

  class Host
    include Below
    include TinyAgent::Agent::Run::Deadline

    attr_reader :clock, :limits

    def initialize(deadline)
      @clock = FakeClock.new(step: 0)
      @limits = TinyAgent::Agent::Limits.new(deadline:)
    end

    def try(name, *args) = catch(:stop) { send(name, *args) }
  end

  def started(deadline = 75)
    host = Host.new(deadline)
    host.call
    host
  end

  def test_call_starts_the_clock_and_goes_on
    assert_equal :called, Host.new(75).call
  end

  def test_with_time_left_the_model_is_asked_and_the_tools_run
    host = started

    assert_equal :asked, host.try(:ask_model)
    assert_equal :ran, host.try(:run_tools, nil)
  end

  def test_past_the_deadline_neither_the_model_nor_the_tools_go_on
    host = started
    host.clock.advance(75)

    assert_equal :timed_out, host.try(:ask_model)
    assert_equal :timed_out, host.try(:run_tools, nil)
  end

  def test_each_model_call_gets_the_time_left
    host = started
    host.clock.advance(30)

    assert_equal({timeout: 45.0}, host.try(:chat))
  end
end
