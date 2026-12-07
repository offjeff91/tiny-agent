Storytelling.tell TinyAgent::Confirmation do
  story_for :call, keep: [], header: true do
    ending by: :status

    step :failed
  end
end
