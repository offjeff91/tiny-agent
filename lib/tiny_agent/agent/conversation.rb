module TinyAgent
  class Agent
    # A chat session: several questions that share one history, so the model
    # sees the earlier questions and answers. "And on groceries?" only makes
    # sense after "How much did I spend on rent?".
    #
    # Each question is still one Run; the conversation only hands it the
    # history and keeps what it returns. Only questions that end :ok enter
    # the history: a truncated, refused or cut-off question is dropped, so
    # the history never ends with tool calls that have no results.
    class Conversation
      attr_reader :messages

      def initialize(agent)
        @agent = agent
        @messages = []
      end

      def ask(question)
        result = agent.ask(question, history: messages)
        @messages = agent.messages if result.status == :ok
        result
      end

      private

      attr_reader :agent
    end
  end
end
