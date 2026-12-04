require "rails" # before tiny_agent, which loads its Railtie only when Rails is loaded
require "tmpdir"
require "test_helper"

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

  include ResetTinyAgent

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

  def test_a_traces_file_is_relative_to_the_app_root
    app = app_with({llm: FakeLLM.new(FakeLLM.text("Hello")), telling: {traces: "log/tiny_agent.jsonl"}})

    TinyAgent::Railtie.setup(app)
    TinyAgent.agent.ask("Hi")

    assert app.root.join("log", "tiny_agent.jsonl").exist?
  end

  def test_recorders_are_class_names_that_record_themselves
    recorder = Module.new do
      def self.traces = @traces ||= []

      def self.record(trace) = traces << trace
    end
    Object.const_set(:TraceRecord, recorder)
    app = app_with({llm: FakeLLM.new(FakeLLM.text("Hello")), telling: {recorders: ["TraceRecord"]}})

    TinyAgent::Railtie.setup(app)
    TinyAgent.agent.ask("Hi")

    assert_equal ["Hi"], TraceRecord.traces.map(&:question)
  ensure
    Object.send(:remove_const, :TraceRecord) if Object.const_defined?(:TraceRecord)
  end
end
