# Stands in for -> { Time.now }: each call returns a time step seconds
# after the one before, so the durations in a trace are known in advance.
# With step: 0 the time stands still until advance moves it, so a test
# decides how long each model call takes.
class FakeClock
  def initialize(start = Time.utc(2026, 12, 4, 10, 0, 0), step: 0.5)
    @now = start
    @step = step
  end

  def call
    now = @now
    @now += @step
    now
  end

  def advance(seconds)
    @now += seconds
  end
end
