module TinyAgent
  class Trace
    # One tool run: what the model sent it and what it answered.
    ToolRun = Data.define(:duration, :name, :input, :content, :error)
  end
end
