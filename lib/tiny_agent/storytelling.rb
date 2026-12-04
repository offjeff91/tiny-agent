require "storytelling"

Storytelling.tell TinyAgent::Agent::Run do
  story_for :call do
    keep :question, :history_size
    header
    ending by: :status

    step :send_message, by: :stop
    step :run_tool, by: :error

    total_of send_message: :usage
  end

  narration on: TinyAgent
end
