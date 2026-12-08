require "test_helper"

class UsageTest < Minitest::Test
  include ResetTinyAgent

  PRICING = {input_tokens: 3.0, output_tokens: 15.0}

  def usage(input_tokens, output_tokens) = TinyAgent::Usage.new(input_tokens:, output_tokens:)

  def test_none_is_zero_tokens
    assert_equal usage(0, 0), TinyAgent::Usage.none
  end

  def test_cost_is_nil_without_pricing
    TinyAgent.configure(llm: FakeLLM.new)

    assert_nil usage(1_000, 1_000).cost
  end

  def test_cost_is_nil_before_anything_is_configured
    assert_nil usage(1_000, 1_000).cost
  end

  def test_cost_prices_each_million_tokens
    TinyAgent.configure(llm: FakeLLM.new, pricing: PRICING)

    assert_equal 18.0, usage(1_000_000, 1_000_000).cost
    assert_equal 3.0, usage(1_000_000, 0).cost
    assert_equal 15.0, usage(0, 1_000_000).cost
  end

  def test_cost_of_none_is_zero
    TinyAgent.configure(llm: FakeLLM.new, pricing: PRICING)

    assert_equal 0.0, TinyAgent::Usage.none.cost
  end

  def test_cost_is_rounded_to_four_decimals
    TinyAgent.configure(llm: FakeLLM.new, pricing: PRICING)

    assert_equal 0.0105, usage(1_234, 456).cost
    assert_equal 0.0, usage(1, 0).cost
    assert_equal 0.0001, usage(40, 0).cost
  end
end
