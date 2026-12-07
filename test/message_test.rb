require "test_helper"

class MessageTest < Minitest::Test
  def test_a_misspelled_field_is_an_error_where_the_message_is_built
    assert_raises(ArgumentError) { TinyAgent::Message::User.new(txt: "Hi") }
    assert_raises(ArgumentError) { TinyAgent::Message::Tool.new(result: []) }
  end

  def test_a_field_the_role_does_not_have_is_an_error_where_it_is_read
    assert_raises(NoMethodError) { TinyAgent::Message::Tool.new(results: []).text }
  end

  def test_an_assistant_message_has_no_text_and_no_tool_calls_by_default
    assert_equal TinyAgent::Message::Assistant.new(text: "", tool_calls: []), TinyAgent::Message::Assistant.new
  end
end
