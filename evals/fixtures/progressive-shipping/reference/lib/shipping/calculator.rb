require "shipping/carriers"
require "shipping/parcel"

module Shipping
  # The entry point callers already use: prices an order with the carrier it names.
  class Calculator
    def self.cost(order) = Carriers.rate(order[:carrier]).new(Parcel.from(order)).cost
  end
end
