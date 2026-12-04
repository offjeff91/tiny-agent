require "minitest/autorun"
require "tiny_agent"
require "tiny_agent/storytelling"
require_relative "fake_llm"
require_relative "test_tools"
require_relative "fake_clock"

# Builders for the gem's message hashes and tool results, so a test reads
# like the history it expects.
module MessageHelpers
  def user(text) = {role: :user, text:}

  def answer(text) = {role: :assistant, text:, tool_calls: []}

  def tool_result(id, content, error: false) = TinyAgent::ToolResult.new(tool_call_id: id, content:, error:)

  # Steps as a Run's send_message and run_tool record them.
  def model_call(response, duration:) = Storytelling::Call.new(name: :send_message, args: [], value: response, duration:)

  def tool_run(call, result, duration:) = Storytelling::Call.new(name: :run_tool, args: [call], value: result, duration:)
end

# For tests that call TinyAgent.configure, Storytelling.configure or
# define a Tools module: puts them back after each test, so no test sees another's setup.
module ResetTinyAgent
  def teardown
    super
    %i[@llm @max_calls @pricing].each do |name|
      TinyAgent.remove_instance_variable(name) if TinyAgent.instance_variable_defined?(name)
    end
    Storytelling.configure(TinyAgent)
    Object.send(:remove_const, :Tools) if Object.const_defined?(:Tools)
  end
end
