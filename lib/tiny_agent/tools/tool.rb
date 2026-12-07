module TinyAgent
  # Abstract base class for the tools the model may use. A subclass defines
  # name, description, input_schema and call(input); Tool turns them into the
  # definition handed to the provider and into the ToolResult sent back.
  class Tool
    def name
      raise NotImplementedError, "#{self.class} must define name"
    end

    def description
      raise NotImplementedError, "#{self.class} must define description"
    end

    def input_schema
      raise NotImplementedError, "#{self.class} must define input_schema"
    end

    def call(_input)
      raise NotImplementedError, "#{self.class} must define call"
    end

    # Most characters of a result sent back to the model: a tool that
    # returns a whole file or table would fill the context window, and every
    # later call pays for it again. A subclass can return another number.
    def max_content = 20_000

    def definition
      {name: name, description: description, input_schema: input_schema}
    end

    # Runs the tool for one ToolCall and answers with a ToolResult.
    # If call raises, the error goes back to the model as an error result.
    # NotImplementedError is not a StandardError, so a subclass that forgot
    # to define call still fails loudly instead of reaching the model.
    def result_for(tool_call)
      ToolResult.new(tool_call_id: tool_call.id, content: capped(call(tool_call.input).to_s))
    rescue => e
      ToolResult.new(tool_call_id: tool_call.id, content: capped("Error: #{e.message}"), error: true)
    end

    private

    # The text cut to max_content, with a note so the model knows it saw
    # only the start.
    def capped(text)
      return text if text.length <= max_content
      "#{text[0, max_content]}\n[cut: #{text.length - max_content} more characters]"
    end
  end
end
