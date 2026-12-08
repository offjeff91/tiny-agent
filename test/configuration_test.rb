require "test_helper"

# TinyAgent.configure and TinyAgent.agent: what the app calls.
class ConfigurationTest < Minitest::Test
  include ResetTinyAgent

  def test_agent_before_configure_raises
    assert_raises(TinyAgent::NotConfigured) { TinyAgent.agent }
  end

  def test_provider_builds_that_adapter_with_the_other_keys
    # Builds a real SDK client with a dummy key; nothing is sent.
    TinyAgent.configure(provider: "anthropic", model: "test-model", max_tokens: 100, api_key: "test-key")

    assert_instance_of TinyAgent::Providers::Anthropic, TinyAgent.agent.setup.llm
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

  def test_llm_with_provider_settings_is_rejected
    error = assert_raises(ArgumentError) do
      TinyAgent.configure(llm: FakeLLM.new, provider: "anthropic", modle: "x")
    end

    assert_equal "llm: replaces the provider settings; remove provider, modle", error.message
  end

  def test_agent_uses_the_given_adapter_and_is_new_each_time
    TinyAgent.configure(llm: FakeLLM.new(FakeLLM.text("Hello")))

    assert_equal :ok, TinyAgent.agent.ask("Hi").status
    refute_same TinyAgent.agent, TinyAgent.agent
  end

  def test_max_calls_defaults_to_six
    endless_tool_calls = Array.new(7) { |i| FakeLLM.tool_use(FakeLLM.call("toolu_#{i}", "echo")) }
    llm = FakeLLM.new(*endless_tool_calls)
    TinyAgent.configure(llm:)

    assert_equal :turn_limit, TinyAgent.agent.ask("Hi").status
    assert_equal 6, llm.requests.size
  end

  def test_max_calls_reaches_the_agent
    llm = FakeLLM.new(FakeLLM.tool_use(FakeLLM.call("toolu_1", "echo")), FakeLLM.text("Done"))
    TinyAgent.configure(llm:, max_calls: 1)

    assert_equal :turn_limit, TinyAgent.agent.ask("Hi").status
    assert_equal 1, llm.requests.size
  end

  def test_max_result_bytes_reaches_the_agent
    TinyAgent.configure(llm: FakeLLM.new, max_result_bytes: 100)

    assert_equal 100, TinyAgent.agent.setup.limits.max_result_bytes
  end

  def test_max_result_bytes_defaults_to_12_000
    TinyAgent.configure(llm: FakeLLM.new)

    assert_equal 12_000, TinyAgent.agent.setup.limits.max_result_bytes
  end

  def test_deadline_reaches_the_agent
    llm = FakeLLM.new(FakeLLM.text("Hello"))
    TinyAgent.configure(llm:, deadline: 0)

    assert_equal :timed_out, TinyAgent.agent.ask("Hi").status
    assert_empty llm.requests
  end

  def test_every_agent_saves_its_proposals_in_the_configured_store
    store = TinyAgent::Proposals::Memory.new
    TinyAgent.configure(llm: FakeLLM.new, proposals: store)

    assert_same store, TinyAgent.agent.proposals
    assert_same TinyAgent.agent.proposals, TinyAgent.agent.proposals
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

  def test_agent_with_keep_keeps_the_history_between_questions
    llm = FakeLLM.new(FakeLLM.text("900"), FakeLLM.text("132.40"))
    TinyAgent.configure(llm:)
    agent = TinyAgent.agent(keep: true)

    agent.ask("Rent?")
    agent.ask("And groceries?")

    assert_equal ["Rent?", "900", "And groceries?"], llm.requests[1][:messages].map(&:text)
  end
end
