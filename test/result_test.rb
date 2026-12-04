require "minitest/autorun"
require "tiny_agent"

class ResultTest < Minitest::Test
  def from(stop, text)
    TinyAgent::Result.from(TinyAgent::Response.new(stop:, text:))
  end

  def test_done_is_ok_with_the_text
    assert_equal TinyAgent::Result.new(status: :ok, text: "Hello"), from(:done, "Hello")
  end

  def test_truncated_keeps_the_partial_text
    assert_equal TinyAgent::Result.new(status: :truncated, text: "Part"), from(:truncated, "Part")
  end

  def test_refused_has_no_text
    assert_equal TinyAgent::Result.new(status: :refused, text: ""), from(:refused, "No")
  end

  def test_any_other_stop_is_unexpected_stop
    assert_equal TinyAgent::Result.new(status: :unexpected_stop, text: ""), from(:other, "?")
  end
end
