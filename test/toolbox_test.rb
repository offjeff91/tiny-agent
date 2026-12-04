require "minitest/autorun"
require "tiny_agent"
require_relative "fake_client"

class ToolboxTest < Minitest::Test
  # Not a Tool: only responds to name, definition and result_for.
  class Shout
    def name
      "shout"
    end

    def definition
      {name: name, description: "Upcases a word.", input_schema: {type: "object", properties: {}}}
    end

    def result_for(tool_use)
      {type: "tool_result", tool_use_id: tool_use.id, content: tool_use.input[:word].upcase}
    end
  end

  def setup
    @toolbox = TinyAgent::Toolbox.new([
      TinyAgent::Tool.new(name: "double", description: "", input_schema: {}, handler: ->(input) { input[:n] * 2 }),
      TinyAgent::Tool.new(name: "boom", description: "", input_schema: {}, handler: ->(_input) { raise "kaboom" })
    ])
  end

  def test_result_for_runs_the_tool_and_stringifies_its_value
    result = @toolbox.result_for(FakeClient.call("toolu_1", "double", {n: 21}))

    assert_equal({type: "tool_result", tool_use_id: "toolu_1", content: "42"}, result)
  end

  def test_result_for_a_failing_tool_is_an_error_result
    result = @toolbox.result_for(FakeClient.call("toolu_2", "boom"))

    assert_equal({type: "tool_result", tool_use_id: "toolu_2", content: "Error: kaboom", is_error: true}, result)
  end

  def test_result_for_an_unknown_tool_is_an_error_result
    result = @toolbox.result_for(FakeClient.call("toolu_3", "missing"))

    assert_equal({type: "tool_result", tool_use_id: "toolu_3", content: "Error: unknown tool missing", is_error: true}, result)
  end

  def test_accepts_any_object_with_name_definition_and_result_for
    toolbox = TinyAgent::Toolbox.new([Shout.new])

    assert_equal [Shout.new.definition], toolbox.definitions
    assert_equal({type: "tool_result", tool_use_id: "toolu_4", content: "HI"},
      toolbox.result_for(FakeClient.call("toolu_4", "shout", {word: "hi"})))
  end
end
