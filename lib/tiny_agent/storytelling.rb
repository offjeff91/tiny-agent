require "storytelling"

Storytelling.tell TinyAgent::Agent::Run do
  record "TinyAgent::Trace" do
    fields :question, history_size: 0
  end

  story :call, reader: :trace, clock: :clock,
    with: -> { {question: @messages.last[:text], history_size: @messages.size - 1} }

  step :send_message, by: :stop
  step :run_tool, by: :error
  outcome by: :status

  total "send_message.usage"
  price "usage", per: 1_000_000

  narration on: TinyAgent
end
