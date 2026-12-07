module TinyAgent
  class Agent
    # One question. messages: {role: :user, text:},
    # {role: :assistant, text:, tool_calls:}, {role: :tool, results:}.
    class Run
      extend Forwardable

      include Loop
      # Each limit wraps the one above it; the last included runs first.
      include Deadline
      include BusyRetry
      include TurnLimit
      include ResultCap

      attr_reader :messages, :turns

      def initialize(question, setup:, history: [])
        @setup = setup
        @question = question
        @history_size = history.size
        @messages = history + [{role: :user, text: question}]
        @turns = 0
      end

      private

      def_delegators :@setup, :llm, :toolbox, :limits, :clock
    end
  end
end
