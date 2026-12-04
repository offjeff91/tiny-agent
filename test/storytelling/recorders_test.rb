# Only storytelling: it must work without tiny_agent.
require "minitest/autorun"
require "storytelling"
require "stringio"
require "tmpdir"

class RecordersTest < Minitest::Test
  # A subject with all a recorder may ask of it.
  Order = Struct.new(:number, :ok) do
    def self.from_h(hash) = new(**hash)

    def ok? = ok

    def story = "Order #{number}"
  end

  def order(number, ok: true) = Order.new(number:, ok:)

  def in_a_file(**options)
    Dir.mktmpdir do |dir|
      yield Storytelling::Recorders::JsonLines.new(File.join(dir, "log", "orders.jsonl"), **options)
    end
  end

  def test_record_hands_the_subject_to_every_recorder
    first = Storytelling::Recorders::Memory.new
    second = Storytelling::Recorders::Memory.new

    assert_nil Storytelling::Recorders.record(order(1), to: [first, second])
    assert_same first.last, second.last
  end

  def test_a_recorder_that_raises_only_warns_and_the_others_still_record
    broken = Object.new
    def broken.record(_subject) = raise(IOError, "disk full")
    memory = Storytelling::Recorders::Memory.new

    _, warning = capture_io { Storytelling::Recorders.record(order(1), to: [broken, memory]) }

    assert_match(/storytelling: Object could not record a RecordersTest::Order: IOError: disk full/, warning)
    assert_equal 1, memory.last.number
  end

  def test_memory_keeps_the_last_records_up_to_its_limit
    memory = Storytelling::Recorders::Memory.new(limit: 2)

    [1, 2, 3].each { |number| memory.record(order(number)) }

    assert_equal [2, 3], memory.records.map(&:number)
    assert_equal 3, memory.last.number
  end

  def test_log_writes_the_story_at_info_with_the_tag
    output = StringIO.new
    Storytelling::Recorders::Log.new(Logger.new(output), tag: "shop").record(order(1))

    assert_match(/INFO -- : \[shop\]\nOrder 1\n/, output.string)
  end

  def test_log_writes_at_warn_when_the_subject_is_not_ok
    output = StringIO.new
    Storytelling::Recorders::Log.new(Logger.new(output)).record(order(1, ok: false))

    assert_match(/WARN -- : Order 1\n/, output.string)
  end

  def test_log_writes_at_info_when_the_subject_has_no_ok
    output = StringIO.new
    subject = Struct.new(:story).new("Something happened")

    Storytelling::Recorders::Log.new(Logger.new(output)).record(subject)

    assert_match(/INFO -- : Something happened/, output.string)
  end

  def test_json_lines_saves_records_and_loads_them_back
    in_a_file(load: Order.method(:from_h)) do |recorder|
      recorder.record(order(1))
      recorder.record(order(2))

      assert_equal 2, File.readlines(recorder.path).size
      assert_equal [order(1), order(2)], recorder.records
    end
  end

  def test_json_lines_without_load_reads_plain_hashes
    in_a_file do |recorder|
      recorder.record(order(1))

      assert_equal [{number: 1, ok: true}], recorder.records
    end
  end

  def test_json_lines_deletes_records_older_than_keep_for_days
    now = Time.utc(2026, 12, 10, 12)
    clock = now - 8 * 86_400
    in_a_file(keep_for: 7, clock: -> { clock }) do |recorder|
      recorder.record(order(8))
      clock = now - 6 * 86_400
      recorder.record(order(6))
      clock = now
      recorder.record(order(0))

      assert_equal [6, 0], recorder.records.map { |record| record[:number] }
    end
  end

  def test_json_lines_without_keep_for_keeps_everything
    clock = Time.utc(2025, 12, 4)
    in_a_file(clock: -> { clock }) do |recorder|
      recorder.record(order(1))
      clock = Time.utc(2026, 12, 4)
      recorder.record(order(2))

      assert_equal 2, recorder.records.size
    end
  end

  def test_json_lines_with_no_file_yet_has_no_records
    in_a_file { |recorder| assert_empty recorder.records }
  end
end
