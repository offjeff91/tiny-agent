require "test_helper"

# What Agent adds to Run: its configuration, and the history kept with keep: true.
# The loop itself is tested in run_test.rb.
class AgentTest < Minitest::Test
  include MessageHelpers
  include ResetTinyAgent

  # recorders: is a telling setting (Storytelling.configure); pricing: is
  # the agent's (TinyAgent.configure).
  def agent_with(*responses, recorders: [], pricing: nil, **options)
    Storytelling.configure(TinyAgent, recorders:)
    TinyAgent.configure(llm: FakeLLM.new, pricing:)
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

  def test_deadline_defaults_to_75_seconds
    agent_with(FakeLLM.text("Hello")).ask("Hi")

    assert_in_delta 75, @llm.requests.first[:timeout], 1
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
    run = agent_with(FakeLLM.text("Hello")).run("Hi", history: TinyAgent::History.new([user("Before"), answer("Answer")]))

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

    assert_equal [TinyAgent::Message::User, TinyAgent::Message::Assistant, TinyAgent::Message::Tool, TinyAgent::Message::Assistant], agent.messages.map(&:class)
  end

  def test_keep_leaves_out_a_question_that_does_not_end_ok
    agent = agent_with(FakeLLM.text("Hello"), FakeLLM.text("", stop: :refused), FakeLLM.text("Fine"), keep: true)

    agent.ask("Hi")
    assert_equal :refused, agent.ask("Bad question").status
    agent.ask("How are you?")

    assert_equal [user("Hi"), answer("Hello"), user("How are you?")], @llm.requests[2][:messages]
  end

  def test_keep_leaves_out_a_question_that_ran_out_of_time
    agent = agent_with(FakeLLM.text("Hello"), keep: true, deadline: 0)

    assert_equal :timed_out, agent.ask("Hi").status
    assert_empty agent.messages
    assert_empty @llm.requests
  end

  def test_keep_leaves_out_a_question_the_provider_failed
    agent = agent_with(FakeLLM.text("Hello"), FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo", {word: "a"})), TinyAgent::Providers::Unavailable.new("Connection error."), FakeLLM.text("Fine"), keep: true)
    agent.ask("Hi")

    assert_equal :provider_error, agent.ask("Run echo").status
    assert_equal [user("Hi"), answer("Hello")], agent.messages
  end

  def test_ask_saves_the_proposals_of_a_complete_answer_for_their_owner
    store = TinyAgent::Proposals::Memory.new
    llm = FakeLLM.new(FakeLLM.tool_use(FakeLLM.call("toolu_1", "delete_note", {id: 1})), FakeLLM.text("Proposed."))
    agent = TinyAgent::Agent.new(llm:, toolbox: TinyAgent::Toolbox.new([WriteTools::DeleteNote.new]), proposals: store)

    proposal = agent.ask("Delete note 1", owner: "ana").proposals.first

    assert_equal "ana", proposal.owner
    assert_equal proposal, store.take(proposal.id, owner: "ana")
  end

  def test_keep_after_a_turn_limit_goes_on_from_the_last_good_answer
    agent = agent_with(FakeLLM.text("Hello"), *endless_tool_calls(1), keep: true, max_calls: 1)

    agent.ask("Hi")
    assert_equal :turn_limit, agent.ask("Loop").status

    assert_equal [user("Hi"), answer("Hello")], agent.messages
  end

  def test_ask_hands_the_trace_to_every_recorder
    memory = Storytelling::Recorders::Memory.new
    other = Storytelling::Recorders::Memory.new

    agent_with(FakeLLM.text("Hello"), recorders: [memory, other]).ask("Hi")

    assert_equal "Hi", memory.last.question
    assert_equal :ok, memory.last.status
    assert_same memory.last, other.last
  end

  def test_a_question_that_raises_is_recorded_and_raises_again
    llm = Object.new
    def llm.chat(**) = raise(IOError, "connection reset")
    memory = Storytelling::Recorders::Memory.new
    Storytelling.configure(TinyAgent, recorders: [memory])

    assert_raises(IOError) { TinyAgent::Agent.new(llm:).ask("Hi") }
    assert_equal :error, memory.last.status
  end

  def test_a_recorder_that_fails_does_not_break_the_answer
    broken = Object.new
    def broken.record(_trace) = raise(IOError, "disk full")
    memory = Storytelling::Recorders::Memory.new
    agent = agent_with(FakeLLM.text("Hello"), recorders: [broken, memory])

    result = nil
    _, warning = capture_io { result = agent.ask("Hi") }

    assert_equal :ok, result.status
    assert_match(/could not record a TinyAgent::Agent::Run::Told: IOError: disk full/, warning)
    assert_equal "Hi", memory.last.question
  end

  def test_a_run_called_by_hand_is_recorded_too
    memory = Storytelling::Recorders::Memory.new

    agent_with(FakeLLM.text("Hello"), recorders: [memory]).run("Hi").call

    assert_equal "Hi", memory.last.question
  end

  def test_ask_and_run_both_publish_their_trace
    agent = agent_with(FakeLLM.text("One"), FakeLLM.text("Two"))

    heard = Storytelling.listen do
      agent.ask("Asked")
      agent.run("Run").call
    end

    assert_equal ["Asked", "Run"], heard.map(&:question)
  end

  def test_pricing_reaches_the_trace
    pricing = {input_tokens: 3.0, output_tokens: 15.0}
    response = TinyAgent::Response.new(stop: :done, text: "Hello", usage: TinyAgent::Usage.new(input_tokens: 1_000, output_tokens: 100))

    run = agent_with(response, pricing:).run("Hi")
    run.call

    assert_in_delta 0.0045, run.story.told.usage.cost
  end
end
