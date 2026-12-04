module TinyAgent
  # The record of one question: every model call and tool run, in order,
  # with how long each took and the tokens it used, then how it ended. A Run
  # fills it in as it goes. It answers the totals (usage, cost), tells
  # itself in plain English with story, and turns into a plain hash for
  # saving with to_h, and back with from_h.
  #
  # What any record of steps has (start, end, status, error, duration,
  # finished and failed for narrate, ok?) comes from Storytelling::Chronicle.
  #
  # Its parts live in trace/: the two kinds of step (ModelCall, ToolRun),
  # Pricing, the Story that tells it, and the Narration of a block.
  class Trace < Storytelling::Chronicle
    attr_reader :question, :history_size, :pricing

    # history_size is how many earlier messages were sent before the
    # question, when the agent keeps a conversation. The rest (started_at,
    # steps, status...) is Storytelling::Chronicle's.
    def initialize(question:, history_size: 0, pricing: nil, **chronicle)
      super(**chronicle)
      @question = question
      @history_size = history_size
      @pricing = pricing
    end

    def add_model_call(response, duration:)
      steps << ModelCall.new(duration:, stop: response.stop, text: response.text, tool_calls: response.tool_calls, usage: response.usage)
    end

    def add_tool_run(tool_call, tool_result, duration:)
      steps << ToolRun.new(duration:, name: tool_call.name, input: tool_call.input, content: tool_result.content, error: tool_result.error)
    end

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

    def to_h
      {question:, history_size:, pricing: pricing&.to_h, **super}
    end

    def self.fields_from_h(hash)
      {question: hash[:question], history_size: hash[:history_size], pricing: hash[:pricing] && Pricing.new(**hash[:pricing])}
    end

    def self.step_from_h(step)
      if step[:type] == "model_call"
        ModelCall.new(duration: step[:duration], stop: step[:stop].to_sym, text: step[:text],
          tool_calls: step[:tool_calls].map { |call| ToolCall.new(**call) }, usage: Usage.new(**step[:usage]))
      else
        ToolRun.new(duration: step[:duration], name: step[:name], input: step[:input], content: step[:content], error: step[:error])
      end
    end
    private_class_method :fields_from_h, :step_from_h

    private

    # The run's status is its Result's.
    def status_of(result)
      result.status
    end

    def step_to_h(step)
      case step
      in ModelCall
        {type: "model_call", duration: step.duration, stop: step.stop.to_s, text: step.text,
         tool_calls: step.tool_calls.map(&:to_h), usage: step.usage.to_h}
      in ToolRun
        {type: "tool_run", **step.to_h}
      end
    end
  end
end

require_relative "trace/model_call"
require_relative "trace/tool_run"
require_relative "trace/pricing"
require_relative "trace/story"
require_relative "trace/narration"
