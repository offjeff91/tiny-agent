require "storytelling"

# Everything tiny_agent tells, in one place, and the only file that knows
# storytelling. The agent's classes have no telling in them: this script
# says which method of Agent::Run is the story and which are its steps;
# makes Trace, the record of one question, with its tokens and cost;
# what each value reads like; TinyAgent.narrate; and where each trace is
# recorded, from the settings given to Storytelling.configure.
#
# The agent works without it. An app that wants its questions told
# requires it, after tiny_agent:
#
#   require "tiny_agent/storytelling"
#   Storytelling.configure TinyAgent::Trace, log: true, file: "log/tiny_agent.jsonl", keep_for: 7,
#     pricing: {input_per_million: 3.0, output_per_million: 15.0}
#
# log:, logger:, file:, keep_for: and recorders: say where each trace is
# recorded; pricing: is read below, for the cost.
#
# In Rails, the Railtie does both from a telling: section of
# config/tiny_agent.yml.
#
#   Question: "How much did I spend on rent?"
#   Answer: "You spent 900.00 on rent."
#   Took 3.5 s; model calls: 2, tool runs: 1, tokens: 1,100 (1,000 in, 100 out), cost: $0.0045.
#
#   1. Asked the model (1.5 s, 800 tokens in, 40 out). It asked to run get_category_total.
#   2. Ran get_category_total {"category_id":3} (10 ms): 900.0
#   3. Asked the model (2.0 s, 200 tokens in, 60 out). It answered: "You spent 900.00 on rent."
Storytelling.tell TinyAgent::Agent::Run do
  # The record of one question: every model call (send_message) and tool
  # run (run_tool) as a Storytelling::Call with its raw value, then how it
  # ended. pricing is the configured {input_per_million:, output_per_million:}.
  record "TinyAgent::Trace" do
    fields :question, history_size: 0, pricing: nil

    def input_tokens = total(:input_tokens)

    def output_tokens = total(:output_tokens)

    def tokens = input_tokens + output_tokens

    # In dollars, to a hundredth of a cent; nil when the app configured no
    # pricing.
    def cost
      return unless pricing
      ((input_tokens * pricing[:input_per_million] + output_tokens * pricing[:output_per_million]) / 1_000_000.0).round(4)
    end
  end

  story :call, reader: :trace, clock: :clock,
    with: -> { {question: @messages.last[:text], history_size: @messages.size - 1, pricing: TinyAgent::Trace.settings[:pricing]} }

  # Its lines are in storytelling.en.yml, under steps.send_message, by
  # why the model stopped.
  step :send_message, by: :stop

  # Its lines are under steps.run_tool, by whether the tool failed.
  step :run_tool, by: :error

  # The sentences are in storytelling.en.yml, under outcome:.
  outcome by: :status

  total :input_tokens, from: :send_message, by: ->(response) { response.usage.input_tokens }
  total :output_tokens, from: :send_message, by: ->(response) { response.usage.output_tokens }

  # TinyAgent.narrate { ... }: every question asked in the block, told,
  # then the totals, from narration: in storytelling.en.yml.
  narration on: TinyAgent
end
