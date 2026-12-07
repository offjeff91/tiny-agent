module TinyAgent
  # Provider adapters, and a factory so the app can pick one by name from
  # its own configuration. Each adapter loads its SDK only when it is built,
  # so tiny_agent depends on no provider gem; the app adds the one it uses.
  module Providers
    class UnknownProvider < ArgumentError; end

    class MissingDependency < StandardError; end

    class MissingApiKey < StandardError; end

    # What an adapter raises when the provider is busy for now: too many
    # requests, or overloaded. Asking again a little later may work, so the
    # run does, within the deadline. retry_after is the seconds the provider
    # asked to wait, or nil when it did not say.
    class Busy < StandardError
      attr_reader :retry_after

      def initialize(message = "the provider is busy", retry_after: nil)
        super(message)
        @retry_after = retry_after
      end
    end

    def self.build(name, **options)
      case name.to_s
      when "anthropic" then Anthropic.new(**options)
      else raise UnknownProvider, "unknown provider #{name.inspect}; available: anthropic"
      end
    end
  end
end
