require "test_helper"

# The loop with no limit at all.
class LoopTest < Minitest::Test
  include MessageHelpers

  class Host
    include TinyAgent::Agent::Run::Loop

    attr_reader :messages, :turns

    def initialize(llm, toolbox)
      @llm = llm
      @toolbox = toolbox
      @messages = [{role: :user, text: "Hi"}]
      @turns = 0
    end

    private

    attr_reader :llm, :toolbox
  end

  def host(*responses)
    @llm = FakeLLM.new(*responses)
    Host.new(@llm, TinyAgent::Toolbox.new([TestTools::Echo.new]))
  end

  def test_runs_the_tools_until_the_model_answers
    loop = host(FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo", {word: "a"})), FakeLLM.text("Done"))

    assert_equal TinyAgent::Result.new(status: :ok, text: "Done"), loop.call
    assert_equal 2, loop.turns
    assert_equal [tool_result("toolu_1", "echo a")], loop.messages[2][:results]
  end

  def test_sends_no_options_of_its_own
    host(FakeLLM.text("Done")).call

    assert_nil @llm.requests.first[:timeout]
  end
end
