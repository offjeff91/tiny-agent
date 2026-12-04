require "minitest/autorun"
require "tiny_agent"
require_relative "test_tools"

class ToolboxFromNamespaceTest < Minitest::Test
  def tool_names(namespace)
    TinyAgent::Toolbox.from_namespace(namespace).definitions.map { |definition| definition[:name] }
  end

  def test_holds_every_tool_class_in_the_namespace_sorted_by_name
    assert_equal ["boom", "echo"], tool_names(TestTools)
  end

  def test_ignores_constants_that_are_not_tool_classes
    namespace = Module.new
    namespace.const_set(:Echo, TestTools::Echo)
    namespace.const_set(:LIMIT, 3)
    namespace.const_set(:Helper, Class.new)
    namespace.const_set(:Nested, Module.new)

    assert_equal ["echo"], tool_names(namespace)
  end

  def test_an_empty_namespace_gives_an_empty_toolbox
    assert_empty tool_names(Module.new)
  end
end
