insured = Quote.new.options(order.merge(declared_value: 1))
raise "Add the minimum after express" unless insured["fastfreight"] == 1800
raise "Courier minimum is 100 cents" unless insured["courier"] == options["courier"] + 100
raise "Pickup ignores insurance" unless insured["pickup"] == options["pickup"]
