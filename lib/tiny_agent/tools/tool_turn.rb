module TinyAgent
  # The tools one response asked for, and what each answered, in order.
  ToolTurn = Data.define(:calls, :results) do
    def failed = results.any?(&:error)

    def capped(max_bytes) = with(results: results.map { |result| result.capped(max_bytes) })
  end
end
