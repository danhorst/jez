module Shipping
  # What a carrier needs to know about an order, translated from the order hash at the boundary.
  Parcel = Data.define(:weight, :zone, :express) do
    def self.from(order) = new(weight: order[:weight], zone: order[:zone], express: order[:express] ? true : false)

    def express? = express

    # A charge for each kilogram, rounded to the cent.
    def per_kilogram(cents) = (weight * cents).round

    # The parcel itself, or ArgumentError when it is heavier than the carrier takes.
    def within(kilograms, carrier)
      raise ArgumentError, "#{carrier} takes up to #{kilograms} kg" if weight > kilograms

      self
    end
  end
end
