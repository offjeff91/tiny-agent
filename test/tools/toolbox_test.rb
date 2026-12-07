require "test_helper"

class ToolboxTest < Minitest::Test
  include MessageHelpers

  def setup
    @echo = TestTools::Echo.new
    @toolbox = TinyAgent::Toolbox.new([@echo, TestTools::Boom.new])
  end

  def test_definitions_lists_every_tool
    assert_equal ["echo", "boom"], @toolbox.definitions.map { |definition| definition[:name] }
  end

  def test_find_returns_the_tool_with_that_name
    assert_same @echo, @toolbox.find("echo")
  end

  def test_run_answers_a_call_with_its_tools_result
    assert_equal tool_result("toolu_1", "echo a"), @toolbox.run(FakeLLM.call("toolu_1", "echo", {word: "a"}))
  end

  def test_run_all_answers_every_call_in_order_even_when_one_fails
    calls = [FakeLLM.call("toolu_1", "boom"), FakeLLM.call("toolu_2", "echo", {word: "b"}), FakeLLM.call("toolu_3", "missing")]

    turn = @toolbox.run_all(calls)

    assert_equal calls, turn.calls
    assert_equal [
      tool_result("toolu_1", "Error: kaboom", error: true),
      tool_result("toolu_2", "echo b"),
      tool_result("toolu_3", "Error: unknown tool missing", error: true)
    ], turn.results
    assert turn.failed
  end

  def test_find_an_unknown_name_returns_a_missing_tool_that_answers_with_an_error
    tool = @toolbox.find("missing")

    assert_instance_of TinyAgent::MissingTool, tool
    assert_equal(TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "Error: unknown tool missing", error: true),
      tool.result_for(FakeLLM.call("toolu_1", "missing")))
  end
end
