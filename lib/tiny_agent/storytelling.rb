require "storytelling"

Storytelling.tell TinyAgent::Agent::Run do
  record "TinyAgent::Trace" do
    fields :question, history_size: 0, pricing: nil

    def input_tokens = total(:input_tokens)

    def output_tokens = total(:output_tokens)

    def tokens = input_tokens + output_tokens

    def cost
      return unless pricing
      ((input_tokens * pricing[:input_per_million] + output_tokens * pricing[:output_per_million]) / 1_000_000.0).round(4)
    end
  end

  story :call, reader: :trace, clock: :clock,
    with: -> { {question: @messages.last[:text], history_size: @messages.size - 1, pricing: TinyAgent::Trace.settings[:pricing]} }

  step :send_message, by: :stop
  step :run_tool, by: :error
  outcome by: :status

  total :input_tokens, from: :send_message, by: ->(response) { response.usage.input_tokens }
  total :output_tokens, from: :send_message, by: ->(response) { response.usage.output_tokens }

  narration on: TinyAgent
end
