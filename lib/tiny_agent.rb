require "anthropic"
require_relative "tiny_agent/version"

module TinyAgent
  MODEL = "claude-opus-5-5"

  # Home of the tools Toolbox.default offers to the model.
  module Tools; end
end

require_relative "tiny_agent/response"
require_relative "tiny_agent/tool"
require_relative "tiny_agent/missing_tool"
# Each file in tools/ defines one Tool subclass; they need Tool loaded first.
Dir[File.join(__dir__, "tiny_agent", "tools", "*.rb")].sort.each { |file| require file }
require_relative "tiny_agent/toolbox"
require_relative "tiny_agent/result"
require_relative "tiny_agent/providers/anthropic"
require_relative "tiny_agent/agent"
require_relative "tiny_agent/agent/run"
