require_relative "anthropic/request"
require_relative "anthropic/reply"
require_relative "anthropic/failures"

module TinyAgent
  module Providers
    # The only place that knows the Messages API: Request translates what
    # goes out, Reply what comes back, Failures the SDK's errors. Inside
    # it, Anthropic is this adapter; the SDK is ::Anthropic, required only
    # when used.
    class Anthropic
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
        Reply.response(client.messages.create(**Request.build(model:, max_tokens:, messages:, tools:, timeout:)))
      rescue => e
        raise unless Failures.sdk_error?(e)
        raise Failures.from(e)
      end

      private

      attr_reader :client, :model, :max_tokens

      def build_client(api_key)
        require_sdk
        api_key ||= ENV["ANTHROPIC_API_KEY"]
        raise MissingApiKey, MISSING_KEY if api_key.to_s.strip.empty?
        ::Anthropic::Client.new(api_key:)
      end

      def require_sdk
        require "anthropic"
      rescue LoadError
        raise MissingDependency, %(add gem "anthropic" to your Gemfile to use provider "anthropic")
      end
    end
  end
end
