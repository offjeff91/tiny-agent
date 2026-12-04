require "minitest/autorun"
require "tiny_agent"
require_relative "fake_client"

class AgentTest < Minitest::Test
  def setup
    @executed = []
    executed = @executed
    @toolbox = TinyAgent::Toolbox.new([
      TinyAgent::Tool.new(
        name: "echo",
        description: "Returns its input.",
        input_schema: {type: "object", properties: {}},
        handler: ->(input) {
          executed << input
          "echo #{input[:word]}"
        }
      ),
      TinyAgent::Tool.new(
        name: "boom",
        description: "Always fails.",
        input_schema: {type: "object", properties: {}},
        handler: ->(_input) { raise "kaboom" }
      )
    ])
  end

  def agent_with(*responses)
    @client = FakeClient.new(*responses)
    TinyAgent::Agent.new(client: @client, model: "test-model", toolbox: @toolbox)
  end

  # The tool_result blocks the agent sent on the given call (1-based).
  def tool_results_sent_on(call_number)
    @client.requests[call_number - 1][:messages].last[:content]
  end

  def test_end_turn_returns_ok_with_the_text
    result = agent_with(FakeClient.text("Hello")).ask("Hi")

    assert_equal :ok, result.status
    assert_equal "Hello", result.text
    assert_equal 1, @client.requests.size
    assert_equal "test-model", @client.requests.first[:model]
  end

  def test_tool_use_runs_the_tool_and_sends_its_result
    result = agent_with(
      FakeClient.tool_use(FakeClient.call("toolu_1", "echo", {word: "hi"})),
      FakeClient.text("Done")
    ).ask("Echo hi")

    assert_equal :ok, result.status
    assert_equal "Done", result.text
    assert_equal [{word: "hi"}], @executed
    assert_equal [{type: "tool_result", tool_use_id: "toolu_1", content: "echo hi"}],
      tool_results_sent_on(2)
  end

  def test_two_tool_uses_in_one_response_send_two_results_in_one_message
    agent_with(
      FakeClient.tool_use(
        FakeClient.call("toolu_1", "echo", {word: "a"}),
        FakeClient.call("toolu_2", "echo", {word: "b"})
      ),
      FakeClient.text("Done")
    ).ask("Echo a and b")

    sent = @client.requests[1][:messages]
    assert_equal ["user", "assistant", "user"], sent.map { |message| message[:role] }
    assert_equal ["toolu_1", "toolu_2"], tool_results_sent_on(2).map { |block| block[:tool_use_id] }
  end

  def test_max_tokens_returns_truncated_without_running_tools
    response = FakeClient::Response.new(:max_tokens, [
      FakeClient::TextBlock.new(:text, "Partial"),
      FakeClient.call("toolu_1", "echo", {word: "x"})
    ])
    result = agent_with(response).ask("Long question")

    assert_equal :truncated, result.status
    assert_equal "Partial", result.text
    assert_empty @executed
    assert_equal 1, @client.requests.size
  end

  def test_refusal_returns_refused
    result = agent_with(FakeClient.text("", stop_reason: :refusal)).ask("Bad question")

    assert_equal :refused, result.status
    assert_equal "", result.text
  end

  def test_unknown_stop_reason_returns_unexpected_stop
    result = agent_with(FakeClient.text("?", stop_reason: :pause_turn)).ask("Question")

    assert_equal :unexpected_stop, result.status
    assert_equal "", result.text
  end

  def test_stops_at_six_calls_with_turn_limit
    responses = Array.new(7) { |i| FakeClient.tool_use(FakeClient.call("toolu_#{i}", "echo")) }
    agent = agent_with(*responses)
    result = agent.ask("Loop forever")

    assert_equal :turn_limit, result.status
    assert_equal 6, @client.requests.size
    assert_equal 6, agent.turns
  end

  def test_tool_that_raises_becomes_an_error_result
    result = agent_with(
      FakeClient.tool_use(FakeClient.call("toolu_1", "boom")),
      FakeClient.text("Sorry")
    ).ask("Blow up")

    assert_equal :ok, result.status
    assert_equal [{type: "tool_result", tool_use_id: "toolu_1", content: "Error: kaboom", is_error: true}],
      tool_results_sent_on(2)
  end

  def test_unknown_tool_becomes_an_error_result_and_runs_nothing
    agent_with(
      FakeClient.tool_use(FakeClient.call("toolu_1", "missing")),
      FakeClient.text("Sorry")
    ).ask("Use a missing tool")

    assert_empty @executed
    sent = tool_results_sent_on(2).first
    assert_equal true, sent[:is_error]
    assert_equal "toolu_1", sent[:tool_use_id]
    assert_match(/unknown tool missing/, sent[:content])
  end

  def test_messages_is_readable_after_ask
    agent = agent_with(FakeClient.text("Hello"))
    agent.ask("Hi")

    assert_equal [{role: "user", content: "Hi"}], agent.messages
  end
end
