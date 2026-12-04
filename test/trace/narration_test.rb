require "test_helper"

class NarrationTest < Minitest::Test
  include ResetTinyAgent

  def usage(input, output) = TinyAgent::Usage.new(input_tokens: input, output_tokens: output)

  def answer(text, input, output) = TinyAgent::Response.new(stop: :done, text:, usage: usage(input, output))

  def configure(*responses, pricing: {input_per_million: 3.0, output_per_million: 15.0})
    TinyAgent.configure(llm: FakeLLM.new(*responses))
    Storytelling.configure(TinyAgent::Trace, pricing:)
  end

  def test_hears_every_question_asked_in_the_block_with_nothing_configured_for_it
    configure(answer("1,032.40", 1_000, 100), answer("900.00", 500, 50))

    narration = TinyAgent.narrate do
      TinyAgent.agent.ask("Balance?")
      TinyAgent.agent.ask("Rent?")
    end

    assert_equal ["Balance?", "Rent?"], narration.subjects.map(&:question)
    assert_equal TinyAgent::Usage.new(input_tokens: 1_500, output_tokens: 150), narration.total(:usage)
    assert_in_delta 0.0068, narration.total(:cost)
  end

  def test_keeps_what_the_block_returned
    configure(answer("Hello", 1, 1))

    narration = TinyAgent.narrate { TinyAgent.agent.ask("Hi") }

    assert_equal TinyAgent::Result.new(status: :ok, text: "Hello"), narration.value
  end

  def test_tells_each_story_then_the_totals
    configure(answer("One", 1_000, 100), answer("Two", 500, 50))

    text = TinyAgent.narrate {
      TinyAgent.agent.ask("First?")
      TinyAgent.agent.ask("Second?")
    }.to_s

    stories = text.split("\n\n")
    assert_match(/\AQuestion: "First\?"/, stories[0])
    assert_match(/\AQuestion: "Second\?"/, stories[2])
    assert_match(/\AIn total: questions: 2, \d+ ms, tokens: 1,500 in, 150 out, cost: \$0\.0068\.\z/, stories.last)
  end

  def test_without_pricing_there_is_no_cost
    configure(answer("Hello", 1, 1), pricing: nil)

    narration = TinyAgent.narrate { TinyAgent.agent.ask("Hi") }

    assert_nil narration.total(:cost)
    refute_match(/cost/, narration.to_s)
  end

  def test_a_block_with_no_questions_says_so
    assert_equal "No questions were asked.", TinyAgent.narrate { 1 + 1 }.to_s
  end

  def test_a_question_that_raises_is_heard_and_raises_again
    llm = Object.new
    def llm.chat(**) = raise(IOError, "connection reset")
    TinyAgent.configure(llm:)

    heard = Storytelling.listen do
      assert_raises(IOError) { TinyAgent.agent.ask("Hi") }
    end

    assert_equal [:error], heard.map(&:status)
  end
end
