module TinyAgent
  # The record of one question: every model call (send_message) and tool
  # run (run_tool) as a Storytelling::Call, in order, with its value and
  # duration, then how it ended. Everything else (times, status, to_h and
  # from_h, story) comes from Storytelling::Chronicle and the script in
  # lib/tiny_agent/storytelling.rb, which also adds up the tokens.
  class Trace < Storytelling::Chronicle
    # history_size is how many earlier messages were sent before the
    # question, when the agent keeps a conversation.
    fields :question, history_size: 0, pricing: nil

    def usage = total(:usage)

    # nil when the app configured no pricing.
    def cost = pricing&.cost(usage)
  end
end

require_relative "trace/pricing"
require_relative "trace/narration"
