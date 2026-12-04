# Stands in for a provider adapter. It answers chat with the Responses of a
# script, in order, and records every request it receives.
class FakeLLM
  class ScriptExhausted < StandardError; end

  attr_reader :requests

  def initialize(*responses)
    @responses = responses
    @requests = []
  end

  def chat(messages:, tools:)
    # The run keeps appending to the same array, so store a copy of it.
    @requests << {messages: messages.dup, tools:}
    @responses.shift or raise ScriptExhausted, "no scripted response for call #{@requests.size}"
  end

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
