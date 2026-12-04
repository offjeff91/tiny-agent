require "test_helper"

# What Agent adds to Run: its configuration, and the history kept with keep: true.
# The loop itself is tested in run_test.rb.
class AgentTest < Minitest::Test
  include MessageHelpers

  def agent_with(*responses, **options)
    @llm = FakeLLM.new(*responses)
    TinyAgent::Agent.new(llm: @llm, toolbox: TinyAgent::Toolbox.new([TestTools::Echo.new]), **options)
  end

  def endless_tool_calls(count)
    Array.new(count) { |i| FakeLLM.tool_use(FakeLLM.call("toolu_#{i}", "echo")) }
  end

  def test_ask_runs_the_question_with_the_agents_tools
    result = agent_with(FakeLLM.text("Hello")).ask("Hi")

    assert_equal TinyAgent::Result.new(status: :ok, text: "Hello"), result
    assert_equal [user("Hi")], @llm.requests.first[:messages]
    assert_equal ["echo"], @llm.requests.first[:tools].map { |tool| tool[:name] }
  end

  def test_max_calls_defaults_to_six
    assert_equal :turn_limit, agent_with(*endless_tool_calls(7)).ask("Loop").status
    assert_equal 6, @llm.requests.size
  end

  def test_max_calls_sets_the_limit
    assert_equal :turn_limit, agent_with(*endless_tool_calls(3), max_calls: 2).ask("Loop").status
    assert_equal 2, @llm.requests.size
  end

  def test_without_a_toolbox_it_offers_no_tools
    @llm = FakeLLM.new(FakeLLM.text("Hello"))
    TinyAgent::Agent.new(llm: @llm).ask("Hi")

    assert_empty @llm.requests.first[:tools]
  end

  def test_run_builds_a_run_that_has_not_started
    run = agent_with(FakeLLM.text("Hello")).run("Hi", history: [user("Before"), answer("Answer")])

    assert_instance_of TinyAgent::Agent::Run, run
    assert_equal [user("Before"), answer("Answer"), user("Hi")], run.messages
    assert_empty @llm.requests
  end

  def test_by_default_each_question_starts_from_nothing
    agent = agent_with(FakeLLM.text("One"), FakeLLM.text("Two"))

    agent.ask("First")
    agent.ask("Second")

    assert_equal [user("Second")], @llm.requests[1][:messages]
    assert_empty agent.messages
  end

  def test_keep_sends_the_earlier_questions_and_answers
    agent = agent_with(FakeLLM.text("900"), FakeLLM.text("132.40"), keep: true)

    agent.ask("How much did I spend on rent?")
    agent.ask("And on groceries?")

    assert_equal [user("How much did I spend on rent?"), answer("900"), user("And on groceries?")],
      @llm.requests[1][:messages]
  end

  def test_keep_keeps_the_tool_turns
    agent = agent_with(FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo", {word: "a"})), FakeLLM.text("Done"), keep: true)

    agent.ask("Echo a")

    assert_equal [:user, :assistant, :tool, :assistant], agent.messages.map { |message| message[:role] }
  end

  def test_keep_leaves_out_a_question_that_does_not_end_ok
    agent = agent_with(FakeLLM.text("Hello"), FakeLLM.text("", stop: :refused), FakeLLM.text("Fine"), keep: true)

    agent.ask("Hi")
    assert_equal :refused, agent.ask("Bad question").status
    agent.ask("How are you?")

    assert_equal [user("Hi"), answer("Hello"), user("How are you?")], @llm.requests[2][:messages]
  end

  def test_keep_after_a_turn_limit_goes_on_from_the_last_good_answer
    agent = agent_with(FakeLLM.text("Hello"), *endless_tool_calls(1), keep: true, max_calls: 1)

    agent.ask("Hi")
    assert_equal :turn_limit, agent.ask("Loop").status

    assert_equal [user("Hi"), answer("Hello")], agent.messages
  end
end
