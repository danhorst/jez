require "billing/statement"

invoice = { number: 5, customer: "Rae", due_on: Date.today - 1, discount_percent: 50,
            lines: [{ description: "Book", cents: 2050 }] }
lines = Billing::Statement.new(invoice).render.lines.map(&:strip)
raise "2% of 1025 cents rounds to 21" unless lines[-2].match?(/Late fee\s+\$0\.21$/)
raise "Total includes the fee" unless lines.last == "Total: $10.46"

today = Billing::Statement.new(invoice.merge(due_on: Date.today)).render
raise "No fee today" if today.include?("Late fee")
