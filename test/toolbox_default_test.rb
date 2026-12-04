require "minitest/autorun"
require "tiny_agent"

class ToolboxDefaultTest < Minitest::Test
  def tool_names
    TinyAgent::Toolbox.default.definitions.map { |definition| definition[:name] }
  end

  def test_holds_every_tool_in_tools_sorted_by_name
    assert_equal ["find_category", "get_balance", "get_category_total"], tool_names
  end

  def test_a_new_tool_class_in_tools_joins_without_other_changes
    TinyAgent::Tools.const_set(:AddTwo, Class.new(TinyAgent::Tool) {
      def name
        "add_two"
      end

      def description
        "Adds two to a number."
      end

      def input_schema
        {type: "object", properties: {n: {type: "integer"}}, required: ["n"]}
      end

      def call(input)
        input[:n] + 2
      end
    })

    assert_equal ["add_two", "find_category", "get_balance", "get_category_total"], tool_names
  ensure
    TinyAgent::Tools.send(:remove_const, :AddTwo)
  end

  def test_example_tools_return_their_fixed_values
    toolbox = TinyAgent::Toolbox.default

    assert_in_delta 1032.40, toolbox.find("get_balance").call({})
    assert_equal 3, toolbox.find("find_category").call({name: "Rent"})
    assert_equal "not found", toolbox.find("find_category").call({name: "travel"})
    assert_in_delta 132.40, toolbox.find("get_category_total").call({category_id: 7})
  end
end
