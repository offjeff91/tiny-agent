module TinyAgent
  module Providers
    # Talks to Claude through the anthropic gem. It is the only place that
    # knows the Messages API: it turns the gem's messages into API messages
    # and the API reply into a Response.
    #
    # The anthropic gem is required only when the adapter builds its own
    # client, so the app must have it in its Gemfile to use this provider.
    # Inside this class, Anthropic means this adapter; the SDK is ::Anthropic.
    class Anthropic
      STOPS = {end_turn: :done, tool_use: :tool_use, max_tokens: :truncated, refusal: :refused}
      # 429, too many requests, and 529, overloaded: worth asking again.
      BUSY = [429, 529]
      MISSING_KEY = "ANTHROPIC_API_KEY is not set: export it or pass api_key: to the anthropic provider"

      # api_key defaults to ENV["ANTHROPIC_API_KEY"]; without either, building
      # the adapter raises MissingApiKey, so a missing key stops the app at
      # boot instead of failing on the first question.
      # client is for tests: anything that responds to messages.create like ::Anthropic::Client.
      def initialize(model:, max_tokens: 16_000, api_key: nil, client: nil)
        @model = model
        @max_tokens = max_tokens
        @client = client || build_client(api_key)
      end

      # Tool definitions already use the API's shape: name, description, input_schema.
      # timeout is the seconds left for this call. The SDK's own limit is per
      # attempt, and it retries twice by default, each attempt with the whole
      # timeout again; so with a timeout the retries are turned off, and the
      # call cannot outlast the time left. Without one, the SDK keeps its own
      # settings. A 429 or 529 is raised as Busy, for the run to ask again.
      def chat(messages:, tools:, timeout: nil)
        request = {model:, max_tokens:, tools:, messages: messages.map { |message| to_api(message) }}
        request[:request_options] = {timeout:, max_retries: 0} if timeout
        from_api(client.messages.create(**request))
      rescue => e
        raise unless e.respond_to?(:status) && BUSY.include?(e.status)
        raise Busy.new(e.message, retry_after: retry_after(e))
      end

      private

      attr_reader :client, :model, :max_tokens

      def build_client(api_key)
        require_sdk
        api_key ||= ENV["ANTHROPIC_API_KEY"]
        raise MissingApiKey, MISSING_KEY if api_key.to_s.strip.empty?
        ::Anthropic::Client.new(api_key:)
      end

      # The retry-after header, in seconds, when the server sent one.
      def retry_after(error)
        headers = error.respond_to?(:headers) ? error.headers : nil
        Float(headers["retry-after"], exception: false) if headers
      end

      def require_sdk
        require "anthropic"
      rescue LoadError
        raise MissingDependency, %(add gem "anthropic" to your Gemfile to use provider "anthropic")
      end

      def to_api(message)
        case message
        in {role: :user, text:}
          {role: "user", content: text}
        in {role: :assistant, text:, tool_calls:}
          {role: "assistant", content: text_blocks(text) + tool_calls.map { |call| tool_use_block(call) }}
        in {role: :tool, results:}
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
