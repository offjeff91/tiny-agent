require "minitest/autorun"
require "rails"
require "tmpdir"
require "tiny_agent"
require_relative "../fake_llm"
require_relative "../test_tools"

class RailtieTest < Minitest::Test
  # Just enough of a Rails application for Railtie.setup.
  class FakeApp
    attr_reader :root, :eager_loaded

    def initialize(root, settings)
      @root = Pathname(root)
      @settings = settings
      @eager_loaded = []
    end

    def config_for(name)
      raise "unexpected #{name}" unless name == :tiny_agent
      @settings
    end

    def autoloaders
      self
    end

    def main
      self
    end

    def eager_load_namespace(namespace)
      @eager_loaded << namespace
    end
  end

  def teardown
    %i[@llm @max_calls].each do |name|
      TinyAgent.remove_instance_variable(name) if TinyAgent.instance_variable_defined?(name)
    end
    Object.send(:remove_const, :Tools) if Object.const_defined?(:Tools)
  end

  def app_with(settings, yml: true)
    root = Dir.mktmpdir
    FileUtils.mkdir_p(File.join(root, "config"))
    File.write(File.join(root, "config", "tiny_agent.yml"), "") if yml
    FakeApp.new(root, settings)
  end

  def test_is_loaded_when_rails_is
    assert TinyAgent::Railtie < Rails::Railtie
  end

  def test_configures_tiny_agent_from_the_yml_and_loads_the_tools_module
    llm = FakeLLM.new(FakeLLM.text("Hello"))
    Object.const_set(:Tools, TestTools)
    app = app_with({llm:, max_calls: 3})

    TinyAgent::Railtie.setup(app)

    assert_equal [TestTools], app.eager_loaded
    assert_equal :ok, TinyAgent.agent.ask("Hi").status
    assert_equal ["boom", "echo"], llm.requests.first[:tools].map { |tool| tool[:name] }
  end

  def test_without_a_tools_module_it_loads_nothing
    app = app_with({llm: FakeLLM.new})

    TinyAgent::Railtie.setup(app)

    assert_empty app.eager_loaded
  end

  def test_without_the_yml_it_leaves_tiny_agent_unconfigured
    TinyAgent::Railtie.setup(app_with({}, yml: false))

    assert_raises(TinyAgent::NotConfigured) { TinyAgent.agent }
  end
end
