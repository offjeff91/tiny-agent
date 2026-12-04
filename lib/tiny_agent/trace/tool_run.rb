module TinyAgent
  class Trace
    # One tool run: what the model sent it and what it answered.
    # from_call builds it from a Run's run_tool(call), as
    # Storytelling::Narrated hands it over.
    ToolRun = Data.define(:duration, :name, :input, :content, :error) do
      def self.from_call(args:, value:, duration:)
        call = args.first
        new(duration:, name: call.name, input: call.input, content: value.content, error: value.error)
      end
    end
  end
end
