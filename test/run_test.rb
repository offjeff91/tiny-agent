require "minitest/autorun"
require "tiny_agent"
require_relative "fake_llm"
require_relative "test_tools"

class RunTest < Minitest::Test
  def run_with(*responses)
    @llm = FakeLLM.new(*responses)
    toolbox = TinyAgent::Toolbox.new([TestTools::Echo.new])
    TinyAgent::Agent::Run.new("Hi", llm: @llm, toolbox:, max_calls: 6)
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
      {role: :tool, results: [TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "echo a")]}
    ], run.messages
  end

  def test_sends_the_tool_definitions
    run_with(FakeLLM.text("Done")).call

    assert_equal [TestTools::Echo.new.definition], @llm.requests.first[:tools]
  end
end
