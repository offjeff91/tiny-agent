# Stands in for ::Anthropic::Client in the Anthropic adapter tests. It answers
# messages.create with the replies of a script, in order, and records every
# request it receives. An exception in the script is raised instead of
# answered, like the SDK raises an error for a failed request.
class FakeClient
  Response = Struct.new(:stop_reason, :content, :usage)
  Usage = Struct.new(:input_tokens, :output_tokens)
  TextBlock = Struct.new(:type, :text)
  ToolUseBlock = Struct.new(:type, :id, :name, :input)

  class ScriptExhausted < StandardError; end

  attr_reader :requests

  def initialize(*responses)
    @responses = responses
    @requests = []
  end

  # The agent calls client.messages.create, so messages returns the fake itself.
  def messages
    self
  end

  def create(**request)
    # The agent keeps appending to the same array, so store a copy of it.
    @requests << request.merge(messages: request[:messages].dup)
    response = @responses.shift or raise ScriptExhausted, "no scripted response for call #{@requests.size}"
    response.is_a?(Exception) ? raise(response) : response
  end

  # Like ::Anthropic::Errors::APIStatusError: a status and the response headers.
  class StatusError < StandardError
    attr_reader :status, :headers

    def initialize(status, headers = {})
      super("status #{status}")
      @status = status
      @headers = headers
    end
  end

  def self.text(text, stop_reason: :end_turn)
    Response.new(stop_reason, [TextBlock.new(:text, text)])
  end

  def self.tool_use(*calls)
    Response.new(:tool_use, calls)
  end

  def self.call(id, name, input = {})
    ToolUseBlock.new(:tool_use, id, name, input)
  end
end
