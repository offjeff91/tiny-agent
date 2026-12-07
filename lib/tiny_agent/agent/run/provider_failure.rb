module TinyAgent
  class Agent
    class Run
      # A provider that fails ends the question instead of raising: a
      # timeout as :timed_out, anything else as :provider_error. The
      # provider's message goes to the story through provider_failed, not
      # into the Result. Other errors are bugs and go on raising.
      module ProviderFailure
        private

        def ask_model
          super
        rescue Providers::Timeout => e
          provider_failed(e)
          stop(:timed_out)
        rescue Providers::Error => e
          stop(:provider_error, failure: provider_failed(e).kind)
        end

        def provider_failed(error) = error.failure
      end
    end
  end
end
