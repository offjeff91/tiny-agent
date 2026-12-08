require "test_helper"

class ResultCapTest < Minitest::Test
  Below = Module.new do
    private

    def run_tools(contents)
      TinyAgent::ToolTurn.new(calls: [], results: contents.map { |content| TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content:) })
    end
  end

  class Host
    include Below
    include TinyAgent::Agent::Run::ResultCap

    attr_reader :limits

    def initialize(**limits) = @limits = TinyAgent::Agent::Limits.new(**limits)

    def run_tools!(*contents) = run_tools(contents)
  end

  def test_cuts_each_result_longer_than_the_limit
    long, short = Host.new.run_tools!("x" * 12_001, "ok").results.map(&:content)

    assert long.end_with?("\n[cut: showing the first 12000 of 12001 bytes]")
    assert_equal "ok", short
  end

  def test_keeps_a_result_that_fits
    assert_equal ["x" * 12_000], Host.new.run_tools!("x" * 12_000).results.map(&:content)
  end

  def test_the_limit_is_12_000_bytes_by_default
    assert_equal 12_000, TinyAgent::Agent::Limits.new.max_result_bytes
  end

  def test_cuts_at_a_given_limit
    long, short = Host.new(max_result_bytes: 5).run_tools!("x" * 6, "abcde").results.map(&:content)

    assert_equal "xxxxx\n[cut: showing the first 5 of 6 bytes]", long
    assert_equal "abcde", short
  end
end
