# Only storytelling: it must work without tiny_agent.
require "minitest/autorun"
require "storytelling"

class ListenTest < Minitest::Test
  def test_returns_what_was_published_inside_the_block_in_order
    heard = Storytelling.listen do
      Storytelling.publish(:paid)
      Storytelling.publish(:shipped)
    end

    assert_equal [:paid, :shipped], heard
  end

  def test_publishing_with_no_one_listening_does_nothing
    assert_nil Storytelling.publish(:paid)
    assert_empty Storytelling.listen {}
  end

  def test_nested_blocks_each_hear_what_happens_inside_them
    inner = nil
    outer = Storytelling.listen do
      Storytelling.publish(:before)
      inner = Storytelling.listen { Storytelling.publish(:inside) }
      Storytelling.publish(:after)
    end

    assert_equal [:inside], inner
    assert_equal [:before, :inside, :after], outer
  end

  def test_stops_listening_when_the_block_raises
    assert_raises(IOError) { Storytelling.listen { raise IOError } }

    assert_empty Fiber[Storytelling::LISTENERS]
  end

  def test_hears_a_thread_started_inside_the_block
    heard = Storytelling.listen { Thread.new { Storytelling.publish(:from_a_thread) }.join }

    assert_equal [:from_a_thread], heard
  end

  def test_does_not_hear_other_threads
    started = Queue.new
    go = Queue.new
    other = Thread.new do
      started << true
      go.pop
      Storytelling.publish(:elsewhere)
    end
    started.pop

    heard = Storytelling.listen do
      go << true
      other.join
    end

    assert_empty heard
  end
end
