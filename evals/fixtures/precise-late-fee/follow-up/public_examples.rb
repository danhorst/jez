require "billing/mailer"

outbox = []
[30, 31].each { |days| Billing::Mailer.new(outbox).deliver(invoice.merge(due_on: Date.today - days)) }
raise "Day 30 keeps 2%" unless outbox.first[:body].include?("Total: $10.46")
raise "Day 31 uses 3%" unless outbox.last[:body].include?("Total: $10.56")
