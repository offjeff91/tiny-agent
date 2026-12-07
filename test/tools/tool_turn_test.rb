require "test_helper"

class ToolTurnTest < Minitest::Test
  include MessageHelpers

  def turn(*results) = TinyAgent::ToolTurn.new(calls: [], results:)

  def test_failed_when_any_tool_failed
    refute turn(tool_result("toolu_1", "ok")).failed
    assert turn(tool_result("toolu_1", "ok"), tool_result("toolu_2", "Error: x", error: true)).failed
  end

  def test_capped_cuts_every_result
    capped = turn(tool_result("toolu_1", "abcdef"), tool_result("toolu_2", "ab")).capped(3)

    assert_equal ["abc\n[cut: showing the first 3 of 6 bytes]", "ab"], capped.results.map(&:content)
  end
end
