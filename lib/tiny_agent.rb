require "anthropic"

module TinyAgent
  MODEL = "claude-opus-5-5"
end

# Order matters: subclasses need Tool loaded first, and default_toolbox.rb
# builds DEFAULT_TOOLBOX while it loads, so the tools and Toolbox must exist.
require_relative "tiny_agent/tool"
require_relative "tiny_agent/missing_tool"
require_relative "tiny_agent/tools/get_balance"
require_relative "tiny_agent/tools/find_category"
require_relative "tiny_agent/tools/get_category_total"
require_relative "tiny_agent/toolbox"
require_relative "tiny_agent/result"
require_relative "tiny_agent/conversation"
require_relative "tiny_agent/default_toolbox"
require_relative "tiny_agent/agent"
