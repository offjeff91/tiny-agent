module TinyAgent
  # The messages of a conversation, in order. It never changes: each method
  # returns a new History, so one can be handed out and kept safely.
  class History
    include Enumerable

    def initialize(messages = [])
      @messages = messages.dup.freeze
    end

    def each(&) = @messages.each(&)

    def to_a = @messages

    def size = @messages.size

    def ask(question) = with(Message::User.new(text: question))

    # The tools the model asked for, and what they answered: always together,
    # since an API refuses a tool call with no result after it.
    def tool_turn(response, results)
      with(Message::Assistant.new(text: response.text, tool_calls: response.tool_calls), Message::Tool.new(results:))
    end

    def answer(response) = with(Message::Assistant.new(text: response.text))

    def ==(other) = other.is_a?(History) && to_a == other.to_a

    private

    def with(*messages) = History.new(@messages + messages)
  end
end
