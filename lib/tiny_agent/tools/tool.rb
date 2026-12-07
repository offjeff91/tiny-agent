module TinyAgent
  # A subclass defines name, description, input_schema and call(input).
  class Tool
    %w[name description input_schema].each do |method|
      define_method(method) do
        raise NotImplementedError, "#{self.class} must define #{method}"
      end
    end

    def call(_input)
      raise NotImplementedError, "#{self.class} must define call"
    end

    def definition
      {name: name, description: description, input_schema: input_schema}
    end

    # An error goes back to the model. NotImplementedError is not a
    # StandardError, so a missing call still fails loudly.
    def result_for(tool_call)
      ToolResult.new(tool_call_id: tool_call.id, content: call(tool_call.input).to_s)
    rescue => e
      ToolResult.new(tool_call_id: tool_call.id, content: "Error: #{e.message}", error: true)
    end
  end
end
