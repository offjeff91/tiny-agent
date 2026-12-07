require "test_helper"

class ToolboxTest < Minitest::Test
  include MessageHelpers

  def setup
    @echo = TestTools::Echo.new
    @toolbox = TinyAgent::Toolbox.new([@echo, TestTools::Boom.new])
  end

  def test_definitions_lists_every_tool
    assert_equal ["echo", "boom"], @toolbox.definitions.map { |definition| definition[:name] }
  end

  def test_find_returns_the_tool_with_that_name
    assert_same @echo, @toolbox.find("echo")
  end

  def test_run_answers_a_call_with_its_tools_result
    assert_equal tool_result("toolu_1", "echo a"), @toolbox.run(FakeLLM.call("toolu_1", "echo", {word: "a"}))
  end

  def test_run_all_answers_every_call_in_order_even_when_one_fails
    calls = [FakeLLM.call("toolu_1", "boom"), FakeLLM.call("toolu_2", "echo", {word: "b"}), FakeLLM.call("toolu_3", "missing")]

    turn = @toolbox.run_all(calls)

    assert_equal calls, turn.calls
    assert_equal [
      tool_result("toolu_1", "Error: kaboom", error: true),
      tool_result("toolu_2", "echo b"),
      tool_result("toolu_3", "Error: unknown tool missing", error: true)
    ], turn.results
    assert turn.failed
  end

  def test_find_an_unknown_name_returns_a_missing_tool_that_answers_with_an_error
    tool = @toolbox.find("missing")

    assert_instance_of TinyAgent::MissingTool, tool
    assert_equal(TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "Error: unknown tool missing", error: true),
      tool.result_for(FakeLLM.call("toolu_1", "missing")))
  end

  def write_toolbox
    @note = WriteTools::DeleteNote.new
    @undeclared = WriteTools::Undeclared.new
    TinyAgent::Toolbox.new([@echo, @note, @undeclared])
  end

  def test_a_write_is_proposed_and_its_action_does_not_run
    calls = [FakeLLM.call("toolu_1", "delete_note", {id: 1})]
    turn = write_toolbox.run_all(calls, owner: "ana")

    assert_empty @note.deleted
    proposal = turn.proposals.first
    assert_equal ["delete_note", {id: 1}, "ana"], [proposal.tool, proposal.input, proposal.owner]
    answer = turn.answers(calls).first
    assert_match(/Nothing has changed yet/, answer.content)
    assert_match(/must confirm/, answer.content)
    refute answer.error
  end

  def test_keys_outside_the_schema_never_reach_the_proposal
    turn = write_toolbox.run_all([FakeLLM.call("toolu_1", "delete_note", {id: 1, user_id: "bob", admin: true})], owner: "ana")

    assert_equal({id: 1}, turn.proposals.first.input)
  end

  def test_a_tool_that_says_nothing_is_only_proposed
    turn = write_toolbox.run_all([FakeLLM.call("toolu_1", "undeclared")], owner: "ana")

    assert_empty @undeclared.calls
    assert_equal ["undeclared"], turn.proposals.map(&:tool)
  end

  def test_a_write_on_someone_elses_target_is_not_proposed
    turn = write_toolbox.run_all([FakeLLM.call("toolu_1", "delete_note", {id: 1})], owner: "bob")

    assert_empty turn.proposals
    assert turn.results.first.error
  end

  def test_a_read_and_a_write_in_one_turn_run_the_read_and_propose_the_write
    calls = [FakeLLM.call("toolu_1", "echo", {word: "a"}), FakeLLM.call("toolu_2", "delete_note", {id: 1})]

    turn = write_toolbox.run_all(calls, owner: "ana")

    assert_equal [{word: "a"}], @echo.inputs
    assert_empty @note.deleted
    assert_equal ["toolu_1", "toolu_2"], turn.answers(calls).map(&:tool_call_id)
    assert_equal "echo a", turn.answers(calls).first.content
    assert_equal ["delete_note"], turn.proposals.map(&:tool)
  end
end
