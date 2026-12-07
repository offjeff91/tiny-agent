require "test_helper"

class StoryTest < Minitest::Test
  include MessageHelpers
  include ResetTinyAgent

  def usage(input, output) = TinyAgent::Usage.new(input_tokens: input, output_tokens: output)

  def trace(history_size: 0, pricing: {input_tokens: 3.0, output_tokens: 15.0})
    TinyAgent.configure(llm: FakeLLM.new, pricing:)
    TinyAgent::Agent::Run::Told.new(question: "How much did I spend on rent?", started_at: Time.utc(2026, 12, 4, 10), history_size:)
  end

  def rent_call = TinyAgent::ToolCall.new(id: "toolu_1", name: "get_category_total", input: {category_id: 3})

  def test_tells_a_question_answered_with_a_tool
    trace = trace()
    trace.steps << model_call(TinyAgent::Response.new(stop: :tool_use, tool_calls: [rent_call], usage: usage(800, 40)), duration: 1.5)
    trace.steps << tool_run(rent_call, TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "900.0"), duration: 0.01)
    trace.steps << model_call(TinyAgent::Response.new(stop: :done, text: "You spent 900.00 on rent.", usage: usage(200, 60)), duration: 2.0)
    trace.finished(TinyAgent::Result.new(status: :ok, text: "You spent 900.00 on rent."), at: Time.utc(2026, 12, 4, 10, 0, 3.5))

    assert_equal <<~STORY.chomp, trace.story
      Question: "How much did I spend on rent?"
      Answer: "You spent 900.00 on rent."

      1. Asked the model (1.5 s, 800 tokens in, 40 out). It asked to run get_category_total.
      2. Ran get_category_total {"category_id":3} (10 ms): 900.0
      3. Asked the model (2.0 s, 200 tokens in, 60 out). It answered: "You spent 900.00 on rent."

      Took 3.5 s; model calls: 2, tool turns: 1, tokens: 1,000 in, 100 out, cost: $0.0045.
    STORY
  end

  def test_tells_the_tools_the_model_asked_for_and_a_failed_tool
    trace = trace(pricing: nil)
    trace.steps << model_call(TinyAgent::Response.new(stop: :tool_use, text: "Let me check.", tool_calls: [rent_call]), duration: 0.2)
    trace.steps << tool_run(rent_call, TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "Error: kaboom", error: true), duration: 0.002)

    lines = trace.story.lines(chomp: true)

    assert_equal %(1. Asked the model (200 ms, 0 tokens in, 0 out). It asked to run get_category_total.), lines[3]
    assert_equal %(2. Ran get_category_total {"category_id":3} (2 ms). It failed: Error: kaboom), lines[4]
    refute_match(/cost/, lines.last)
  end

  def test_mentions_the_earlier_messages_of_a_conversation
    assert_equal %(Question: "How much did I spend on rent?" (earlier messages: 2)), trace(history_size: 2).story.lines.first.chomp
  end

  def test_tells_each_way_a_question_can_end
    {
      truncated: %(Cut off at the token limit. Partial answer: "Part"),
      refused: "The model refused to answer.",
      turn_limit: "Stopped at the call limit: the model still wanted tools.",
      timed_out: "Stopped at the deadline: no time was left for another step.",
      provider_error: "The provider failed (rejected).",
      unexpected_stop: "Stopped: the model stopped for a reason the gem does not know.",
      error: "Failed: IOError: connection reset"
    }.each do |status, outcome|
      trace = trace()
      trace.steps << model_call(TinyAgent::Response.new(stop: :truncated, text: "Part"), duration: 1.0)
      at = Time.utc(2026, 12, 4, 10, 0, 1)
      if status == :error
        trace.failed(IOError.new("connection reset"), at:)
      else
        trace.finished(TinyAgent::Result.new(status:, text: "Part", failure: (:rejected if status == :provider_error)), at:)
      end

      assert_equal outcome, trace.story.lines[1].chomp, "status #{status}"
    end
  end

  def test_tells_what_the_provider_said_when_it_failed
    failure = TinyAgent::Providers::Unavailable.new("Connection error.").failure
    trace = trace()
    trace.steps << Storytelling::Call.new(name: :provider_failed, args: [], value: failure, duration: 0)

    assert_equal "1. The provider failed (unavailable; worth asking again): Connection error.", trace.story.lines[3].chomp
  end

  def test_an_unfinished_trace_is_still_running
    assert_equal "Still running.", trace.story.lines[1].chomp
  end

  def test_cuts_long_texts
    trace = trace()
    trace.steps << model_call(TinyAgent::Response.new(stop: :done, text: "a" * 500), duration: 1.0)
    trace.finished(TinyAgent::Result.new(status: :ok, text: "a" * 500), at: Time.utc(2026, 12, 4, 10, 0, 1))

    assert_equal %(Answer: "#{"a" * 200}..."), trace.story.lines[1].chomp
  end
end
