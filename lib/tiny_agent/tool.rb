module TinyAgent
  Tool = Struct.new(:name, :description, :input_schema, :handler) do
    def definition
      {name: name, description: description, input_schema: input_schema}
    end

    def call(input)
      handler.call(input)
    end

    # Runs the tool for one tool_use block and answers with a tool_result block.
    # If the handler raises, the error goes back to the model as an error result.
    def result_for(tool_use)
      {type: "tool_result", tool_use_id: tool_use.id, content: call(tool_use.input).to_s}
    rescue => e
      {type: "tool_result", tool_use_id: tool_use.id, content: "Error: #{e.message}", is_error: true}
    end
  end
end
