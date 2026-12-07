module TinyAgent
  # Null Object: a tool name the model made up gets an error result.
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
