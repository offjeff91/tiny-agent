require "test_helper"

class UsageTest < Minitest::Test
  def usage(input, output) = TinyAgent::Usage.new(input_tokens: input, output_tokens: output)

  def test_usages_add_up
    assert_equal usage(150, 40), usage(100, 10) + usage(50, 30)
  end

  def test_total_counts_input_and_output
    assert_equal 140, usage(100, 40).total
  end

  def test_pricing_charges_input_and_output_at_their_rates
    pricing = TinyAgent::Pricing.new(input_per_million: 3.0, output_per_million: 15.0)

    assert_in_delta 0.0045, pricing.cost(usage(1_000, 100))
  end
end
