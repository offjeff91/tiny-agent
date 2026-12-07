module TinyAgent
  module Providers
    # The only place that knows the Messages API. Inside it, Anthropic is
    # this adapter; the SDK is ::Anthropic, required only when used.
    class Anthropic
      STOPS = {end_turn: :done, tool_use: :tool_use, max_tokens: :truncated, refusal: :refused}
      # Too many requests, overloaded: worth asking again.
      BUSY = [429, 529]
      # Request timeout, conflict: the SDK itself asks again on these.
      UNAVAILABLE = [408, 409]
      MISSING_KEY = "ANTHROPIC_API_KEY is not set: export it or pass api_key: to the anthropic provider"

      # A missing key raises here, at boot. client is for tests.
      def initialize(model:, max_tokens: 16_000, api_key: nil, client: nil)
        @model = model
        @max_tokens = max_tokens
        @client = client || build_client(api_key)
      end

      # The SDK's timeout is per attempt and it retries twice, so with a
      # timeout its retries are off: the call cannot outlast the time left.
      def chat(messages:, tools:, timeout: nil)
        request = {model:, max_tokens:, tools: tools.map { |tool| to_api_tool(tool) }, messages: messages.map { |message| to_api(message) }}
        request[:request_options] = {timeout:, max_retries: 0} if timeout
        from_api(client.messages.create(**request))
      rescue => e
        raise unless defined?(::Anthropic::Errors::Error) && e.is_a?(::Anthropic::Errors::Error)
        raise from_sdk_error(e)
      end

      private

      attr_reader :client, :model, :max_tokens

      def build_client(api_key)
        require_sdk
        api_key ||= ENV["ANTHROPIC_API_KEY"]
        raise MissingApiKey, MISSING_KEY if api_key.to_s.strip.empty?
        ::Anthropic::Client.new(api_key:)
      end

      # Only the SDK's API and conversion errors; its configuration errors
      # are bugs and go on raising.
      def from_sdk_error(error)
        case error
        when ::Anthropic::Errors::APITimeoutError then Timeout.new(error.message)
        when ::Anthropic::Errors::APIConnectionError then Unavailable.new(error.message)
        when ::Anthropic::Errors::APIStatusError then from_status(error)
        when ::Anthropic::Errors::ConversionError then Error.new(error.message)
        else error
        end
      end

      def from_status(error)
        if BUSY.include?(error.status) then Busy.new(error.message, retry_after: retry_after(error))
        elsif UNAVAILABLE.include?(error.status) || error.status >= 500 then Unavailable.new(error.message)
        else Rejected.new(error.message)
        end
      end

      def retry_after(error)
        headers = error.respond_to?(:headers) ? error.headers : nil
        Float(headers["retry-after"], exception: false) if headers
      end

      def require_sdk
        require "anthropic"
      rescue LoadError
        raise MissingDependency, %(add gem "anthropic" to your Gemfile to use provider "anthropic")
      end

      # The gem's tool definition happens to match the API's; say so here,
      # where a different provider would translate it.
      def to_api_tool(tool) = {name: tool[:name], description: tool[:description], input_schema: tool[:input_schema]}

      def to_api(message)
        case message
        in Message::User(text:)
          {role: "user", content: text}
        in Message::Assistant(text:, tool_calls:)
          {role: "assistant", content: text_blocks(text) + tool_calls.map { |call| tool_use_block(call) }}
        in Message::Tool(results:)
          {role: "user", content: results.map { |result| tool_result_block(result) }}
        end
      end

      def text_blocks(text)
        text.empty? ? [] : [{type: "text", text:}]
      end

      def tool_use_block(call)
        {type: "tool_use", id: call.id, name: call.name, input: call.input}
      end

      def tool_result_block(result)
        block = {type: "tool_result", tool_use_id: result.tool_call_id, content: result.content}
        result.error ? block.merge(is_error: true) : block
      end

      def from_api(reply)
        Response.new(
          stop: STOPS.fetch(reply.stop_reason, :other),
          text: reply.content.select { |block| block.type == :text }.map(&:text).join,
          tool_calls: reply.content.select { |block| block.type == :tool_use }.map { |block| to_tool_call(block) },
          usage: to_usage(reply.usage)
        )
      end

      def to_usage(usage)
        return Usage.none if usage.nil?
        Usage.new(input_tokens: usage.input_tokens, output_tokens: usage.output_tokens)
      end

      def to_tool_call(block)
        ToolCall.new(id: block.id, name: block.name, input: block.input)
      end
    end
  end
end
