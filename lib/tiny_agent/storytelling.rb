require "storytelling"

Storytelling.tell TinyAgent::Agent::Run do
  record "TinyAgent::Trace" do
    fields question: -> { @messages.last[:text] }, history_size: -> { @messages.size - 1 }
  end

  tell_story_of :call, say: :status do
    say :stop, from: :send_message
    say :error, from: :run_tool
  end

  total "send_message.usage"
  price "usage", per: 1_000_000

  narration on: TinyAgent
end
