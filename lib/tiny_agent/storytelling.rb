require "storytelling"

Storytelling.tell TinyAgent::Agent::Run do
  story_for :call do
    keep :question, :history_size
    header
    outcome by: :status

    tell :stop, from: :send_message
    tell :error, from: :run_tool

    tell { total_of send_message: :usage }
  end

  narration on: TinyAgent
end
