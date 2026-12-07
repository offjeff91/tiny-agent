require "test_helper"

class ResultCapTest < Minitest::Test
  Below = Module.new do
    private

    def run_tool(call) = TinyAgent::ToolResult.new(tool_call_id: "toolu_1", content: call)
  end

  class Host
    include Below
    include TinyAgent::Agent::Run::ResultCap

    def run_tool!(content) = run_tool(content)
  end

  def test_cuts_a_result_longer_than_the_limit
    content = Host.new.run_tool!("x" * 12_001).content

    assert content.end_with?("\n[cut: showing the first 12000 of 12001 bytes]")
  end

  def test_keeps_a_result_that_fits
    assert_equal "x" * 12_000, Host.new.run_tool!("x" * 12_000).content
  end
end
