module TinyAgent
  # What ask returns. status is :ok, or the reason there is no complete answer.
  Result = Struct.new(:status, :text) do
    # Turns the model's last response into a Result, by its stop_reason.
    def self.from(response)
      case response.stop_reason
      when :end_turn then new(status: :ok, text: text_of(response))
      when :max_tokens then new(status: :truncated, text: text_of(response))
      when :refusal then new(status: :refused, text: "")
      else new(status: :unexpected_stop, text: "")
      end
    end

    def self.text_of(response)
      response.content.select { |block| block.type == :text }.map(&:text).join
    end
    private_class_method :text_of
  end
end
