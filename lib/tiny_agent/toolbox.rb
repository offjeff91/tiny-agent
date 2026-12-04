module TinyAgent
  # Holds the tools the model may use and finds them by name. A tool is any
  # object that responds to name, definition (the hash sent to the API) and
  # result_for(tool_use); Tool is one.
  class Toolbox
    def initialize(tools)
      @tools = tools.to_h { |tool| [tool.name, tool] }
    end

    def definitions
      @tools.values.map(&:definition)
    end

    # Hands one tool_use block to the tool it names. A name the box does not
    # hold becomes an error result, since there is no tool to answer it.
    def result_for(tool_use)
      tool = @tools[tool_use.name]
      return unknown_tool_result(tool_use) if tool.nil?
      tool.result_for(tool_use)
    end

    private

    def unknown_tool_result(tool_use)
      {type: "tool_result", tool_use_id: tool_use.id, content: "Error: unknown tool #{tool_use.name}", is_error: true}
    end
  end
end
