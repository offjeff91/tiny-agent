module TinyAgent
  class Toolbox
    # Every Tool subclass already loaded in namespace, sorted by name.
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

    def find(name)
      @tools.fetch(name) { MissingTool.new(name) }
    end

    def run(call) = find(call.name).result_for(call)

    # One ToolResult per ToolCall, in the same order.
    def run_all(calls) = calls.map { |call| run(call) }
  end
end
