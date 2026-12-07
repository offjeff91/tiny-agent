require "test_helper"

class HistoryTest < Minitest::Test
  include MessageHelpers

  def call = FakeLLM.call("toolu_1", "echo", {word: "a"})

  def test_each_step_returns_a_new_history_and_leaves_the_old_one
    before = TinyAgent::History.new([user("Hi")])
    after = before.answer(FakeLLM.text("Hello"))

    assert_equal [user("Hi")], before.to_a
    assert_equal [user("Hi"), answer("Hello")], after.to_a
  end

  def test_a_tool_turn_adds_the_calls_and_their_results_together
    results = [tool_result("toolu_1", "echo a")]
    history = TinyAgent::History.new.ask("Hi").tool_turn(FakeLLM.tool_use(call), results)

    assert_equal [
      user("Hi"),
      TinyAgent::Message::Assistant.new(tool_calls: [call]),
      TinyAgent::Message::Tool.new(results:)
    ], history.to_a
  end

  def test_its_messages_cannot_be_changed_from_outside
    assert_raises(FrozenError) { TinyAgent::History.new.to_a << user("Hi") }
  end

  def test_the_array_it_was_built_from_does_not_change_it
    messages = [user("Hi")]
    history = TinyAgent::History.new(messages)
    messages << user("Again")

    assert_equal [user("Hi")], history.to_a
  end
end
