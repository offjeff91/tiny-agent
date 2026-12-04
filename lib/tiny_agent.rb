require "anthropic"

module TinyAgent
  MODEL = "claude-opus-5-5"
end

# Order matters: default_toolbox.rb builds DEFAULT_TOOLBOX while it loads,
# so Tool and Toolbox must already be defined.
require_relative "tiny_agent/tool"
require_relative "tiny_agent/toolbox"
require_relative "tiny_agent/result"
require_relative "tiny_agent/conversation"
require_relative "tiny_agent/default_toolbox"
require_relative "tiny_agent/agent"
