require "test_helper"
require "json"

class ToldTest < Minitest::Test
  include MessageHelpers
  include ResetTinyAgent

  def usage(input, output) = TinyAgent::Usage.new(input_tokens: input, output_tokens: output)

  # A finished trace: a tool call, the tool's error, then the answer.
  def finished_trace(pricing: {input_tokens: 3.0, output_tokens: 15.0})
    call = TinyAgent::ToolCall.new(id: "toolu_1", name: "get_category_total", input: {category_id: 3})
    TinyAgent.configure(llm: FakeLLM.new, pricing:)
    trace = TinyAgent::Agent::Run::Told.new(question: "Rent?", started_at: Time.utc(2026, 12, 4, 10), history_size: 2)
    trace.steps << model_call(TinyAgent::Response.new(stop: :tool_use, tool_calls: [call], usage: usage(800, 40)), duration: 1.25)
    trace.steps << tool_run(call, TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "Error: boom", error: true), duration: 0.01)
    trace.steps << model_call(TinyAgent::Response.new(stop: :done, text: "900.00", usage: usage(200, 60)), duration: 2.0)
    trace.finish(:ok, at: Time.utc(2026, 12, 4, 10, 0, 3.5))
    trace
  end

  def test_keeps_each_call_with_its_raw_value
    trace = finished_trace

    assert_equal [:send_message, :run_tool, :send_message], trace.steps.map(&:name)
    assert_equal "900.00", trace.steps.last.value.text
  end

  def test_totals_the_duration_usage_and_cost
    trace = finished_trace

    assert_equal 3.5, trace.duration
    assert_equal [1_000, 100], [trace.usage.input_tokens, trace.usage.output_tokens]
    assert_in_delta 0.0045, trace.usage.cost
  end

  def test_without_pricing_there_is_no_cost
    assert_nil finished_trace(pricing: nil).usage.cost
  end

  def test_an_unfinished_trace_has_no_duration
    assert_nil TinyAgent::Agent::Run::Told.new(question: "Hi", started_at: Time.now).duration
  end

  def test_survives_a_trip_through_json
    trace = finished_trace
    json = JSON.generate(trace.to_h)

    copy = TinyAgent::Agent::Run::Told.from_h(JSON.parse(json, symbolize_names: true))

    assert_equal trace.to_h, copy.to_h
    assert_equal trace.steps, copy.steps
    assert_equal :ok, copy.status
    assert_in_delta trace.usage.cost, copy.usage.cost
  end
end
