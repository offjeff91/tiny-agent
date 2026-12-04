require "minitest/autorun"
require "tiny_agent"
require_relative "fake_client"

class ToolTest < Minitest::Test
  def tool(&handler)
    TinyAgent::Tool.new(name: "t", description: "", input_schema: {}, handler: handler)
  end

  def test_result_for_sends_the_handler_value_as_a_string
    result = tool { |input| input[:n] + 1 }.result_for(FakeClient.call("toolu_1", "t", {n: 1}))

    assert_equal({type: "tool_result", tool_use_id: "toolu_1", content: "2"}, result)
  end

  def test_result_for_turns_an_exception_into_an_error_result
    result = tool { |_input| raise ArgumentError, "bad input" }.result_for(FakeClient.call("toolu_2", "t"))

    assert_equal({type: "tool_result", tool_use_id: "toolu_2", content: "Error: bad input", is_error: true}, result)
  end
end
