module TinyAgent
  # Null Object: a tool name the model made up gets an error result.
  class MissingTool < Tool
    attr_reader :name

    def initialize(name)
      @name = name
    end

    def read_only? = true

    def input_schema = {}

    def call(_input)
      raise "unknown tool #{name}"
    end
  end
end
