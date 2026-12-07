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

  def test_a_subclass_without_call_fails_loudly
    no_call = Class.new(TinyAgent::Tool)

    assert_raises(NotImplementedError) { no_call.new.result_for(FakeLLM.call("toolu_3", "x")) }
  end

  def test_a_subclass_without_its_definition_methods_fails_loudly
    error = assert_raises(NotImplementedError) { Class.new(TinyAgent::Tool).new.definition }

    assert_match(/must define name/, error.message)
  end

  def test_a_tool_that_says_nothing_writes
    refute WriteTools::Undeclared.new.read_only?
  end

  def test_permitted_keeps_only_the_names_in_the_schema
    input = {id: 1, user_id: 99, admin: true}

    assert_equal({id: 1}, WriteTools::DeleteNote.new.permitted(input))
  end
end
