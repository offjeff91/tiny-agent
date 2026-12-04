require "minitest/autorun"
require "tiny_agent"

class ProvidersTest < Minitest::Test
  # An Anthropic adapter on a machine without the anthropic gem.
  class AnthropicWithoutSDK < TinyAgent::Providers::Anthropic
    private

    def require(_name)
      raise LoadError
    end
  end

  def test_build_anthropic_returns_the_anthropic_adapter
    # Builds a real SDK client with a dummy key; nothing is sent.
    provider = TinyAgent::Providers.build("anthropic", model: "test-model", api_key: "test-key")

    assert_instance_of TinyAgent::Providers::Anthropic, provider
  end

  def test_build_accepts_a_symbol
    assert_instance_of TinyAgent::Providers::Anthropic,
      TinyAgent::Providers.build(:anthropic, model: "test-model", api_key: "test-key")
  end

  def test_build_an_unknown_provider_names_the_available_ones
    error = assert_raises(TinyAgent::Providers::UnknownProvider) do
      TinyAgent::Providers.build("openai", model: "gpt")
    end

    assert_equal %(unknown provider "openai"; available: anthropic), error.message
  end

  def test_anthropic_without_its_gem_says_what_to_add
    error = assert_raises(TinyAgent::Providers::MissingDependency) do
      AnthropicWithoutSDK.new(model: "test-model")
    end

    assert_match(/add gem "anthropic"/, error.message)
  end
end
