module TinyAgent
  # Provider adapters, and a factory so the app can pick one by name from
  # its own configuration. Each adapter loads its SDK only when it is built,
  # so tiny_agent depends on no provider gem; the app adds the one it uses.
  module Providers
    class UnknownProvider < ArgumentError; end

    class MissingDependency < StandardError; end

    class MissingApiKey < StandardError; end

    def self.build(name, **options)
      case name.to_s
      when "anthropic" then Anthropic.new(**options)
      else raise UnknownProvider, "unknown provider #{name.inspect}; available: anthropic"
      end
    end
  end
end
