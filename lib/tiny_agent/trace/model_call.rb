module TinyAgent
  class Trace
    # One call to the model: its answer, why it stopped, and what it used.
    # from_call builds it from a Run's send_message, as Storytelling::Narrated
    # hands it over.
    ModelCall = Data.define(:duration, :stop, :text, :tool_calls, :usage) do
      def self.from_call(args:, value:, duration:)
        new(duration:, stop: value.stop, text: value.text, tool_calls: value.tool_calls, usage: value.usage)
      end
    end
  end
end
