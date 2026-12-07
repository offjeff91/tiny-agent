module TinyAgent
  # One response's tool calls: the calls that ran and their results, and
  # the writes among them, proposed and not run.
  ToolTurn = Data.define(:calls, :results, :proposals) do
    def initialize(calls:, results:, proposals: [])
      super
    end

    def failed = results.any?(&:error)

    # How the story tells it: :proposed when no tool ran, only writes.
    def outcome
      return :proposed if calls.empty?
      failed ? :failed : :ran
    end

    # What the model reads: one answer per call it made, in its order.
    def answers(tool_calls)
      tool_calls.map do |call|
        results.find { |result| result.tool_call_id == call.id } || proposals.find { |proposal| proposal.tool_call_id == call.id }.result
      end
    end

    def capped(max_bytes) = with(results: results.map { |result| result.capped(max_bytes) })
  end
end
