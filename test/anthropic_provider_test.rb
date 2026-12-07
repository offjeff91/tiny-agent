require "test_helper"
require_relative "fake_client"

class AnthropicProviderTest < Minitest::Test
  def provider_with(*replies)
    @sdk = FakeClient.new(*replies)
    TinyAgent::Providers::Anthropic.new(model: "test-model", max_tokens: 100, client: @sdk)
  end

  def test_sends_model_max_tokens_and_tools
    tools = [{name: "echo", description: "", input_schema: {}}]
    provider_with(FakeClient.text("Hi")).chat(messages: [TinyAgent::Message::User.new(text: "Hi")], tools:)

    request = @sdk.requests.first
    assert_equal "test-model", request[:model]
    assert_equal 100, request[:max_tokens]
    assert_equal tools, request[:tools]
  end

  def test_translates_each_tool_definition_to_the_api_shape
    schema = {type: "object", properties: {word: {type: "string"}}}
    definition = {name: "echo", description: "Returns its input.", input_schema: schema, strict: true}
    provider_with(FakeClient.text("Hi")).chat(messages: [], tools: [definition])

    assert_equal [{name: "echo", description: "Returns its input.", input_schema: schema}], @sdk.requests.first[:tools]
  end

  def test_the_time_left_is_the_request_timeout_with_no_retries
    provider_with(FakeClient.text("Hi")).chat(messages: [], tools: [], timeout: 42.5)

    assert_equal({timeout: 42.5, max_retries: 0}, @sdk.requests.first[:request_options])
  end

  def test_without_a_timeout_the_sdk_keeps_its_own_settings
    provider_with(FakeClient.text("Hi")).chat(messages: [], tools: [])

    refute @sdk.requests.first.key?(:request_options)
  end

  def test_a_429_is_busy_with_the_wait_the_server_asked_for
    error = assert_raises(TinyAgent::Providers::Busy) do
      provider_with(FakeClient::StatusError.new(429, {"retry-after" => "2"})).chat(messages: [], tools: [])
    end
    assert_equal 2.0, error.retry_after
  end

  def test_a_529_is_busy_with_no_wait_asked_for
    error = assert_raises(TinyAgent::Providers::Busy) do
      provider_with(FakeClient::StatusError.new(529)).chat(messages: [], tools: [])
    end
    assert_nil error.retry_after
  end

  def test_other_errors_are_raised_as_they_are
    assert_raises(FakeClient::StatusError) do
      provider_with(FakeClient::StatusError.new(500)).chat(messages: [], tools: [])
    end
  end

  def test_max_tokens_defaults_to_16_000
    @sdk = FakeClient.new(FakeClient.text("Hi"))
    TinyAgent::Providers::Anthropic.new(model: "test-model", client: @sdk).chat(messages: [], tools: [])

    assert_equal 16_000, @sdk.requests.first[:max_tokens]
  end

  def test_a_message_that_is_not_one_of_the_gems_types_is_refused
    assert_raises(NoMatchingPatternError) do
      provider_with(FakeClient.text("Hi")).chat(messages: [{role: :user, text: "Hi"}], tools: [])
    end
  end

  def test_translates_each_kind_of_message_to_the_messages_api
    call = FakeLLM.call("toolu_1", "echo", {word: "a"})
    messages = [
      TinyAgent::Message::User.new(text: "Hi"),
      TinyAgent::Message::Assistant.new(text: "Let me check.", tool_calls: [call]),
      TinyAgent::Message::Tool.new(results: [
        TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: "echo a"),
        TinyAgent::ToolResult.new(tool_call_id: "toolu_2", content: "Error: kaboom", error: true)
      ])
    ]
    provider_with(FakeClient.text("Done")).chat(messages:, tools: [])

    assert_equal [
      {role: "user", content: "Hi"},
      {role: "assistant", content: [
        {type: "text", text: "Let me check."},
        {type: "tool_use", id: "toolu_1", name: "echo", input: {word: "a"}}
      ]},
      {role: "user", content: [
        {type: "tool_result", tool_use_id: "toolu_1", content: "echo a"},
        {type: "tool_result", tool_use_id: "toolu_2", content: "Error: kaboom", is_error: true}
      ]}
    ], @sdk.requests.first[:messages]
  end

  def test_an_assistant_message_without_text_sends_only_tool_use_blocks
    call = FakeLLM.call("toolu_1", "echo")
    provider_with(FakeClient.text("Done")).chat(messages: [TinyAgent::Message::Assistant.new(tool_calls: [call])], tools: [])

    assert_equal [{type: "tool_use", id: "toolu_1", name: "echo", input: {}}], @sdk.requests.first[:messages].first[:content]
  end

  def test_turns_a_reply_into_a_response
    reply = FakeClient::Response.new(:tool_use, [
      FakeClient::TextBlock.new(:text, "Let me "),
      FakeClient.call("toolu_1", "echo", {word: "a"}),
      FakeClient::TextBlock.new(:text, "check.")
    ])
    response = provider_with(reply).chat(messages: [TinyAgent::Message::User.new(text: "Hi")], tools: [])

    assert_equal TinyAgent::Response.new(stop: :tool_use, text: "Let me check.", tool_calls: [FakeLLM.call("toolu_1", "echo", {word: "a"})]), response
  end

  def test_reads_the_tokens_the_reply_used
    reply = FakeClient::Response.new(:end_turn, [FakeClient::TextBlock.new(:text, "Hi")], FakeClient::Usage.new(120, 30))
    response = provider_with(reply).chat(messages: [], tools: [])

    assert_equal TinyAgent::Usage.new(input_tokens: 120, output_tokens: 30), response.usage
  end

  def test_a_reply_without_usage_reports_none
    assert_equal TinyAgent::Usage.none, provider_with(FakeClient.text("Hi")).chat(messages: [], tools: []).usage
  end

  def test_maps_each_stop_reason
    {end_turn: :done, tool_use: :tool_use, max_tokens: :truncated, refusal: :refused, pause_turn: :other}.each do |stop_reason, stop|
      response = provider_with(FakeClient.text("x", stop_reason:)).chat(messages: [], tools: [])

      assert_equal stop, response.stop, "stop_reason #{stop_reason}"
    end
  end
end
