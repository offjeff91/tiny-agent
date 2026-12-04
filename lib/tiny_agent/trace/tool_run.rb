module TinyAgent
  class Trace
    # One tool run: what the model sent it and what it answered.
    # to_h and from_h turn it into a plain hash for JSON, and back.
    # from_call builds it from a Run's run_tool(call), as
    # Storytelling::Narrated hands it over.
    ToolRun = Data.define(:duration, :name, :input, :content, :error) do
      def self.from_call(args:, value:, duration:)
        call = args.first
        new(duration:, name: call.name, input: call.input, content: value.content, error: value.error)
      end

      def self.from_h(hash)
        new(**hash.except(:type))
      end

      def to_h
        {type: "tool_run", **super}
      end
    end
  end
end
