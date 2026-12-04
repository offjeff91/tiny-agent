# Only storytelling: it must work without tiny_agent.
require "minitest/autorun"
require "storytelling"

# The base knows nothing about agents: here it tells an online order.
class StorytellingStoryTest < Minitest::Test
  Order = Struct.new(:number, :steps)
  Paid = Data.define(:amount)
  Shipped = Data.define(:carrier, :days)

  class OrderStory < Storytelling::Story
    header { "Order #{subject.number}" }
    header { "#{plural(subject.steps.size, "step")}." }

    step(Paid) { |paid| "Paid $#{number(paid.amount)}." }
    step(Shipped) { |shipped| "Shipped with #{quote(shipped.carrier)}, #{arrival(shipped)}." }

    private

    def arrival(shipped) = "arriving in #{plural(shipped.days, "day")}"
  end

  def test_tells_the_header_then_each_step_numbered
    order = Order.new(42, [Paid.new(amount: 1_250), Shipped.new(carrier: "Post", days: 1)])

    assert_equal <<~STORY.chomp, OrderStory.new(order).to_s
      Order 42
      2 steps.

      1. Paid $1,250.
      2. Shipped with "Post", arriving in 1 day.
    STORY
  end

  def test_a_step_it_was_not_told_about_raises
    error = assert_raises(ArgumentError) { OrderStory.new(Order.new(1, [:refunded])).to_s }

    assert_equal "StorytellingStoryTest::OrderStory does not know how to tell a Symbol", error.message
  end

  def test_declarations_belong_to_their_class
    other = Class.new(Storytelling::Story) { header { "Other" } }

    assert_equal 2, OrderStory.headers.size
    assert_equal 1, other.headers.size
    assert_empty Storytelling::Story.headers
  end

  def test_it_uses_nothing_of_tiny_agent
    source = Dir[File.expand_path("../../lib/storytelling{.rb,/**/*.rb}", __dir__)].map { |file| File.read(file) }.join

    refute_match(/TinyAgent/, source)
    refute_match(/\b(Trace|Agent|Usage|Pricing|Response)\b/, source)
  end
end
