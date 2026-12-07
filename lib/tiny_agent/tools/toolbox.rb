module TinyAgent
  # Holds the tools the model may use and finds them by name.
  class Toolbox
    # A toolbox with every Tool subclass defined directly in namespace, sorted
    # by tool name, so an app adds a tool by defining a class there and nothing
    # else. Each one is built with new and no arguments. The classes must
    # already be loaded: with Zeitwerk, eager load the namespace first.
    def self.from_namespace(namespace)
      classes = namespace.constants.map { |constant| namespace.const_get(constant) }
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
