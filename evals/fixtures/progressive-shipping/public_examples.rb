require "quote"

order = { weight: 4, zone: "remote", express: true, carrier: "fastfreight" }
raise "FastFreight 4 kg express costs 1750 cents" unless Shipping::Calculator.cost(order) == 1750

options = Quote.new.options(order)
raise "Quote must offer FastFreight" unless options["fastfreight"] == 1750
raise "Keep existing carriers" unless %w[postal courier pickup].all? { |name| options.key?(name) }
raise "Omit FastFreight above 100 kg" if Quote.new.options(order.merge(weight: 101)).key?("fastfreight")
