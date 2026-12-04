require "minitest/autorun"
require "tiny_agent"
require_relative "fake_llm"
require_relative "test_tools"

class AgentTest < Minitest::Test
  def setup
    @echo = TestTools::Echo.new
    @toolbox = TinyAgent::Toolbox.new([@echo, TestTools::Boom.new])
  end

  def agent_with(*responses)
    @llm = FakeLLM.new(*responses)
    TinyAgent::Agent.new(llm: @llm, toolbox: @toolbox)
  end

  # The ToolResults the agent sent on the given call (1-based).
  def tool_results_sent_on(call_number)
    @llm.requests[call_number - 1][:messages].last[:results]
  end

  def tool_result(id, content, error: false)
    TinyAgent::ToolResult.new(tool_call_id: id, content:, error:)
  end

  def test_done_returns_ok_with_the_text
    result = agent_with(FakeLLM.text("Hello")).ask("Hi")

    assert_equal :ok, result.status
    assert_equal "Hello", result.text
    assert_equal 1, @llm.requests.size
    assert_equal ["echo", "boom"], @llm.requests.first[:tools].map { |tool| tool[:name] }
  end

  def test_tool_use_runs_the_tool_and_sends_its_result
    result = agent_with(
      FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo", {word: "hi"})),
      FakeLLM.text("Done")
    ).ask("Echo hi")

    assert_equal :ok, result.status
    assert_equal "Done", result.text
    assert_equal [{word: "hi"}], @echo.inputs
    assert_equal [tool_result("toolu_1", "echo hi")], tool_results_sent_on(2)
  end

  def test_two_tool_uses_in_one_response_send_two_results_in_one_message
    agent_with(
      FakeLLM.tool_use(
        FakeLLM.call("toolu_1", "echo", {word: "a"}),
        FakeLLM.call("toolu_2", "echo", {word: "b"})
      ),
      FakeLLM.text("Done")
    ).ask("Echo a and b")

    sent = @llm.requests[1][:messages]
    assert_equal [:user, :assistant, :tool], sent.map { |message| message[:role] }
    assert_equal ["toolu_1", "toolu_2"], tool_results_sent_on(2).map(&:tool_call_id)
  end

  def test_truncated_returns_truncated_without_running_tools
    response = TinyAgent::Response.new(stop: :truncated, text: "Partial", tool_calls: [FakeLLM.call("toolu_1", "echo", {word: "x"})])
    result = agent_with(response).ask("Long question")

    assert_equal :truncated, result.status
    assert_equal "Partial", result.text
    assert_empty @echo.inputs
    assert_equal 1, @llm.requests.size
  end

  def test_refused_returns_refused
    result = agent_with(FakeLLM.text("", stop: :refused)).ask("Bad question")

    assert_equal :refused, result.status
    assert_equal "", result.text
  end

  def test_other_stop_returns_unexpected_stop
    result = agent_with(FakeLLM.text("?", stop: :other)).ask("Question")

    assert_equal :unexpected_stop, result.status
    assert_equal "", result.text
  end

  def test_stops_at_six_calls_with_turn_limit
    responses = Array.new(7) { |i| FakeLLM.tool_use(FakeLLM.call("toolu_#{i}", "echo")) }
    result = agent_with(*responses).ask("Loop forever")

    assert_equal :turn_limit, result.status
    assert_equal 6, @llm.requests.size
  end

  def test_max_calls_sets_the_limit
    responses = Array.new(3) { |i| FakeLLM.tool_use(FakeLLM.call("toolu_#{i}", "echo")) }
    @llm = FakeLLM.new(*responses)
    result = TinyAgent::Agent.new(llm: @llm, toolbox: @toolbox, max_calls: 2).ask("Loop")

    assert_equal :turn_limit, result.status
    assert_equal 2, @llm.requests.size
  end

  def test_tool_that_raises_becomes_an_error_result
    result = agent_with(
      FakeLLM.tool_use(FakeLLM.call("toolu_1", "boom")),
      FakeLLM.text("Sorry")
    ).ask("Blow up")

    assert_equal :ok, result.status
    assert_equal [tool_result("toolu_1", "Error: kaboom", error: true)], tool_results_sent_on(2)
  end

  def test_unknown_tool_becomes_an_error_result_and_runs_nothing
    agent_with(
      FakeLLM.tool_use(FakeLLM.call("toolu_1", "missing")),
      FakeLLM.text("Sorry")
    ).ask("Use a missing tool")

    assert_empty @echo.inputs
    assert_equal [tool_result("toolu_1", "Error: unknown tool missing", error: true)], tool_results_sent_on(2)
  end

  def test_without_a_toolbox_the_agent_offers_no_tools
    @llm = FakeLLM.new(FakeLLM.text("Hello"))
    TinyAgent::Agent.new(llm: @llm).ask("Hi")

    assert_empty @llm.requests.first[:tools]
  end

  def test_run_builds_a_run_that_has_not_started
    run = agent_with(FakeLLM.text("Hello")).run("Hi")

    assert_instance_of TinyAgent::Agent::Run, run
    assert_equal 0, run.turns
    assert_empty @llm.requests
  end

  def test_run_starts_after_the_history
    history = [{role: :user, text: "Before"}, {role: :assistant, text: "Answer", tool_calls: []}]
    run = agent_with(FakeLLM.text("Hello")).run("Hi", history:)

    run.call

    assert_equal history + [{role: :user, text: "Hi"}], @llm.requests.first[:messages]
  end

  def test_one_agent_answers_questions_independently
    agent = agent_with(FakeLLM.text("One"), FakeLLM.text("Two"))

    agent.ask("First")
    agent.ask("Second")

    assert_equal [{role: :user, text: "Second"}], @llm.requests[1][:messages]
  end
end
