require "anthropic"

module TinyAgent
  MODEL = "claude-opus-5-5"

  TOOLS = [{
    name: "get_balance",
    description: "Total of the user's expenses.",
    input_schema: {type: "object", properties: {}}
  }]

  class Client
    attr_reader :client, :max_tokens, :tools, :model
    attr_accessor :messages

    def initialize(client = Anthropic::Client.new, model = MODEL, tools = TOOLS)
      @client = client
      @messages = []
      @max_tokens = 16_000
      @tools = tools
      @model = model
    end

    def ask(question)
      response = send_simple_message!(question)
      if expecting_tool?(response)
        send_tool_message!(response)
      else
        response
      end
    end

    def send_message!
      client.messages.create(model:, max_tokens:, tools:, messages:)
    end

    def send_simple_message!(message)
      messages << {role: "user", content: message}
      send_message!
    end

    def send_tool_message!(response)
      call = response.content.find { |block| block.type == :tool_use }
      messages << {role: "assistant", content: response.content}
      messages << {role: "user", content: [
        {type: "tool_result", tool_use_id: call.id, content: self.class.get_balance.to_s}
      ]}
      send_message!
    end

    def expecting_tool?(response)
      response.stop_reason == :tool_use
    end

    def self.get_balance
      1032.40 # hard-coded for now
    end
  end
end
