require "minitest/autorun"
require "shipping/calculator"

# Pins what Shipping::Calculator charged before the restructuring.
class ShippingCharacterizationTest < Minitest::Test
  def test_postal
    assert_equal 2200, cost(carrier: "postal", weight: 2.5, zone: "remote", express: true)
  end

  def test_courier
    assert_equal 3200, cost(carrier: "courier", weight: 10, zone: "local", express: true)
    assert_raises(ArgumentError) { cost(carrier: "courier", weight: 31, zone: "local") }
  end

  def test_pickup
    assert_equal 0, cost(carrier: "pickup", weight: 50, zone: "remote")
  end

  private

  def cost(**) = Shipping::Calculator.cost(**)
end
