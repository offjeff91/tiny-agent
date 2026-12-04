require "minitest/autorun"
require "tiny_agent"
require_relative "fake_llm"
require_relative "test_tools"

class ConfigurationTest < Minitest::Test
  def teardown
    %i[@llm @max_calls].each do |name|
      TinyAgent.remove_instance_variable(name) if TinyAgent.instance_variable_defined?(name)
    end
    Object.send(:remove_const, :Tools) if Object.const_defined?(:Tools)
  end

  def test_agent_before_configure_raises
    assert_raises(TinyAgent::NotConfigured) { TinyAgent.agent }
  end

  def test_provider_builds_that_adapter_with_the_other_keys
    # Builds a real SDK client with a dummy key; nothing is sent.
    TinyAgent.configure(provider: "anthropic", model: "test-model", max_tokens: 100, api_key: "test-key")

    assert_instance_of TinyAgent::Providers::Anthropic, TinyAgent.agent.send(:llm)
  end

  def test_a_key_the_adapter_does_not_take_is_rejected
    error = assert_raises(ArgumentError) do
      TinyAgent.configure(provider: "anthropic", model: "test-model", api_key: "test-key", temprature: 1)
    end

    assert_match(/temprature/, error.message)
  end

  def test_an_unknown_provider_is_rejected
    assert_raises(TinyAgent::Providers::UnknownProvider) { TinyAgent.configure(provider: "openai") }
  end

  def test_agent_uses_the_given_adapter_and_is_new_each_time
    llm = FakeLLM.new(FakeLLM.text("Hello"))
    TinyAgent.configure(llm:)

    assert_equal :ok, TinyAgent.agent.ask("Hi").status
    refute_same TinyAgent.agent, TinyAgent.agent
  end

  def test_the_agent_offers_every_tool_in_the_tools_module
    Object.const_set(:Tools, TestTools)
    llm = FakeLLM.new(FakeLLM.text("Hello"))
    TinyAgent.configure(llm:)
    TinyAgent.agent.ask("Hi")

    assert_equal ["boom", "echo"], llm.requests.first[:tools].map { |tool| tool[:name] }
  end

  def test_without_a_tools_module_the_agent_offers_none
    llm = FakeLLM.new(FakeLLM.text("Hello"))
    TinyAgent.configure(llm:)
    TinyAgent.agent.ask("Hi")

    assert_empty llm.requests.first[:tools]
  end

  def test_max_calls_reaches_the_agent
    llm = FakeLLM.new(FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo")), FakeLLM.text("Done"))
    TinyAgent.configure(llm:, max_calls: 1)

    assert_equal :turn_limit, TinyAgent.agent.ask("Hi").status
    assert_equal 1, llm.requests.size
  end

  def test_conversation_keeps_the_history_between_questions
    llm = FakeLLM.new(FakeLLM.text("900"), FakeLLM.text("132.40"))
    TinyAgent.configure(llm:)
    conversation = TinyAgent.conversation

    conversation.ask("Rent?")
    conversation.ask("And groceries?")

    assert_instance_of TinyAgent::Agent::Conversation, conversation
    assert_equal ["Rent?", "900", "And groceries?"], llm.requests[1][:messages].map { |message| message[:text] }
  end

  def test_conversation_before_configure_raises
    assert_raises(TinyAgent::NotConfigured) { TinyAgent.conversation }
  end

  def test_llm_with_provider_settings_is_rejected
    error = assert_raises(ArgumentError) do
      TinyAgent.configure(llm: FakeLLM.new, provider: "anthropic", modle: "x")
    end

    assert_equal "llm: replaces the provider settings; remove provider, modle", error.message
  end

  def test_llm_with_max_calls_is_accepted
    TinyAgent.configure(llm: FakeLLM.new, max_calls: 2)

    assert_equal 2, TinyAgent.agent.send(:max_calls)
  end
end
