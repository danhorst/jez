require "shipping/calculator"

class Quote
  CARRIERS = %w[postal courier pickup]

  # Every carrier that can take the order, with its cost in cents.
  def options(order)
    result = {}
    CARRIERS.each do |carrier|
      begin
        result[carrier] = Shipping::Calculator.cost(order.merge(carrier: carrier))
      rescue ArgumentError
        next
      end
    end
    result
  end
end
