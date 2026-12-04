module TinyAgent
  # Holds the tools the model may use and finds them by name.
  class Toolbox
    # Every Tool subclass defined in TinyAgent::Tools, sorted by tool name.
    # To add a tool, create its file in lib/tiny_agent/tools/; nothing else.
    # Each one is built with new and no arguments.
    def self.default
      classes = Tools.constants.map { |constant| Tools.const_get(constant) }
      tools = classes.select { |klass| klass.is_a?(Class) && klass < Tool }.map(&:new)
      new(tools.sort_by(&:name))
    end

    def initialize(tools)
      @tools = tools.to_h { |tool| [tool.name, tool] }
    end

    def definitions
      @tools.values.map(&:definition)
    end

    # Never returns nil: an unknown name gives a MissingTool.
    def find(name)
      @tools.fetch(name) { MissingTool.new(name) }
    end
  end
end
