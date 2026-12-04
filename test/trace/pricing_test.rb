require "test_helper"

class PricingTest < Minitest::Test
  def test_charges_input_and_output_at_their_rates
    pricing = TinyAgent::Trace::Pricing.new(input_per_million: 3.0, output_per_million: 15.0)

    assert_in_delta 0.0045, pricing.cost(TinyAgent::Usage.new(input_tokens: 1_000, output_tokens: 100))
  end
end
