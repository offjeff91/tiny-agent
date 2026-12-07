module TinyAgent
  # Picks an adapter by name. Each loads its SDK only when built, so the gem
  # depends on none.
  module Providers
    class UnknownProvider < ArgumentError; end

    class MissingDependency < StandardError; end

    class MissingApiKey < StandardError; end

    # The provider is busy for now; retry_after is the wait it asked for, if any.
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
