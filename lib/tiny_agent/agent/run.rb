module TinyAgent
  class Agent
    # One question: ask the model, run the tools it asks for, repeat until it
    # answers. Each limit, in run/, wraps one of the hooks below: ask_model,
    # chat, run_tools.
    class Run
      extend Forwardable

      # The last one prepended runs first.
      prepend ProviderFailure
      prepend Deadline
      prepend BusyRetry
      prepend TurnLimit
      prepend ResultCap

      attr_reader :history, :turns

      # owner is who the question is asked for, given by the app, never by the model.
      def initialize(question, setup:, history: History.new, owner: nil)
        @setup = setup
        @question = question
        @owner = owner
        @proposals = []
        @history_size = history.size
        @history = history.ask(question)
        @turns = 0
      end

      def messages = history.to_a

      def call
        catch(:stop) do
          response = ask_model
          while response.tool_use?
            turn = run_tools(response)
            turn.proposals.each { |proposal| proposed(proposal) }
            @history = history.tool_turn(response, turn.answers(response.tool_calls))
            response = ask_model
          end
          conclude(response)
        end
      end

      private

      def_delegators :@setup, :llm, :toolbox, :limits, :clock

      def ask_model
        @turns += 1
        chat
      end

      def chat(**options) = llm.chat(messages:, tools: toolbox.definitions, **options)

      def run_tools(response) = toolbox.run_all(response.tool_calls, owner: @owner)

      def proposed(proposal)
        @proposals << proposal
        proposal
      end

      def stop(status, **fields) = throw(:stop, Result.new(status:, text: "", **fields))

      def conclude(response)
        return Result.from(response) unless response.stop == :done
        @history = history.answer(response)
        Result.from(response).tap { |result| result.proposals = @proposals }
      end
    end
  end
end
