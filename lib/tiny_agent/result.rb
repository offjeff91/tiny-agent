module TinyAgent
  # What ask returns. status is :ok, or the reason there is no complete answer.
  Result = Struct.new(:status, :text)
end
