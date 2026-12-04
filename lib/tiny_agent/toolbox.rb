module TinyAgent
  # Holds the tools the model may use and finds them by name.
  class Toolbox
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
