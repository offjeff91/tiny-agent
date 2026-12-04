require "minitest/autorun"
require "tiny_agent"
require_relative "fake_llm"
require_relative "test_tools"

class ToolTest < Minitest::Test
  def test_definition_is_built_from_the_subclass_methods
    assert_equal({name: "echo", description: "Returns its input.", input_schema: {type: "object", properties: {word: {type: "string"}}}},
      TestTools::Echo.new.definition)
  end

  def test_result_for_sends_the_call_value_as_a_string
    result = TestTools::Echo.new.result_for(FakeLLM.call("toolu_1", "echo", {word: "hi"}))

    assert_equal(TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "echo hi"), result)
  end

  def test_result_for_turns_an_exception_into_an_error_result
    result = TestTools::Boom.new.result_for(FakeLLM.call("toolu_2", "boom"))

    assert_equal(TinyAgent::ToolResult.new(tool_call_id: "toolu_2", content: "Error: kaboom", error: true), result)
  end

  def test_a_subclass_without_call_fails_loudly
    no_call = Class.new(TinyAgent::Tool)

    assert_raises(NotImplementedError) { no_call.new.result_for(FakeLLM.call("toolu_3", "x")) }
  end
end
