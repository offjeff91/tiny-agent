module TinyAgent
  # What ask returns. status is :ok, or the reason there is no complete answer.
  Result = Struct.new(:status, :text) do
    # Turns the model's last Response into a Result, by why the model stopped.
    def self.from(response)
      case response.stop
      when :done then new(status: :ok, text: response.text)
      when :truncated then new(status: :truncated, text: response.text)
      when :refused then new(status: :refused, text: "")
      else new(status: :unexpected_stop, text: "")
      end
    end
  end
end
