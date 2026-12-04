require "minitest/autorun"
require "tiny_agent"
require_relative "fake_client"

class ConversationTest < Minitest::Test
  def test_starts_with_the_question_as_a_user_message
    conversation = TinyAgent::Conversation.new("Hi")

    assert_equal [{role: "user", content: "Hi"}], conversation.messages
  end

  def test_add_tool_turn_appends_the_assistant_response_and_the_tool_results
    conversation = TinyAgent::Conversation.new("Hi")
    response = FakeClient.tool_use(FakeClient.call("toolu_1", "echo"))
    results = [{type: "tool_result", tool_use_id: "toolu_1", content: "ok"}]

    conversation.add_tool_turn(response, results)

    assert_equal [
      {role: "user", content: "Hi"},
      {role: "assistant", content: response.content},
      {role: "user", content: results}
    ], conversation.messages
  end
end
