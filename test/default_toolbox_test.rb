require "minitest/autorun"
require "tiny_agent"

class DefaultToolboxTest < Minitest::Test
  def toolbox
    TinyAgent::DEFAULT_TOOLBOX
  end

  def test_holds_the_three_example_tools
    assert_equal ["get_balance", "find_category", "get_category_total"], toolbox.definitions.map { |definition| definition[:name] }
  end

  def test_example_tools_return_their_fixed_values
    assert_in_delta 1032.40, toolbox.find("get_balance").call({})
    assert_equal 3, toolbox.find("find_category").call({name: "Rent"})
    assert_equal "not found", toolbox.find("find_category").call({name: "travel"})
    assert_in_delta 132.40, toolbox.find("get_category_total").call({category_id: 7})
  end
end
