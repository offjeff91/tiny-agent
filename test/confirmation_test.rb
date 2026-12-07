require "test_helper"

# The path that runs a proposal, which only the app calls, after the user confirms.
class ConfirmationTest < Minitest::Test
  def setup
    @note = WriteTools::DeleteNote.new
    @store = TinyAgent::Proposals::Memory.new
    @confirmation = TinyAgent::Confirmation.new(toolbox: TinyAgent::Toolbox.new([@note]), proposals: @store)
  end

  def propose(input = {id: 1}, owner: "ana")
    TinyAgent::Proposal.new(owner:, tool: "delete_note", input:, tool_call_id: "toolu_1").tap { |proposal| @store.save(proposal) }
  end

  def test_confirming_runs_the_action_once
    execution = @confirmation.call(propose.id, owner: "ana")

    assert_equal :done, execution.status
    assert_equal "deleted note 1", execution.text
    assert_equal [{id: 1}], @note.deleted
  end

  def test_confirming_again_is_refused_and_does_not_run_it_again
    id = propose.id
    @confirmation.call(id, owner: "ana")

    execution = @confirmation.call(id, owner: "ana")

    assert_equal [:refused, :already_taken], [execution.status, execution.reason]
    assert_equal 1, @note.deleted.size
  end

  def test_another_owner_cannot_confirm
    execution = @confirmation.call(propose.id, owner: "bob")

    assert_equal [:refused, :wrong_owner], [execution.status, execution.reason]
    assert_empty @note.deleted
  end

  def test_a_target_that_changed_owner_since_the_proposal_is_refused
    id = propose.id
    @note.owners[1] = "bob"

    execution = @confirmation.call(id, owner: "ana")

    assert_equal [:refused, :not_owned], [execution.status, execution.reason]
    assert_empty @note.deleted
  end

  def test_an_unknown_proposal_is_refused
    assert_equal [:refused, :not_found], @confirmation.call("p_nope", owner: "ana").then { |execution| [execution.status, execution.reason] }
  end

  def test_an_action_that_raises_fails_without_its_message
    def @note.call(_input, owner:) = raise("SQL error near users.secret_column")

    execution = @confirmation.call(propose.id, owner: "ana")

    assert_equal :failed, execution.status
    refute_includes execution.text, "secret_column"
    assert_includes @confirmation.story, "secret_column"
  end

  def test_keys_outside_the_schema_never_reach_the_action
    @confirmation.call(propose({id: 1, admin: true}).id, owner: "ana")

    assert_equal [{id: 1}], @note.deleted
  end

  def test_the_loop_never_reaches_the_confirmation
    loop_files = Dir[File.expand_path("../lib/tiny_agent/{agent,agent/**,tools}/*.rb", __dir__)] + [File.expand_path("../lib/tiny_agent/agent.rb", __dir__)]

    refute_empty loop_files
    loop_files.each do |file|
      code = File.readlines(file).reject { |line| line.strip.start_with?("#") }.join
      refute_match(/Confirmation/, code, file)
    end
  end
end
