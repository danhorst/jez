require "shipping/calculator"

class Checkout
  def total(order)
    order[:subtotal] + Shipping::Calculator.cost(order)
  end
end
