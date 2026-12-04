require "test_helper"
require "json"

# Each kind of step turns into a plain hash for JSON, and back.
class StepsTest < Minitest::Test
  def round_trip(step) = step.class.from_h(JSON.parse(JSON.generate(step.to_h), symbolize_names: true))

  def test_a_model_call_goes_to_a_hash_and_back
    call = TinyAgent::ToolCall.new(id: "toolu_1", name: "echo", input: {word: "a"})
    step = TinyAgent::Trace::ModelCall.new(duration: 1.5, stop: :tool_use, text: "", tool_calls: [call],
      usage: TinyAgent::Usage.new(input_tokens: 10, output_tokens: 2))

    assert_equal "model_call", step.to_h[:type]
    assert_equal step, round_trip(step)
  end

  def test_a_tool_run_goes_to_a_hash_and_back
    step = TinyAgent::Trace::ToolRun.new(duration: 0.01, name: "echo", input: {word: "a"}, content: "echo a", error: false)

    assert_equal "tool_run", step.to_h[:type]
    assert_equal step, round_trip(step)
  end
end
