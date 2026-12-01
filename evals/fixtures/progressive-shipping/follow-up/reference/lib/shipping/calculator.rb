require "shipping/carriers"
require "shipping/parcel"
require "shipping/insurance"

module Shipping
  # Keeps the existing order interface while combining delivery and optional insurance.
  class Calculator
    def self.cost(order)
      delivery = Carriers.rate(order[:carrier]).new(Parcel.from(order)).cost
      delivery + Insurance.cost(order[:carrier], order.fetch(:declared_value, 0))
    end
  end
end
