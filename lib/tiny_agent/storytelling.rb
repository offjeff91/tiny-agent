require "json"
require "storytelling"

# Everything tiny_agent tells, in one place, and the only file that knows
# storytelling. The agent's classes have no telling in them: this script
# says which method of Agent::Run is the story and which are its steps;
# makes Trace, the record of one question, with its tokens and cost;
# what each value reads like; TinyAgent.narrate; and where each trace is
# recorded, from the settings given to TinyAgent::Telling.configure.
#
# The agent works without it. An app that wants its questions told
# requires it, after tiny_agent:
#
#   require "tiny_agent/storytelling"
#   TinyAgent::Telling.configure(pricing: {input_per_million: 3.0, output_per_million: 15.0},
#     log: true, traces: "log/tiny_agent.jsonl", keep_traces_for: 7)
#
# In Rails, the Railtie does both from a telling: section of
# config/tiny_agent.yml.
#
#   Question: "How much did I spend on rent?"
#   Answer: "You spent 900.00 on rent."
#   Took 3.5 s, 2 model calls, 1 tool run, 1,100 tokens (1,000 in, 100 out), cost $0.0045.
#
#   1. Asked the model (1.5 s, 840 tokens). It asked to run get_category_total {"category_id":3}.
#   2. Ran get_category_total {"category_id":3} (10 ms): 900.0
#   3. Asked the model again, with the tool results (2.0 s, 260 tokens). It answered: "You spent 900.00 on rent."
Storytelling.tell TinyAgent::Agent::Run do
  # The record of one question: every model call (send_message) and tool
  # run (run_tool) as a Storytelling::Call with its raw value, then how it
  # ended. pricing is the configured {input_per_million:, output_per_million:}.
  record "TinyAgent::Trace" do
    fields :question, history_size: 0, pricing: nil

    def input_tokens = total(:input_tokens)

    def output_tokens = total(:output_tokens)

    def tokens = input_tokens + output_tokens

    # In dollars; nil when the app configured no pricing.
    def cost
      return unless pricing
      (input_tokens * pricing[:input_per_million] + output_tokens * pricing[:output_per_million]) / 1_000_000.0
    end
  end

  story :call, reader: :trace, clock: :clock,
    with: -> { {question: @messages.last[:text], history_size: @messages.size - 1, pricing: TinyAgent::Telling.pricing} }
  record_to { TinyAgent::Telling.recorders }

  step :send_message do |response, took|
    "#{asked} (#{took}, #{number(tokens(response.usage))} tokens). #{what_the_model_did(response)}"
  end

  step :run_tool do |result, took, call|
    ran = "Ran #{call.name} #{JSON.generate(call.input)} (#{took})"
    result.error ? "#{ran}. It failed: #{cut(result.content)}" : "#{ran}: #{cut(result.content)}"
  end

  outcome by: :status,
    ok: ->(_) { "Answer: #{quote(last_text)}" },
    truncated: ->(_) { "Cut off at the token limit. Partial answer: #{quote(last_text)}" },
    refused: "The model refused to answer.",
    turn_limit: ->(_) { "Stopped after #{plural(calls(:send_message).size, "model call")}: the model still wanted tools." },
    unexpected_stop: "Stopped: the model stopped for a reason the gem does not know.",
    error: ->(message) { "Failed: #{message}" },
    running: "Still running."

  total :input_tokens, from: :send_message, by: ->(response) { response.usage.input_tokens }
  total :output_tokens, from: :send_message, by: ->(response) { response.usage.output_tokens }

  # TinyAgent.narrate { ... }: every question asked in the block, told,
  # then the totals.
  narration on: TinyAgent do
    def traces = subjects

    def tokens = total(:tokens) || 0

    # nil when no question had pricing.
    def cost = total(:cost)

    private

    def summary
      parts = ["In total: #{plural(traces.size, "question")}", seconds(duration), "#{number(tokens)} tokens"]
      parts << format("cost $%.4f", cost) if cost
      "#{parts.join(", ")}."
    end

    def nothing_told = "No questions were asked."
  end

  header { "Question: #{quote(chronicle.question)}#{history_note}" }
  header { outcome }
  header { totals }

  helpers do
    def history_note
      earlier = chronicle.history_size
      earlier.zero? ? "" : " (after #{plural(earlier, "earlier message")})"
    end

    def totals
      parts = []
      parts << "Took #{seconds(chronicle.duration)}" if chronicle.duration
      parts << plural(calls(:send_message).size, "model call")
      parts << plural(calls(:run_tool).size, "tool run")
      parts << "#{number(chronicle.tokens)} tokens (#{number(chronicle.input_tokens)} in, #{number(chronicle.output_tokens)} out)"
      parts << format("cost $%.4f", chronicle.cost) if chronicle.cost
      "#{parts.join(", ")}."
    end

    def asked
      step.equal?(calls(:send_message).first) ? "Asked the model" : "Asked the model again, with the tool results"
    end

    def what_the_model_did(response)
      case response.stop
      when :tool_use
        tools = response.tool_calls.map { |call| "#{call.name} #{JSON.generate(call.input)}" }.join(", ")
        said = response.text.empty? ? "It" : "It said #{quote(response.text)} and"
        "#{said} asked to run #{tools}."
      when :done then "It answered: #{quote(response.text)}"
      when :truncated then "It ran out of tokens: #{quote(response.text)}"
      when :refused then "It refused."
      else "It stopped for a reason the gem does not know."
      end
    end

    def tokens(usage) = usage.input_tokens + usage.output_tokens

    def last_text = calls(:send_message).last&.value&.text.to_s
  end
end

module TinyAgent
  # The settings of the telling, with keys that fit in a YAML file:
  #   pricing          {input_per_million:, output_per_million:}, to show costs
  #   log              true to write each question's story to logger
  #   logger           where log writes; $stdout by default, Rails.logger in Rails
  #   traces           a file to save every trace in, one JSON line each
  #   keep_traces_for  days to keep saved traces; without it, they are all kept
  #   recorders        more recorders, any objects with record(trace)
  # Not named Storytelling, which inside TinyAgent would hide the gem.
  module Telling
    def self.configure(pricing: nil, log: false, logger: nil, traces: nil, keep_traces_for: nil, recorders: [])
      raise ArgumentError, "keep_traces_for: needs traces: to know which file to clean" if keep_traces_for && !traces

      @pricing = pricing
      @recorders = recorders + Storytelling::Recorders.build(log:, logger:, tag: "tiny_agent",
        file: traces, keep_for: keep_traces_for, load: Trace.method(:from_h))
    end

    def self.pricing = @pricing

    def self.recorders = @recorders || []

    # Back to nothing configured, for tests.
    def self.reset
      @pricing = nil
      @recorders = nil
    end
  end
end
