require "storytelling"

Storytelling.tell TinyAgent::Agent::Run do
  story_for :call, keep: [:question, :history_size], header: true, footer: true do
    ending by: :status

    step :ask_model, by: :stop
    step :run_tools, by: :outcome
    step :proposed
    step :provider_failed, by: :retryable

    total_of ask_model: :usage
  end
end
