require "storytelling"

Storytelling.tell TinyAgent::Agent::Run do
  record "TinyAgent::Trace" do
    fields :question, history_size: 0

    # In dollars, to a hundredth of a cent; nil without pricing: in
    # Storytelling.configure.
    def cost
      pricing = settings[:pricing] or return
      used = usage or return
      ((used.input_tokens * pricing[:input_per_million] + used.output_tokens * pricing[:output_per_million]) / 1_000_000.0).round(4)
    end
  end

  story :call, reader: :trace, clock: :clock,
    with: -> { {question: @messages.last[:text], history_size: @messages.size - 1} }

  step :send_message, by: :stop
  step :run_tool, by: :error
  outcome by: :status

  total "send_message.usage"

  narration on: TinyAgent
end
