module TinyAgent
  # Runs the loop: ask the model, run the tools it asks for, repeat until it stops.
  class Agent
    # Call count of the last ask, for inspection in the console.
    attr_reader :turns

    def initialize(client: Anthropic::Client.new, model: MODEL, toolbox: Toolbox.default)
      @client = client
      @max_tokens = 16_000
      @max_turns = 6 # safety net only: a normal question ends on :end_turn
      @toolbox = toolbox
      @model = model
    end

    def ask(question)
      @conversation = Conversation.new(question)
      @turns = 0
      response = send_message
      while expecting_tool?(response)
        return Result.new(status: :turn_limit, text: "") if turns >= max_turns
        conversation.add_tool_turn(response, run_tools(response))
        response = send_message
      end
      Result.from(response)
    end

    # Messages of the last ask, for inspection in the console; nil before the first ask.
    def messages
      conversation&.messages
    end

    private

    attr_reader :client, :max_tokens, :max_turns, :toolbox, :model, :conversation

    def send_message
      @turns += 1
      client.messages.create(model:, max_tokens:, tools: toolbox.definitions, messages: conversation.messages)
    end

    def run_tools(response)
      calls = response.content.select { |block| block.type == :tool_use }
      calls.map { |call| toolbox.find(call.name).result_for(call) }
    end

    def expecting_tool?(response)
      response.stop_reason == :tool_use
    end
  end
end
