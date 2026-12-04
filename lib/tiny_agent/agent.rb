module TinyAgent
  class Agent
    # Conversation and call count of the last ask, for inspection in the console.
    attr_reader :messages, :turns

    def initialize(client: Anthropic::Client.new, model: MODEL, toolbox: DEFAULT_TOOLBOX)
      @client = client
      @max_tokens = 16_000
      @max_turns = 6 # safety net only: a normal question ends on :end_turn
      @toolbox = toolbox
      @model = model
    end

    def ask(question)
      @messages = []
      @turns = 0
      response = send_simple_message(question)
      while expecting_tool?(response)
        return Result.new(status: :turn_limit, text: "") if turns >= max_turns
        response = send_tool_message(response)
      end
      Result.from(response)
    end

    private

    attr_reader :client, :max_tokens, :max_turns, :toolbox, :model

    def send_message
      @turns += 1
      client.messages.create(model:, max_tokens:, tools: toolbox.definitions, messages:)
    end

    def send_simple_message(message)
      messages << {role: "user", content: message}
      send_message
    end

    def send_tool_message(response)
      calls = response.content.select { |block| block.type == :tool_use }
      messages << {role: "assistant", content: response.content}
      messages << {role: "user", content: calls.map { |call| toolbox.result_for(call) }}
      send_message
    end

    def expecting_tool?(response)
      response.stop_reason == :tool_use
    end
  end
end
