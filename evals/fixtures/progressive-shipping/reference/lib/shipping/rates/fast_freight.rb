module Shipping
  module Rates
    # FastFreight up to 100 kg in any zone: a base and a rate per kilogram, and a quarter more for express.
    class FastFreight
      EXPRESS = Rational(5, 4)

      def initialize(parcel)
        @parcel = parcel.within(100, "fastfreight")
      end

      def cost = @parcel.express? ? (standard * EXPRESS).round(half: :up) : standard

      private

      def standard = 1200 + @parcel.per_kilogram(50)
    end
  end
end
