module TinyAgent
  # Holds the tools the model may use. A tool is any object that responds to
  # name, definition (the hash sent to the API) and call(input); Tool is one.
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
      tool.call(input)
    end

    # Answers one tool_use block from the model with a tool_result block.
    # A tool that fails, or does not exist, becomes an error result the model can read.
    def result_for(tool_use)
      {type: "tool_result", tool_use_id: tool_use.id, content: call(tool_use.name, tool_use.input).to_s}
    rescue => e
      {type: "tool_result", tool_use_id: tool_use.id, content: "Error: #{e.message}", is_error: true}
    end
  end
end
