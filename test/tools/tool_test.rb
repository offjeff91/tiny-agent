require "test_helper"

class ToolTest < Minitest::Test
  include MessageHelpers

  def test_definition_is_built_from_the_subclass_methods
    assert_equal({name: "echo", description: "Returns its input.", input_schema: {type: "object", properties: {word: {type: "string"}}}},
      TestTools::Echo.new.definition)
  end

  def test_result_for_sends_the_value_of_call_for_that_tool_call
    result = TestTools::Echo.new.result_for(FakeLLM.call("toolu_1", "echo", {word: "hi"}))

    assert_equal tool_result("toolu_1", "echo hi"), result
  end

  def test_result_for_turns_a_value_that_is_not_a_string_into_text
    balance = Class.new(TestTools::Echo) { def call(_input) = 1032.4 }

    assert_equal tool_result("toolu_1", "1032.4"), balance.new.result_for(FakeLLM.call("toolu_1", "echo"))
  end

  def test_result_for_turns_an_exception_into_an_error_result
    result = TestTools::Boom.new.result_for(FakeLLM.call("toolu_2", "boom"))

    assert_equal tool_result("toolu_2", "Error: kaboom", error: true), result
  end

  def test_result_for_cuts_a_long_result_and_says_so
    long = Class.new(TestTools::Echo) {
      def max_content = 5
      def call(_input) = "abcdefgh"
    }

    assert_equal tool_result("toolu_1", "abcde\n[cut: 3 more characters]"), long.new.result_for(FakeLLM.call("toolu_1", "echo"))
  end

  def test_result_for_keeps_a_result_at_the_limit_whole
    exact = Class.new(TestTools::Echo) {
      def max_content = 5
      def call(_input) = "abcde"
    }

    assert_equal tool_result("toolu_1", "abcde"), exact.new.result_for(FakeLLM.call("toolu_1", "echo"))
  end

  def test_a_subclass_without_call_fails_loudly
    no_call = Class.new(TinyAgent::Tool)

    assert_raises(NotImplementedError) { no_call.new.result_for(FakeLLM.call("toolu_3", "x")) }
  end

  def test_a_subclass_without_its_definition_methods_fails_loudly
    error = assert_raises(NotImplementedError) { Class.new(TinyAgent::Tool).new.definition }

    assert_match(/must define name/, error.message)
  end
end
