module Shipping
  module Rates
    # Courier service up to 30 kg: a base and a rate per kilogram, a zone surcharge, and a flat express fee.
    class Courier
      ZONE_SURCHARGES = { "regional" => 200, "remote" => 700 }.freeze

      def initialize(parcel)
        @parcel = parcel.within(30, "courier")
      end

      def cost = 900 + @parcel.per_kilogram(80) + ZONE_SURCHARGES.fetch(@parcel.zone, 0) + express_fee

      private

      def express_fee = @parcel.express? ? 1500 : 0
    end
  end
end
