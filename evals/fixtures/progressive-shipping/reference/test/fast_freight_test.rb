require "minitest/autorun"
require "shipping/calculator"

class FastFreightTest < Minitest::Test
  def test_express_adds_a_quarter_rounding_half_up
    assert_equal 1688, Shipping::Calculator.cost(carrier: "fastfreight", weight: 3, zone: "local", express: true)
  end

  def test_refuses_orders_over_one_hundred_kilograms
    assert_raises(ArgumentError) { Shipping::Calculator.cost(carrier: "fastfreight", weight: 101, zone: "local") }
  end
end
