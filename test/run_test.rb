require "minitest/autorun"
require "tiny_agent"
require_relative "fake_llm"
require_relative "test_tools"

class RunTest < Minitest::Test
  def run_with(*responses, history: [])
    @llm = FakeLLM.new(*responses)
    toolbox = TinyAgent::Toolbox.new([TestTools::Echo.new])
    TinyAgent::Agent::Run.new("Hi", llm: @llm, toolbox:, max_calls: 6, history:)
  end

  def test_starts_with_the_question_as_a_user_message
    run = run_with

    assert_equal [{role: :user, text: "Hi"}], run.messages
    assert_equal 0, run.turns
  end

  def test_a_tool_turn_adds_the_assistant_calls_and_the_tool_results
    call = FakeLLM.call("toolu_1", "echo", {word: "a"})
    run = run_with(FakeLLM.tool_use(call), FakeLLM.text("Done"))

    result = run.call

    assert_equal :ok, result.status
    assert_equal 2, run.turns
    assert_equal [
      {role: :user, text: "Hi"},
      {role: :assistant, text: "", tool_calls: [call]},
      {role: :tool, results: [TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "echo a")]},
      {role: :assistant, text: "Done", tool_calls: []}
    ], run.messages
  end

  def test_starts_after_the_history_without_changing_it
    history = [{role: :user, text: "Before"}, {role: :assistant, text: "Answer", tool_calls: []}]
    run = run_with(FakeLLM.text("Done"), history:)

    run.call

    assert_equal history + [{role: :user, text: "Hi"}], @llm.requests.first[:messages]
    assert_equal 2, history.size
  end

  def test_records_the_final_answer_only_when_done
    run = run_with(FakeLLM.text("", stop: :refused))

    run.call

    assert_equal [{role: :user, text: "Hi"}], run.messages
  end

  def test_sends_the_tool_definitions
    run_with(FakeLLM.text("Done")).call

    assert_equal [TestTools::Echo.new.definition], @llm.requests.first[:tools]
  end
end
