module Shipping
  module Rates
    # Postal service: a base and a rate per kilogram, a remote surcharge, and double for express.
    class Postal
      def initialize(parcel)
        @parcel = parcel
      end

      def cost = @parcel.express? ? standard * 2 : standard

      private

      def standard = 500 + @parcel.per_kilogram(120) + (@parcel.zone == "remote" ? 300 : 0)
    end
  end
end
