require "shipping/calculator"
require "shipping/carriers"

# The shipping choices offered for an order.
class Quote
  # Every carrier that can take the order, with its cost in cents.
  def options(order)
    Shipping::Carriers.names.each_with_object({}) do |carrier, result|
      result[carrier] = Shipping::Calculator.cost(order.merge(carrier:))
    rescue ArgumentError
      next
    end
  end
end
