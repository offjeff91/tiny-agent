module TinyAgent
  # What Toolbox#find returns for a name it does not hold, so the caller
  # always gets a tool. Calling it fails, and result_for turns that failure
  # into an error result for the model.
  class MissingTool < Tool
    attr_reader :name

    def initialize(name)
      @name = name
    end

    def call(_input)
      raise "unknown tool #{name}"
    end
  end
end
