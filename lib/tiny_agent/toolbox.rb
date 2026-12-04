module TinyAgent
  # Holds the tools the model may use and finds them by name.
  class Toolbox
    # The example tools with fixed values, used when Agent.new gets no toolbox.
    def self.default
      new([
        Tools::GetBalance.new,
        Tools::FindCategory.new,
        Tools::GetCategoryTotal.new
      ])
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
