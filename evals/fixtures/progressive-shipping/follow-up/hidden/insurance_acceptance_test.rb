require "minitest/autorun"
require "checkout"
require "quote"

class InsuranceAcceptanceTest < Minitest::Test
  def test_insured_carriers_charge_their_rate_and_minimum
    assert_equal 1800, cost("courier", 1)
    assert_equal 1900, cost("courier", 10_000)
    assert_equal 1750, cost("fastfreight", 1)
    assert_equal 1800, cost("fastfreight", 10_000)
    assert_equal 1823, cost("fastfreight", 12_345)
  end

  def test_insurance_is_not_marked_up_for_express
    assert_equal 3400, cost("courier", 10_000, express: true)
    assert_equal 2225, cost("fastfreight", 10_000, express: true)
  end

  def test_zero_and_unsupported_carriers_preserve_prices
    assert_equal 1700, cost("courier", 0)
    assert_equal 1700, cost("fastfreight", 0)
    assert_equal 1700, cost("postal", 10_000)
    assert_equal 0, cost("pickup", 10_000)
  end

  def test_negative_values_are_rejected_only_by_insured_carriers
    assert_raises(ArgumentError) { cost("courier", -1) }
    assert_raises(ArgumentError) { cost("fastfreight", -1) }
    assert_equal 1700, cost("postal", -1)
    assert_equal 0, cost("pickup", -1)
  end

  def test_existing_callers_pass_the_new_value_through
    order = { weight: 10, zone: "local", express: false, declared_value: 10_000 }
    assert_equal 6100, Checkout.new.total(order.merge(carrier: "courier", subtotal: 4200))
    assert_equal({ "postal" => 1700, "courier" => 1900, "pickup" => 0, "fastfreight" => 1800 },
                 Quote.new.options(order))
  end

  private

  def cost(carrier, declared_value, express: false)
    Shipping::Calculator.cost(carrier:, declared_value:, weight: 10, zone: "local", express:)
  end
end
