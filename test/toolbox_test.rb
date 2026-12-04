require "minitest/autorun"
require "tiny_agent"
require_relative "fake_llm"
require_relative "test_tools"

class ToolboxTest < Minitest::Test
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

  def test_find_an_unknown_name_returns_a_missing_tool_that_answers_with_an_error
    tool = @toolbox.find("missing")

    assert_instance_of TinyAgent::MissingTool, tool
    assert_equal(TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "Error: unknown tool missing", error: true),
      tool.result_for(FakeLLM.call("toolu_1", "missing")))
  end
end
