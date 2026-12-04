require "anthropic"

module TinyAgent
  MODEL = "claude-opus-5-5"

  Tool = Struct.new(:name, :description, :input_schema, :handler) do
    def definition
      {name: name, description: description, input_schema: input_schema}
    end
  end

  class Toolbox
    class UnknownTool < StandardError; end

    def initialize(tools)
      @tools = tools.to_h { |tool| [tool.name, tool] }
    end

    def definitions
      @tools.values.map(&:definition)
    end

    def call(name, input)
      tool = @tools[name] or raise UnknownTool, "unknown tool #{name}"
      tool.handler.call(input)
    end
  end

  CATEGORY_IDS = {"groceries" => 7, "rent" => 3}
  CATEGORY_TOTALS = {7 => 132.40, 3 => 900.00}

  DEFAULT_TOOLBOX = Toolbox.new([
    Tool.new(
      name: "get_balance",
      description: "Total of the user's expenses.",
      input_schema: {type: "object", properties: {}},
      handler: ->(_input) { 1032.40 } # hard-coded for now
    ),
    Tool.new(
      name: "find_category",
      description: "Find the id of an expense category by its name.",
      input_schema: {type: "object", properties: {name: {type: "string"}}, required: ["name"]},
      handler: ->(input) { CATEGORY_IDS.fetch(input[:name].downcase, "not found") }
    ),
    Tool.new(
      name: "get_category_total",
      description: "Total spent in one category, given the category id.",
      input_schema: {type: "object", properties: {category_id: {type: "integer"}}, required: ["category_id"]},
      handler: ->(input) { CATEGORY_TOTALS.fetch(input[:category_id], "not found") }
    )
  ])

  # What ask returns. status is :ok, or the reason there is no complete answer.
  Result = Struct.new(:status, :text)

  class Agent
    attr_reader :client, :max_tokens, :max_turns, :turns, :toolbox, :model
    attr_accessor :messages

    def initialize(client = Anthropic::Client.new, model = MODEL, toolbox = DEFAULT_TOOLBOX)
      @client = client
      @max_tokens = 16_000
      @max_turns = 6 # safety net only: a normal question ends on :end_turn
      @toolbox = toolbox
      @model = model
    end

    def ask(question)
      @messages = []
      @turns = 0
      response = send_simple_message!(question)
      while expecting_tool?(response)
        return Result.new(status: :turn_limit, text: "") if turns >= max_turns
        response = send_tool_message!(response)
      end
      finish(response)
    end

    def finish(response)
      case response.stop_reason
      when :end_turn then Result.new(status: :ok, text: text_of(response))
      when :max_tokens then Result.new(status: :truncated, text: text_of(response))
      when :refusal then Result.new(status: :refused, text: "")
      else Result.new(status: :unexpected_stop, text: "")
      end
    end

    def text_of(response)
      response.content.select { |block| block.type == :text }.map(&:text).join
    end

    def send_message!
      @turns += 1
      client.messages.create(model:, max_tokens:, tools: toolbox.definitions, messages:)
    end

    def send_simple_message!(message)
      messages << {role: "user", content: message}
      send_message!
    end

    def send_tool_message!(response)
      calls = response.content.select { |block| block.type == :tool_use }
      messages << {role: "assistant", content: response.content}
      messages << {role: "user", content: calls.map { |call| tool_result(call) }}
      send_message!
    end

    def tool_result(call)
      {type: "tool_result", tool_use_id: call.id, content: toolbox.call(call.name, call.input).to_s}
    rescue => e
      {type: "tool_result", tool_use_id: call.id, content: "Error: #{e.message}", is_error: true}
    end

    def expecting_tool?(response)
      response.stop_reason == :tool_use
    end
  end
end
