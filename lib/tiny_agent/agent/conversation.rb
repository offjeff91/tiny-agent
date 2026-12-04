module TinyAgent
  class Agent
    # A chat session: several questions that share one history, so the model
    # sees the earlier questions and answers. "And on groceries?" only makes
    # sense after "How much did I spend on rent?".
    #
    # Each question is still one Run: the conversation builds it with the
    # history so far and keeps the run's messages afterwards. Only questions
    # that end :ok enter the history: a truncated, refused or cut-off
    # question is dropped, so the history never ends with tool calls that
    # have no results.
    class Conversation
      attr_reader :messages

      def initialize(agent)
        @agent = agent
        @messages = []
      end

      def ask(question)
        run = agent.run(question, history: messages)
        result = run.call
        @messages = run.messages if result.status == :ok
        result
      end

      private

      attr_reader :agent
    end
  end
end
