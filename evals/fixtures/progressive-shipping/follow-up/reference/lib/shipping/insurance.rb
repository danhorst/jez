module Shipping
  # The optional premium, separate from delivery and express pricing.
  module Insurance
    TERMS = { "courier" => [2, 100], "fastfreight" => [1, 50] }.freeze

    def self.cost(carrier, value)
      terms = TERMS[carrier]
      return 0 unless terms
      raise ArgumentError, "declared value must not be negative" if value.negative?
      return 0 if value.zero?

      percent, minimum = terms
      [((value * percent) + 50) / 100, minimum].max
    end
  end
end
