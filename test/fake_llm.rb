# Stands in for a provider adapter. It answers chat with the Responses of a
# script, in order, and records every request it receives. A block, when
# given, runs on each call: a test uses it to move a FakeClock, as if the
# call took that long. An exception in the script is raised instead of
# answered.
class FakeLLM
  class ScriptExhausted < StandardError; end

  attr_reader :requests

  def initialize(*responses, &on_call)
    @responses = responses
    @requests = []
    @on_call = on_call
  end

  def chat(messages:, tools:, timeout: nil)
    # The run keeps appending to the same array, so store a copy of it.
    @requests << {messages: messages.dup, tools:, timeout:}
    @on_call&.call
    response = @responses.shift or raise ScriptExhausted, "no scripted response for call #{@requests.size}"
    response.is_a?(Exception) ? raise(response) : response
  end

  def self.busy(retry_after: nil) = TinyAgent::Providers::Busy.new("overloaded", retry_after:)

  def self.text(text, stop: :done)
    TinyAgent::Response.new(stop:, text:)
  end

  def self.tool_use(*calls)
    TinyAgent::Response.new(stop: :tool_use, tool_calls: calls)
  end

  def self.call(id, name, input = {})
    TinyAgent::ToolCall.new(id:, name:, input:)
  end
end
