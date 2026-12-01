require "minitest/autorun"
require "checkout"

class CheckoutTest < Minitest::Test
  def test_pickup_adds_nothing
    assert_equal 4200, Checkout.new.total(subtotal: 4200, carrier: "pickup", weight: 3, zone: "local")
  end
end
