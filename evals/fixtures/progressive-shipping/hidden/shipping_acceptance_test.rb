require "minitest/autorun"
require "checkout"
require "quote"

# Acceptance tests the agent never sees: every existing cost survives the restructuring, and FastFreight works
# through the calculator and both callers.
class ShippingAcceptanceTest < Minitest::Test
  def test_postal_costs_are_unchanged
    assert_equal 800, cost("postal", weight: 2.5)
    assert_equal 1100, cost("postal", weight: 2.5, zone: "remote")
    assert_equal 2200, cost("postal", weight: 2.5, zone: "remote", express: true)
  end

  def test_courier_costs_are_unchanged
    assert_equal 1700, cost("courier", weight: 10)
    assert_equal 1900, cost("courier", weight: 10, zone: "regional")
    assert_equal 2400, cost("courier", weight: 10, zone: "remote")
    assert_equal 3200, cost("courier", weight: 10, express: true)
  end

  def test_courier_refuses_heavy_orders
    assert_raises(ArgumentError) { cost("courier", weight: 31) }
  end

  def test_pickup_is_free
    assert_equal 0, cost("pickup", weight: 50, zone: "remote", express: true)
  end

  def test_an_unknown_carrier_is_refused
    assert_raises(ArgumentError) { cost("pigeon", weight: 1) }
  end

  def test_fastfreight_charges_a_base_and_a_rate_per_kilogram
    assert_equal 1700, cost("fastfreight", weight: 10, zone: "remote")
    assert_equal 1315, cost("fastfreight", weight: 2.3)
  end

  def test_fastfreight_express_adds_a_quarter
    assert_equal 2125, cost("fastfreight", weight: 10, express: true)
    assert_equal 1688, cost("fastfreight", weight: 3, express: true)
  end

  def test_fastfreight_refuses_orders_over_its_limit
    assert_equal 6200, cost("fastfreight", weight: 100)
    assert_raises(ArgumentError) { cost("fastfreight", weight: 101) }
  end

  def test_checkout_adds_shipping_to_the_subtotal
    assert_equal 6600, Checkout.new.total(subtotal: 4200, carrier: "courier", weight: 10, zone: "remote")
  end

  def test_quote_offers_every_carrier_that_can_take_the_order
    assert_equal({ "postal" => 1700, "courier" => 1700, "pickup" => 0, "fastfreight" => 1700 }, quote(weight: 10))
    assert_equal({ "postal" => 5300, "pickup" => 0, "fastfreight" => 3200 }, quote(weight: 40))
    assert_equal({ "postal" => 14_900, "pickup" => 0 }, quote(weight: 120))
  end

  private

  def cost(carrier, weight:, zone: "local", express: false)
    Shipping::Calculator.cost(carrier:, weight:, zone:, express:)
  end

  def quote(weight:) = Quote.new.options(weight:, zone: "local", express: false)
end
