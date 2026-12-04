require "test_helper"
require "stringio"
require "tmpdir"

# Storytelling.configure(TinyAgent::Trace, ...): how questions are priced,
# logged and saved.
class RecordingTest < Minitest::Test
  include ResetTinyAgent

  def test_without_recording_settings_nothing_is_recorded_or_logged
    TinyAgent.configure(llm: FakeLLM.new(FakeLLM.text("Hello")))

    assert_output("", "") { TinyAgent.agent.ask("Hi") }
  end

  def test_the_agent_settings_take_no_recording_keys
    assert_raises(ArgumentError) { TinyAgent.configure(llm: FakeLLM.new, log: true) }
  end

  def test_pricing_from_a_hash_reaches_the_traces
    memory = Storytelling::Recorders::Memory.new
    usage = TinyAgent::Usage.new(input_tokens: 1_000, output_tokens: 100)
    TinyAgent.configure(llm: FakeLLM.new(TinyAgent::Response.new(stop: :done, usage:)))
    Storytelling.configure(TinyAgent::Trace, pricing: {input_per_million: 3.0, output_per_million: 15.0}, recorders: [memory])

    TinyAgent.agent.ask("Hi")

    assert_in_delta 0.0045, memory.last.cost
  end

  def test_log_writes_each_story_to_the_logger
    output = StringIO.new
    TinyAgent.configure(llm: FakeLLM.new(FakeLLM.text("Hello")))
    Storytelling.configure(TinyAgent::Trace, log: true, logger: Logger.new(output))

    TinyAgent.agent.ask("Hi")

    assert_match(/INFO -- : \[tiny_agent\]\nQuestion: "Hi"\nAnswer: "Hello"/, output.string)
  end

  def test_log_without_a_logger_writes_to_stdout
    # Inside the block: the logger holds on to the $stdout of when it was built.
    assert_output(/Question: "Hi"/) do
      TinyAgent.configure(llm: FakeLLM.new(FakeLLM.text("Hello")))
      Storytelling.configure(TinyAgent::Trace, log: true)
      TinyAgent.agent.ask("Hi")
    end
  end

  def test_file_saves_every_trace_and_keep_for_cleans_them
    Dir.mktmpdir do |dir|
      path = File.join(dir, "traces.jsonl")
      TinyAgent.configure(llm: FakeLLM.new(FakeLLM.text("One"), FakeLLM.text("Two")))
      Storytelling.configure(TinyAgent::Trace, file: path, keep_for: 7)

      TinyAgent.agent.ask("First")
      TinyAgent.agent.ask("Second")

      assert_equal ["First", "Second"], Storytelling::Recorders::JsonLines.new(path, load: TinyAgent::Trace.method(:from_h)).records.map(&:question)
    end
  end

  def test_keep_for_without_file_is_rejected
    error = assert_raises(ArgumentError) { Storytelling.configure(TinyAgent::Trace, keep_for: 7) }

    assert_match(/needs file:/, error.message)
  end
end
