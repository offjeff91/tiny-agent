module TinyAgent
  class Trace
    # One call to the model: its answer, why it stopped, and what it used.
    ModelCall = Data.define(:duration, :stop, :text, :tool_calls, :usage)
  end
end
