module TinyAgent
  # The tools one response asked for, and what each answered, in order.
  # proposals are the writes among them, which did not run.
  ToolTurn = Data.define(:calls, :results, :proposals) do
    def initialize(calls:, results:, proposals: [])
      super
    end

    def failed = results.any?(&:error)

    def capped(max_bytes) = with(results: results.map { |result| result.capped(max_bytes) })
  end
end
