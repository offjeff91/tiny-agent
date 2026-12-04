require "storytelling"

Storytelling.tell TinyAgent::Agent::Run do
  story_for :call do
    header :question, history_size: 0

    tell :stop, from: :send_message
    tell :error, from: :run_tool

    tell { total_of send_message: :usage }
  end

  narration on: TinyAgent
end
