module TinyAgent
  # The record of one question: every model call and tool run, in order,
  # with how long each took and the tokens it used, then how it ended. A Run
  # fills it in as it goes. It answers the totals (usage, cost), tells
  # itself in plain English with story.
  #
  # What any record of steps has (start, end, status, error, duration,
  # finished and failed for narrate, ok?, to_h and from_h for saving)
  # comes from Storytelling::Chronicle.
  #
  # Its parts live in trace/: the two kinds of step (ModelCall, ToolRun),
  # Pricing, the Story that tells it, and the Narration of a block.
  class Trace < Storytelling::Chronicle
    # history_size is how many earlier messages were sent before the
    # question, when the agent keeps a conversation.
    fields :question, history_size: 0, pricing: nil

    def model_calls
      steps.grep(ModelCall)
    end

    def tool_runs
      steps.grep(ToolRun)
    end

    def usage
      model_calls.map(&:usage).reduce(Usage.none, :+)
    end

    # nil when the app configured no pricing.
    def cost
      pricing&.cost(usage)
    end

    def story
      Story.new(self).to_s
    end

    private

    # The run's status is its Result's.
    def status_of(result)
      result.status
    end
  end
end

require_relative "trace/model_call"
require_relative "trace/tool_run"
require_relative "trace/pricing"
require_relative "trace/story"
require_relative "trace/narration"
