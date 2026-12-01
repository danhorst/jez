require "shipping/rates/postal"
require "shipping/rates/courier"
require "shipping/rates/pickup"
require "shipping/rates/fast_freight"

module Shipping
  # Each carrier's name and the rate that prices a parcel for it; a new carrier is one more entry here.
  module Carriers
    RATES = {
      "postal" => Rates::Postal,
      "courier" => Rates::Courier,
      "pickup" => Rates::Pickup,
      "fastfreight" => Rates::FastFreight
    }.freeze

    def self.names = RATES.keys

    def self.rate(name) = RATES.fetch(name) { raise ArgumentError, "unknown carrier #{name}" }
  end
end
