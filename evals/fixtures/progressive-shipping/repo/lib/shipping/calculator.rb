module Shipping
  class Calculator
    def self.cost(order)
      c = 0
      case order[:carrier]
      when "postal"
        c = 500 + (order[:weight] * 120).round
        c = c + 300 if order[:zone] == "remote"
        if order[:express] then c = c * 2 end
      when "courier"
        if order[:weight] > 30
          raise ArgumentError, "courier takes up to 30 kg"
        end
        c = 900 + (order[:weight] * 80).round
        c += order[:zone] == "remote" ? 700 : (order[:zone] == "regional" ? 200 : 0)
        c = c + 1500 if order[:express]
      when "pickup"
        c = 0
      else
        raise ArgumentError, "unknown carrier #{order[:carrier]}"
      end
      c
    end
  end
end
