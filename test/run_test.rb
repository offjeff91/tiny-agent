require "minitest/autorun"
require "tiny_agent"
require_relative "fake_client"
require_relative "test_tools"

class RunTest < Minitest::Test
  def run_with(*responses)
    @client = FakeClient.new(*responses)
    toolbox = TinyAgent::Toolbox.new([TestTools::Echo.new])
    TinyAgent::Agent::Run.new("Hi", client: @client, model: "test-model", toolbox:, max_tokens: 100, max_turns: 6)
  end

  def test_starts_with_the_question_as_a_user_message
    run = run_with

    assert_equal [{role: "user", content: "Hi"}], run.messages
    assert_equal 0, run.turns
  end

  def test_a_tool_turn_adds_the_assistant_response_and_the_tool_results
    tool_use = FakeClient.tool_use(FakeClient.call("toolu_1", "echo", {word: "a"}))
    run = run_with(tool_use, FakeClient.text("Done"))

    result = run.call

    assert_equal :ok, result.status
    assert_equal 2, run.turns
    assert_equal [
      {role: "user", content: "Hi"},
      {role: "assistant", content: tool_use.content},
      {role: "user", content: [{type: "tool_result", tool_use_id: "toolu_1", content: "echo a"}]}
    ], run.messages
  end

  def test_sends_the_settings_it_was_given
    run_with(FakeClient.text("Done")).call

    request = @client.requests.first
    assert_equal "test-model", request[:model]
    assert_equal 100, request[:max_tokens]
    assert_equal ["echo"], request[:tools].map { |tool| tool[:name] }
  end
end
