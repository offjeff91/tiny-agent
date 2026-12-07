module TinyAgent
  module Providers
    class Anthropic
      # The SDK's errors, as the gem's Providers::Error kinds. Only its API
      # and conversion errors: its configuration errors are bugs and go on
      # raising.
      module Failures
        # Too many requests, overloaded: worth asking again.
        BUSY = [429, 529]
        # Request timeout, conflict: the SDK itself asks again on these.
        UNAVAILABLE = [408, 409]

        module_function

        def sdk_error?(error) = defined?(::Anthropic::Errors::Error) && error.is_a?(::Anthropic::Errors::Error)

        def from(error)
          case error
          when ::Anthropic::Errors::APITimeoutError then Timeout.new(error.message)
          when ::Anthropic::Errors::APIConnectionError then Unavailable.new(error.message)
          when ::Anthropic::Errors::APIStatusError then from_status(error)
          when ::Anthropic::Errors::ConversionError then Error.new(error.message)
          else error
          end
        end

        def from_status(error)
          if BUSY.include?(error.status) then Busy.new(error.message, retry_after: retry_after(error))
          elsif UNAVAILABLE.include?(error.status) || error.status >= 500 then Unavailable.new(error.message)
          else Rejected.new(error.message)
          end
        end

        def retry_after(error)
          headers = error.respond_to?(:headers) ? error.headers : nil
          Float(headers["retry-after"], exception: false) if headers
        end
      end
    end
  end
end
