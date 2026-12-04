require "minitest/autorun"
require "tiny_agent"
require_relative "fake_client"

class ResultTest < Minitest::Test
  def test_end_turn_is_ok_with_all_text_blocks_joined
    response = FakeClient::Response.new(:end_turn, [
      FakeClient::TextBlock.new(:text, "Hello, "),
      FakeClient.call("toolu_1", "echo"),
      FakeClient::TextBlock.new(:text, "world")
    ])

    assert_equal TinyAgent::Result.new(status: :ok, text: "Hello, world"), TinyAgent::Result.from(response)
  end

  def test_max_tokens_is_truncated_and_keeps_the_partial_text
    result = TinyAgent::Result.from(FakeClient.text("Part", stop_reason: :max_tokens))

    assert_equal TinyAgent::Result.new(status: :truncated, text: "Part"), result
  end

  def test_refusal_is_refused_without_text
    result = TinyAgent::Result.from(FakeClient.text("No", stop_reason: :refusal))

    assert_equal TinyAgent::Result.new(status: :refused, text: ""), result
  end

  def test_any_other_stop_reason_is_unexpected_stop
    result = TinyAgent::Result.from(FakeClient.text("?", stop_reason: :pause_turn))

    assert_equal TinyAgent::Result.new(status: :unexpected_stop, text: ""), result
  end
end
