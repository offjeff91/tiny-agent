require "test_helper"

# The loop for one question: what it sends, which tools it runs, and when it stops.
class RunTest < Minitest::Test
  include ResetTinyAgent
  include MessageHelpers

  def setup
    @echo = TestTools::Echo.new
    @toolbox = TinyAgent::Toolbox.new([@echo, TestTools::Boom.new])
  end

  def run_with(*responses, history: TinyAgent::History.new, max_calls: 6, deadline: 75, clock: FakeClock.new, &on_call)
    @llm = FakeLLM.new(*responses, &on_call)
    @clock = clock
    TinyAgent::Agent::Run.new("Hi", setup: setup_for(@llm, max_calls:, deadline:, clock:), history:)
  end

  def setup_for(llm, clock: FakeClock.new, **limits)
    TinyAgent::Agent::Run::Setup.new(llm:, toolbox: @toolbox, limits: TinyAgent::Agent::Limits.new(**limits), clock:)
  end

  # A clock that stands still, and a run whose every model call takes
  # seconds on it.
  def run_taking(seconds, *responses, deadline: 75)
    clock = FakeClock.new(step: 0)
    run_with(*responses, deadline:, clock:) { clock.advance(seconds) }
  end

  def echo_call(id) = FakeLLM.tool_use(FakeLLM.call(id, "echo", {word: id}))

  def usage(input, output) = TinyAgent::Usage.new(input_tokens: input, output_tokens: output)

  # The messages sent on the given model call, counting from 1.
  def sent_on(call_number)
    @llm.requests[call_number - 1][:messages]
  end

  def test_before_call_it_holds_only_the_question
    run = run_with

    assert_equal [user("Hi")], run.messages
    assert_equal 0, run.turns
    assert_empty @llm.requests
  end

  def test_a_text_answer_ends_the_run_after_one_call
    run = run_with(FakeLLM.text("Hello"))

    assert_equal TinyAgent::Result.new(status: :ok, text: "Hello"), run.call
    assert_equal 1, run.turns
    assert_equal [user("Hi"), answer("Hello")], run.messages
  end

  def test_sends_the_tool_definitions_on_every_call
    run_with(FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo")), FakeLLM.text("Done")).call

    definitions = [TestTools::Echo.new.definition, TestTools::Boom.new.definition]
    assert_equal [definitions, definitions], @llm.requests.map { |request| request[:tools] }
  end

  def test_runs_the_tool_the_model_asks_for_and_sends_back_its_result
    call = FakeLLM.call("toolu_1", "echo", {word: "a"})
    run = run_with(FakeLLM.tool_use(call), FakeLLM.text("Done"))

    assert_equal "Done", run.call.text
    assert_equal [{word: "a"}], @echo.inputs
    assert_equal 2, run.turns
    assert_equal [
      user("Hi"),
      TinyAgent::Message::Assistant.new(tool_calls: [call]),
      TinyAgent::Message::Tool.new(results: [tool_result("toolu_1", "echo a")])
    ], sent_on(2)
  end

  def test_cuts_a_long_tool_result_and_tells_the_model
    call = FakeLLM.call("toolu_1", "echo", {word: "x" * 20_000})
    run_with(FakeLLM.tool_use(call), FakeLLM.text("Done")).call

    content = sent_on(2).last.results.first.content
    assert_equal 12_000, content.byteindex("\n[cut:")
    assert content.end_with?("\n[cut: showing the first 12000 of 20005 bytes]")
  end

  def test_a_cut_never_leaves_half_a_character
    call = FakeLLM.call("toolu_1", "echo", {word: "ã" * 10_000}) # 2 bytes each, after the 5 bytes of "echo "
    run_with(FakeLLM.tool_use(call), FakeLLM.text("Done")).call

    content = sent_on(2).last.results.first.content
    assert content.valid_encoding?
    assert_equal 11_999, content.byteindex("\n[cut:")
  end

  def test_a_result_at_the_limit_is_sent_whole
    call = FakeLLM.call("toolu_1", "echo", {word: "x" * 11_995})
    run_with(FakeLLM.tool_use(call), FakeLLM.text("Done")).call

    assert_equal 12_000, sent_on(2).last.results.first.content.bytesize
  end

  def test_each_model_call_gets_the_time_left_until_the_deadline
    run = run_taking(30, echo_call("a"), echo_call("b"), echo_call("c"), FakeLLM.text("Done"))

    assert_equal TinyAgent::Result.new(status: :timed_out, text: ""), run.call
    assert_equal [75.0, 45.0, 15.0], @llm.requests.map { |request| request[:timeout] }
  end

  def test_past_the_deadline_the_tools_asked_for_are_not_run
    run = run_taking(80, echo_call("a"), FakeLLM.text("Done"))

    assert_equal :timed_out, run.call.status
    assert_equal 1, @llm.requests.size
    assert_empty @echo.inputs
  end

  def test_a_deadline_already_spent_calls_no_model
    run = run_taking(0, FakeLLM.text("Hello"), deadline: 0)

    assert_equal :timed_out, run.call.status
    assert_empty @llm.requests
  end

  def test_a_quick_question_is_not_changed_by_the_deadline
    run = run_taking(1, echo_call("a"), FakeLLM.text("Done"))

    assert_equal TinyAgent::Result.new(status: :ok, text: "Done"), run.call
    assert_equal 2, run.turns
    assert_equal ["a"], @echo.inputs.map { |input| input[:word] }
    assert_equal [75.0, 74.0], @llm.requests.map { |request| request[:timeout] }
  end

  def test_a_busy_model_is_asked_again_after_a_pause
    run = run_taking(0, FakeLLM.busy, FakeLLM.text("Hello"))

    assert_equal TinyAgent::Result.new(status: :ok, text: "Hello"), run.call
    assert_equal [1], @clock.sleeps
    assert_equal [75.0, 74.0], @llm.requests.map { |request| request[:timeout] }
    assert_equal 1, run.turns
  end

  def test_waits_as_long_as_the_server_asked
    run = run_taking(0, FakeLLM.busy(retry_after: 5), FakeLLM.text("Hello"))

    assert_equal :ok, run.call.status
    assert_equal [5], @clock.sleeps
  end

  def test_asks_again_twice_at_most_waiting_longer_each_time
    run = run_taking(0, FakeLLM.busy, FakeLLM.busy, FakeLLM.busy, FakeLLM.text("Hello"))

    assert_equal TinyAgent::Result.new(status: :provider_error, text: "", failure: :busy), run.call
    assert_equal [1, 2], @clock.sleeps
    assert_equal 3, @llm.requests.size
  end

  def test_does_not_wait_past_the_deadline
    run = run_taking(9.5, FakeLLM.busy, FakeLLM.text("Hello"), deadline: 10)

    assert_equal :provider_error, run.call.status
    assert_empty @clock.sleeps
    assert_equal 1, @llm.requests.size
  end

  def test_a_provider_failure_on_the_first_call_ends_the_question_without_raising
    run = run_with(TinyAgent::Providers::Rejected.new("401 invalid x-api-key (request_id: req_123)"))

    result = run.call

    assert_equal TinyAgent::Result.new(status: :provider_error, text: "", failure: :rejected), result
    refute result.retryable?
  end

  def test_a_provider_failure_after_a_tool_turn_runs_no_more_tools
    run = run_with(echo_call("a"), TinyAgent::Providers::Unavailable.new("Connection error."), echo_call("b"))

    result = run.call

    assert_equal :provider_error, result.status
    assert_equal :unavailable, result.failure
    assert result.retryable?
    assert_equal ["a"], @echo.inputs.map { |input| input[:word] }
    assert_equal 2, @llm.requests.size
  end

  def test_a_timed_out_model_call_ends_at_the_deadline_not_as_a_provider_error
    run = run_with(TinyAgent::Providers::Timeout.new("Request timed out."))

    assert_equal TinyAgent::Result.new(status: :timed_out, text: ""), run.call
  end

  def test_the_result_leaves_out_the_providers_message_and_the_story_tells_it
    run = run_with(TinyAgent::Providers::Rejected.new("400 messages: field required (request_id: req_123)"))

    result = run.call

    refute_includes result.to_a.join(" "), "req_123"
    assert_includes run.story, "req_123"
  end

  def test_an_error_that_is_not_the_providers_still_raises
    run = run_with(NoMethodError.new("undefined method 'chat'"))

    assert_raises(NoMethodError) { run.call }
  end

  def write_run(*responses, max_calls: 6)
    @note = WriteTools::DeleteNote.new
    @toolbox = TinyAgent::Toolbox.new([@echo, @note])
    @llm = FakeLLM.new(*responses)
    TinyAgent::Agent::Run.new("Hi", setup: setup_for(@llm, max_calls:), owner: "ana")
  end

  def test_a_write_the_model_asks_for_is_proposed_and_does_not_run
    run = write_run(FakeLLM.tool_use(FakeLLM.call("toolu_1", "delete_note", {id: 1})), FakeLLM.text("I proposed it."))

    result = run.call

    assert_empty @note.deleted
    assert_equal :ok, result.status
    assert_equal ["delete_note"], result.proposals.map(&:tool)
    assert_match(/Nothing has changed yet/, sent_on(2).last.results.first.content)
  end

  def test_a_read_and_a_write_in_one_response_answer_in_one_message
    calls = [FakeLLM.call("toolu_1", "echo", {word: "a"}), FakeLLM.call("toolu_2", "delete_note", {id: 1})]
    run = write_run(FakeLLM.tool_use(*calls), FakeLLM.text("Done"))

    run.call

    assert_equal [{word: "a"}], @echo.inputs
    assert_empty @note.deleted
    assert_equal ["toolu_1", "toolu_2"], sent_on(2).last.results.map(&:tool_call_id)
  end

  def test_a_question_without_a_complete_answer_gives_no_proposals
    responses = Array.new(3) { |i| FakeLLM.tool_use(FakeLLM.call("toolu_#{i}", "delete_note", {id: 1})) }

    result = write_run(*responses, max_calls: 2).call

    assert_equal :turn_limit, result.status
    assert_empty result.proposals
  end

  def test_the_story_tells_a_proposal_apart_from_a_tool_that_ran
    run = write_run(FakeLLM.tool_use(FakeLLM.call("toolu_1", "delete_note", {id: 1})), FakeLLM.text("Done"))
    run.call

    assert_includes run.story, %(Proposed delete_note {"id":1}: nothing runs until the user confirms.)
    refute_includes run.story, "Ran delete_note"
  end

  def test_answers_every_tool_call_of_one_response_in_one_message
    run_with(
      FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo", {word: "a"}), FakeLLM.call("toolu_2", "echo", {word: "b"})),
      FakeLLM.text("Done")
    ).call

    assert_equal [TinyAgent::Message::User, TinyAgent::Message::Assistant, TinyAgent::Message::Tool], sent_on(2).map(&:class)
    assert_equal [tool_result("toolu_1", "echo a"), tool_result("toolu_2", "echo b")], sent_on(2).last.results
  end

  def test_a_tool_that_raises_sends_an_error_result_and_the_run_goes_on
    result = run_with(FakeLLM.tool_use(FakeLLM.call("toolu_1", "boom")), FakeLLM.text("Sorry")).call

    assert_equal :ok, result.status
    assert_equal [tool_result("toolu_1", "Error: kaboom", error: true)], sent_on(2).last.results
  end

  def test_an_unknown_tool_sends_an_error_result_and_runs_nothing
    run_with(FakeLLM.tool_use(FakeLLM.call("toolu_1", "missing")), FakeLLM.text("Sorry")).call

    assert_empty @echo.inputs
    assert_equal [tool_result("toolu_1", "Error: unknown tool missing", error: true)], sent_on(2).last.results
  end

  def test_stops_with_turn_limit_after_max_calls_without_running_the_last_tools
    responses = Array.new(3) { |i| FakeLLM.tool_use(FakeLLM.call("toolu_#{i}", "echo")) }
    run = run_with(*responses, max_calls: 2)

    assert_equal TinyAgent::Result.new(status: :turn_limit, text: ""), run.call
    assert_equal 2, @llm.requests.size
    assert_equal 1, @echo.inputs.size
  end

  def test_a_truncated_response_runs_none_of_its_tools_and_records_nothing
    tool_call = FakeLLM.call("toolu_1", "echo", {word: "x"})
    run = run_with(TinyAgent::Response.new(stop: :truncated, text: "Partial", tool_calls: [tool_call]))

    assert_equal TinyAgent::Result.new(status: :truncated, text: "Partial"), run.call
    assert_empty @echo.inputs
    assert_equal [user("Hi")], run.messages
  end

  def test_starts_after_the_history_without_changing_it
    history = TinyAgent::History.new([user("Before"), answer("Answer")])

    run_with(FakeLLM.text("Done"), history:).call

    assert_equal [user("Before"), answer("Answer"), user("Hi")], sent_on(1)
    assert_equal [user("Before"), answer("Answer")], history.to_a
  end

  def test_the_trace_records_each_model_call_and_tool_run_in_order
    call = FakeLLM.call("toolu_1", "echo", {word: "a"})
    run = run_with(
      TinyAgent::Response.new(stop: :tool_use, text: "Let me check.", tool_calls: [call], usage: usage(100, 20)),
      TinyAgent::Response.new(stop: :done, text: "Done", usage: usage(150, 10))
    )

    run.call

    # FakeClock moves 0.5 s on every read, the deadline's reads included:
    # a model call reads it twice more, to check and to send the time left,
    # and a tool turn once more, to check.
    first, tool, last = run.story.told.steps
    assert_equal [:ask_model, [], "Let me check.", 1.5], [first.name, first.args, first.value.text, first.duration]
    assert_equal [:run_tools, ["echo a"], 1.0], [tool.name, tool.value.results.map(&:content), tool.duration]
    assert_equal ["Done", usage(150, 10)], [last.value.text, last.value.usage]
  end

  def test_the_trace_tells_how_the_run_ended_and_its_totals
    TinyAgent.configure(llm: FakeLLM.new, pricing: {input_tokens: 3.0, output_tokens: 15.0})
    run = run_with(TinyAgent::Response.new(stop: :done, text: "Hello", usage: usage(1_000, 100)))

    run.call

    trace = run.story.told
    assert_equal "Hi", trace.question
    assert_equal :ok, trace.status
    assert_equal Time.utc(2026, 12, 4, 10, 0, 0), trace.started_at
    assert_equal 3.0, trace.duration # six reads of a clock that moves 0.5 s on each
    assert_equal [1_000, 100], [trace.usage.input_tokens, trace.usage.output_tokens]
    assert_in_delta 0.0045, trace.usage.cost
  end

  def test_the_trace_counts_the_history_sent_before_the_question
    run = run_with(FakeLLM.text("Done"), history: TinyAgent::History.new([user("Before"), answer("Answer")]))

    run.call

    assert_equal 2, run.story.told.history_size
  end

  def test_a_turn_limit_is_recorded_in_the_trace
    run = run_with(FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo")), max_calls: 1)

    run.call

    assert_equal :turn_limit, run.story.told.status
  end

  def test_publishes_the_trace_when_it_ends
    run = run_with(FakeLLM.text("Hello"))

    heard = Storytelling.listen { run.call }

    assert_equal [run.story.told], heard
  end

  def test_there_is_no_trace_before_the_run_starts
    assert_nil run_with(FakeLLM.text("Hello")).story
  end

  def test_a_model_call_that_raises_is_recorded_and_raised_again
    llm = Object.new
    def llm.chat(**) = raise(IOError, "connection reset")
    run = TinyAgent::Agent::Run.new("Hi", setup: setup_for(llm))

    heard = Storytelling.listen { assert_raises(IOError) { run.call } }
    assert_equal [run.story.told], heard
    assert_equal :error, run.story.told.status
    assert_equal "IOError: connection reset", run.story.told.error
    assert run.story.told.finished_at
  end
end
