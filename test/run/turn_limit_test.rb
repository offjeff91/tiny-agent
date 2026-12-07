require "test_helper"

class TurnLimitTest < Minitest::Test
  # Stands in for Loop, under the limit.
  Below = Module.new do
    private

    def run_tools(_response) = :ran

    def stop(status) = throw(:stop, status)
  end

  Host = Struct.new(:turns, :max_calls) do
    include Below
    include TinyAgent::Agent::Run::TurnLimit

    def run_tools! = catch(:stop) { run_tools(nil) }

    def limits = TinyAgent::Agent::Limits.new(max_calls:)
  end

  def test_runs_the_tools_while_calls_are_left
    assert_equal :ran, Host.new(1, 2).run_tools!
  end

  def test_stops_with_turn_limit_after_the_last_call
    assert_equal :turn_limit, Host.new(2, 2).run_tools!
  end
end
