module TinyAgent
  class Agent
    # One question. messages: {role: :user, text:},
    # {role: :assistant, text:, tool_calls:}, {role: :tool, results:}.
    class Run
      include Loop
      # Each limit wraps the one above it; the last included runs first.
      include Deadline
      include BusyRetry
      include TurnLimit
      include ResultCap

      attr_reader :messages, :turns

      def initialize(question, llm:, toolbox:, limits: Limits.new, history: [], clock: Clock)
        @llm = llm
        @toolbox = toolbox
        @limits = limits
        @clock = clock
        @question = question
        @history_size = history.size
        @messages = history + [{role: :user, text: question}]
        @turns = 0
      end

      private

      attr_reader :llm, :toolbox, :limits, :clock
    end
  end
end
