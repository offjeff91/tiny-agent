require "test_helper"

class ProposalsMemoryTest < Minitest::Test
  def setup
    @store = TinyAgent::Proposals::Memory.new
    @proposal = TinyAgent::Proposal.new(owner: "ana", tool: "delete_note", input: {id: 1}, tool_call_id: "toolu_1")
    @store.save(@proposal)
  end

  def test_the_owner_takes_a_pending_proposal
    assert_equal @proposal, @store.take(@proposal.id, owner: "ana")
  end

  def test_a_proposal_is_taken_once
    @store.take(@proposal.id, owner: "ana")

    assert_equal :already_taken, @store.take(@proposal.id, owner: "ana")
  end

  def test_someone_else_cannot_take_it_and_it_stays_pending
    assert_equal :wrong_owner, @store.take(@proposal.id, owner: "bob")
    assert_equal @proposal, @store.take(@proposal.id, owner: "ana")
  end

  def test_an_unknown_id_is_not_found
    assert_equal :not_found, @store.take("p_nope", owner: "ana")
  end

  def test_two_threads_taking_at_once_get_it_once
    takers = Array.new(8) { Thread.new { @store.take(@proposal.id, owner: "ana") } }

    assert_equal 1, takers.map(&:value).count(@proposal)
  end
end
