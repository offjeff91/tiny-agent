module TinyAgent
  class Trace
    # One call to the model: its answer, why it stopped, and what it used.
    # to_h and from_h turn it into a plain hash for JSON, and back.
    # from_call builds it from a Run's send_message, as Storytelling::Narrated
    # hands it over.
    ModelCall = Data.define(:duration, :stop, :text, :tool_calls, :usage) do
      def self.from_call(args:, value:, duration:)
        new(duration:, stop: value.stop, text: value.text, tool_calls: value.tool_calls, usage: value.usage)
      end

      def self.from_h(hash)
        new(duration: hash[:duration], stop: hash[:stop].to_sym, text: hash[:text],
          tool_calls: hash[:tool_calls].map { |call| ToolCall.new(**call) }, usage: Usage.new(**hash[:usage]))
      end

      def to_h
        {type: "model_call", duration:, stop: stop.to_s, text:, tool_calls: tool_calls.map(&:to_h), usage: usage.to_h}
      end
    end
  end
end
