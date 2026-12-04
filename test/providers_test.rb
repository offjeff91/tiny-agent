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

  def test_anthropic_reads_the_key_from_the_environment
    with_env("ANTHROPIC_API_KEY" => "env-key") do
      assert_instance_of TinyAgent::Providers::Anthropic, TinyAgent::Providers.build("anthropic", model: "test-model")
    end
  end

  def test_anthropic_without_a_key_raises_when_built
    with_env("ANTHROPIC_API_KEY" => nil) do
      error = assert_raises(TinyAgent::Providers::MissingApiKey) do
        TinyAgent::Providers.build("anthropic", model: "test-model")
      end

      assert_match(/ANTHROPIC_API_KEY is not set/, error.message)
    end
  end

  def test_anthropic_treats_a_blank_key_as_missing
    # An ERB line in config/tiny_agent.yml renders a missing value as "".
    with_env("ANTHROPIC_API_KEY" => nil) do
      assert_raises(TinyAgent::Providers::MissingApiKey) do
        TinyAgent::Providers.build("anthropic", model: "test-model", api_key: " ")
      end
    end
  end

  def test_anthropic_with_an_injected_client_needs_no_key
    with_env("ANTHROPIC_API_KEY" => nil) do
      assert_instance_of TinyAgent::Providers::Anthropic,
        TinyAgent::Providers::Anthropic.new(model: "test-model", client: Object.new)
    end
  end

  private

  # Sets environment variables for the block and puts the old values back.
  def with_env(values)
    saved = values.keys.to_h { |key| [key, ENV[key]] }
    values.each { |key, value| ENV[key] = value }
    yield
  ensure
    saved.each { |key, value| ENV[key] = value }
  end
end
