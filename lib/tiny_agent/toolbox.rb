module TinyAgent
  class Toolbox
    class UnknownTool < StandardError; end

    def initialize(tools)
      @tools = tools.to_h { |tool| [tool.name, tool] }
    end

    def definitions
      @tools.values.map(&:definition)
    end

    def call(name, input)
      tool = @tools[name] or raise UnknownTool, "unknown tool #{name}"
      tool.handler.call(input)
    end
  end
end
