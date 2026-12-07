module TinyAgent
  # What ask returns. status is :ok, or the reason there is no complete answer.
  # failure is the kind of provider failure that ended it, if one did.
  # proposals are the writes the model proposed, given only with :ok, when
  # the user has read the answer that explains them.
  Result = Struct.new(:status, :text, :failure, :proposals) do
    def initialize(status:, text:, failure: nil, proposals: [])
      super
    end

    def self.from(response)
      case response.stop
      when :done then new(status: :ok, text: response.text)
      when :truncated then new(status: :truncated, text: response.text)
      when :refused then new(status: :refused, text: "")
      else new(status: :unexpected_stop, text: "")
      end
    end

    def retryable? = Providers::RETRYABLE.include?(failure)
  end
end
