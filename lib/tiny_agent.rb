require "anthropic"

module TinyAgent
  MODEL = "claude-opus-5-5"
end

# Order matters: each tool subclass needs Tool loaded first.
require_relative "tiny_agent/tool"
require_relative "tiny_agent/missing_tool"
require_relative "tiny_agent/tools/get_balance"
require_relative "tiny_agent/tools/find_category"
require_relative "tiny_agent/tools/get_category_total"
require_relative "tiny_agent/toolbox"
require_relative "tiny_agent/result"
require_relative "tiny_agent/conversation"
require_relative "tiny_agent/agent"
