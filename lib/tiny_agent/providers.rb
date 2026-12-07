module TinyAgent
  # Picks an adapter by name. Each loads its SDK only when built, so the gem
  # depends on none.
  module Providers
    class UnknownProvider < ArgumentError; end

    class MissingDependency < StandardError; end

    class MissingApiKey < StandardError; end

    # The kinds of failure worth asking again later.
    RETRYABLE = %i[busy unavailable timeout]

    # What the narration keeps of a failure; detail is the provider's own
    # words, which may hold request ids, so it stays out of the Result.
    Failure = Data.define(:kind, :retryable, :detail)

    # A call to the provider failed. Adapters raise only these; kind says
    # which, and whether asking again may help.
    class Error < StandardError
      def kind = :failed

      def retryable? = RETRYABLE.include?(kind)

      def failure = Failure.new(kind:, retryable: retryable?, detail: message)
    end

    # The provider is busy for now; retry_after is the wait it asked for, if any.
    class Busy < Error
      attr_reader :retry_after

      def initialize(message = "the provider is busy", retry_after: nil)
        super(message)
        @retry_after = retry_after
      end

      def kind = :busy
    end

    # The network or the provider's servers failed.
    class Unavailable < Error
      def kind = :unavailable
    end

    # The call ran out of time.
    class Timeout < Error
      def kind = :timeout
    end

    # The provider refused the request: a bad key, a malformed request.
    class Rejected < Error
      def kind = :rejected
    end

    def self.build(name, **options)
      case name.to_s
      when "anthropic" then Anthropic.new(**options)
      else raise UnknownProvider, "unknown provider #{name.inspect}; available: anthropic"
      end
    end
  end
end
