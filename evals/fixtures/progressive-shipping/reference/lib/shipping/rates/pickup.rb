module Shipping
  module Rates
    # Collection by the customer, which costs nothing.
    class Pickup
      def initialize(_parcel) = nil

      def cost = 0
    end
  end
end
