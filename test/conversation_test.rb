require "minitest/autorun"
require "tiny_agent"
require_relative "fake_llm"
require_relative "test_tools"

class ConversationTest < Minitest::Test
  def conversation_with(*responses, max_calls: 6)
    @llm = FakeLLM.new(*responses)
    toolbox = TinyAgent::Toolbox.new([TestTools::Echo.new])
    TinyAgent::Agent::Conversation.new(TinyAgent::Agent.new(llm: @llm, toolbox:, max_calls:))
  end

  def user(text) = {role: :user, text:}

  def answer(text) = {role: :assistant, text:, tool_calls: []}

  def test_starts_with_no_messages
    assert_empty conversation_with.messages
  end

  def test_the_second_question_sees_the_first_question_and_answer
    conversation = conversation_with(FakeLLM.text("900"), FakeLLM.text("132.40"))

    conversation.ask("How much did I spend on rent?")
    result = conversation.ask("And on groceries?")

    assert_equal :ok, result.status
    assert_equal "132.40", result.text
    assert_equal [user("How much did I spend on rent?"), answer("900"), user("And on groceries?")],
      @llm.requests[1][:messages]
  end

  def test_keeps_the_tool_turns_of_earlier_questions
    call = FakeLLM.call("toolu_1", "echo", {word: "a"})
    conversation = conversation_with(FakeLLM.tool_use(call), FakeLLM.text("Done"))

    conversation.ask("Echo a")

    assert_equal [:user, :assistant, :tool, :assistant], conversation.messages.map { |message| message[:role] }
  end

  def test_a_question_that_does_not_end_ok_is_left_out_of_the_history
    conversation = conversation_with(
      FakeLLM.text("Hello"),
      FakeLLM.text("", stop: :refused),
      FakeLLM.text("Fine")
    )

    conversation.ask("Hi")
    assert_equal :refused, conversation.ask("Bad question").status
    conversation.ask("How are you?")

    assert_equal [user("Hi"), answer("Hello"), user("How are you?")], @llm.requests[2][:messages]
  end

  def test_a_question_cut_off_by_the_turn_limit_leaves_no_tool_calls_behind
    loop_forever = Array.new(2) { |i| FakeLLM.tool_use(FakeLLM.call("toolu_#{i}", "echo")) }
    conversation = conversation_with(*loop_forever, max_calls: 1)

    assert_equal :turn_limit, conversation.ask("Loop").status
    assert_empty conversation.messages
  end
end
