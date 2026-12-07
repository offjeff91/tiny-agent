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

    # The only way the loop reaches a tool. A write returns here as a
    # Proposal, before the line that runs a tool: the model cannot run one.
    def run(call, owner: nil)
      tool = find(call.name)
      call = call.with(input: tool.permitted(call.input))
      return propose(tool, call, owner) unless tool.read_only?
      tool.result_for(call)
    end

    def run_all(calls, owner: nil)
      done = calls.zip(calls.map { |call| run(call, owner:) })
      ran = done.reject { |_, item| item.is_a?(Proposal) }
      ToolTurn.new(calls: ran.map(&:first), results: ran.map(&:last), proposals: done.map(&:last).grep(Proposal))
    end

    private

    def propose(tool, call, owner)
      return ToolResult.new(tool_call_id: call.id, content: "Error: not found among the user's own", error: true) unless tool.owns?(call.input, owner:)
      Proposal.new(owner:, tool: tool.name, input: call.input, tool_call_id: call.id)
    rescue => e
      ToolResult.new(tool_call_id: call.id, content: "Error: #{e.message}", error: true)
    end
  end
end
