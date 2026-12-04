require "test_helper"

class UsageTest < Minitest::Test
  def usage(input, output) = TinyAgent::Usage.new(input_tokens: input, output_tokens: output)

  def test_usages_add_up
    assert_equal usage(150, 40), usage(100, 10) + usage(50, 30)
  end

  def test_total_counts_input_and_output
    assert_equal 140, usage(100, 40).total
  end
end
