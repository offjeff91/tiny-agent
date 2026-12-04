require "test_helper"
require "stringio"
require "tmpdir"

class RecordersTest < Minitest::Test
  def trace(question = "Hi", started_at: Time.utc(2026, 12, 4, 10), status: :ok)
    trace = TinyAgent::Trace.new(question:, started_at:)
    trace.add_model_call(TinyAgent::Response.new(stop: :done, text: "Hello"), duration: 1.0)
    trace.finish(status, at: started_at + 1)
    trace
  end

  def test_memory_keeps_the_last_traces_up_to_its_limit
    memory = TinyAgent::Recorders::Memory.new(limit: 2)

    %w[one two three].each { |question| memory.record(trace(question)) }

    assert_equal ["two", "three"], memory.traces.map(&:question)
    assert_equal "three", memory.last.question
  end

  def test_log_writes_the_story_at_info_when_ok
    output = StringIO.new
    TinyAgent::Recorders::Log.new(Logger.new(output)).record(trace)

    assert_match(/INFO -- : \[tiny_agent\]\nQuestion: "Hi"\nAnswer: "Hello"/, output.string)
  end

  def test_log_writes_at_warn_when_the_question_did_not_end_ok
    output = StringIO.new
    TinyAgent::Recorders::Log.new(Logger.new(output)).record(trace(status: :refused))

    assert_match(/WARN -- : \[tiny_agent\]/, output.string)
  end

  def test_json_lines_saves_traces_and_reads_them_back
    Dir.mktmpdir do |dir|
      recorder = TinyAgent::Recorders::JsonLines.new(File.join(dir, "log", "traces.jsonl"))

      recorder.record(trace("one"))
      recorder.record(trace("two"))

      assert_equal 2, File.readlines(recorder.path).size
      assert_equal ["one", "two"], recorder.traces.map(&:question)
      assert_equal trace("two").story, recorder.traces.last.story
    end
  end

  def test_json_lines_deletes_traces_older_than_keep_for_days
    Dir.mktmpdir do |dir|
      now = Time.utc(2026, 12, 10, 12)
      recorder = TinyAgent::Recorders::JsonLines.new(File.join(dir, "traces.jsonl"), keep_for: 7, clock: -> { now })

      recorder.record(trace("eight days old", started_at: now - 8 * 86_400))
      recorder.record(trace("six days old", started_at: now - 6 * 86_400))
      recorder.record(trace("new", started_at: now))

      assert_equal ["six days old", "new"], recorder.traces.map(&:question)
    end
  end

  def test_json_lines_without_keep_for_keeps_everything
    Dir.mktmpdir do |dir|
      recorder = TinyAgent::Recorders::JsonLines.new(File.join(dir, "traces.jsonl"))

      recorder.record(trace("a year old", started_at: Time.utc(2025, 12, 4)))
      recorder.record(trace("new"))

      assert_equal 2, recorder.traces.size
    end
  end

  def test_json_lines_with_no_file_yet_has_no_traces
    Dir.mktmpdir do |dir|
      assert_empty TinyAgent::Recorders::JsonLines.new(File.join(dir, "none.jsonl")).traces
    end
  end
end
