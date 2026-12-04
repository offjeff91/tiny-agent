require "time"

module TinyAgent
  # The record of one question: every model call and tool run, in order,
  # with how long each took and the tokens it used, then how it ended. A Run
  # fills it in as it goes. It answers the totals (duration, usage, cost),
  # tells itself in plain English with story, and turns into a plain hash
  # for saving with to_h, and back with from_h.
  class Trace
    # One call to the model: its answer, why it stopped, and what it used.
    ModelCall = Data.define(:duration, :stop, :text, :tool_calls, :usage)

    # One tool run: what the model sent it and what it answered.
    ToolRun = Data.define(:duration, :name, :input, :content, :error)

    attr_reader :question, :history_size, :pricing, :started_at, :finished_at, :status, :error, :steps

    # history_size is how many earlier messages were sent before the
    # question, when the agent keeps a conversation.
    def initialize(question:, started_at:, history_size: 0, pricing: nil, steps: [], finished_at: nil, status: nil, error: nil)
      @question = question
      @started_at = started_at
      @history_size = history_size
      @pricing = pricing
      @steps = steps
      @finished_at = finished_at
      @status = status
      @error = error
    end

    def add_model_call(response, duration:)
      steps << ModelCall.new(duration:, stop: response.stop, text: response.text, tool_calls: response.tool_calls, usage: response.usage)
    end

    def add_tool_run(tool_call, tool_result, duration:)
      steps << ToolRun.new(duration:, name: tool_call.name, input: tool_call.input, content: tool_result.content, error: tool_result.error)
    end

    # status is the Result's status, or :error when the run raised; error is then its message.
    def finish(status, at:, error: nil)
      @status = status
      @finished_at = at
      @error = error
    end

    # What Storytelling::Narrator tells the trace when the run ends.
    def finished(result, at:)
      finish(result.status, at:)
    end

    def failed(error, at:)
      finish(:error, at:, error: "#{error.class}: #{error.message}")
    end

    # Whether the question was answered; Storytelling's Log warns when not.
    def ok?
      status == :ok
    end

    def model_calls
      steps.grep(ModelCall)
    end

    def tool_runs
      steps.grep(ToolRun)
    end

    # Seconds from the question to the end, or nil while it runs.
    def duration
      finished_at && finished_at - started_at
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

    # Only strings, numbers, booleans, nil, arrays and hashes, ready for JSON.
    def to_h
      {
        question:, history_size:, status: status&.to_s, error:,
        started_at: started_at.iso8601(6), finished_at: finished_at&.iso8601(6),
        pricing: pricing&.to_h,
        steps: steps.map { |step| step_to_h(step) }
      }
    end

    # Rebuilds a Trace from to_h, read back with symbol keys (JSON.parse(..., symbolize_names: true)).
    def self.from_h(hash)
      new(
        question: hash[:question], history_size: hash[:history_size],
        status: hash[:status]&.to_sym, error: hash[:error],
        started_at: Time.iso8601(hash[:started_at]),
        finished_at: hash[:finished_at] && Time.iso8601(hash[:finished_at]),
        pricing: hash[:pricing] && Pricing.new(**hash[:pricing]),
        steps: hash[:steps].map { |step| step_from_h(step) }
      )
    end

    def self.step_from_h(step)
      if step[:type] == "model_call"
        ModelCall.new(duration: step[:duration], stop: step[:stop].to_sym, text: step[:text],
          tool_calls: step[:tool_calls].map { |call| ToolCall.new(**call) }, usage: Usage.new(**step[:usage]))
      else
        ToolRun.new(duration: step[:duration], name: step[:name], input: step[:input], content: step[:content], error: step[:error])
      end
    end
    private_class_method :step_from_h

    private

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
