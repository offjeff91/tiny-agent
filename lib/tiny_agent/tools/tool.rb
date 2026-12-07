module TinyAgent
  # A subclass defines name, description, input_schema and call. A tool
  # that only reads says read_only? true and defines call(input). Any other
  # writes: the model can only propose it, and the app runs
  # call(input, owner:) once the user confirms (see Confirmation).
  class Tool
    %w[name description input_schema].each do |method|
      define_method(method) do
        raise NotImplementedError, "#{self.class} must define #{method}"
      end
    end

    def call(_input)
      raise NotImplementedError, "#{self.class} must define call"
    end

    # Writes unless it says otherwise: a tool that forgot to say is only
    # proposed, never run by the loop.
    def read_only? = false

    # Whether what input points at belongs to owner. Asked when the write is
    # proposed and again just before it runs. A tool whose input points at
    # something owned must define it.
    def owns?(_input, owner:) = true

    # Only the names the schema declares; any other key the model sent is dropped.
    def permitted(input)
      names = input_schema.fetch(:properties, {}).keys.map(&:to_sym)
      input.select { |key, _| names.include?(key.to_sym) }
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
