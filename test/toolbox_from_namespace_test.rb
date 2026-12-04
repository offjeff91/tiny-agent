require "test_helper"

class ToolboxFromNamespaceTest < Minitest::Test
  def tool_names(namespace)
    TinyAgent::Toolbox.from_namespace(namespace).definitions.map { |definition| definition[:name] }
  end

  def test_holds_every_tool_class_in_the_namespace
    assert_equal ["boom", "echo"], tool_names(TestTools)
  end

  def test_sorts_the_tools_by_name
    # Module#constants has no fixed order: the same module can list Echo
    # before Boom in one process and after it in another. This namespace
    # lists them in the wrong order on purpose, so the sort is what fixes it.
    namespace = Module.new
    namespace.const_set(:Echo, TestTools::Echo)
    namespace.const_set(:Boom, TestTools::Boom)
    def namespace.constants(*) = [:Echo, :Boom]

    assert_equal ["boom", "echo"], tool_names(namespace)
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
