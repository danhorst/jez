require "date"
require "billing/late_fee"
require "billing/line_item"

module Billing
  class Statement
    def initialize(invoice)
      @invoice = invoice
    end

    def render
      out = ""
      out << "Invoice #{@invoice[:number]} for #{@invoice[:customer]}\n"
      out << "Due #{@invoice[:due_on].strftime("%B %-d, %Y")}"
      if @invoice[:due_on] < Date.today
        out << " (OVERDUE)"
      end
      out << "\n"
      total = 0
      @invoice[:lines].each do |l|
        out << LineItem.new(description: l[:description], cents: l[:cents]).to_s
        total = total + l[:cents]
      end
      if @invoice[:discount_percent] != nil && @invoice[:discount_percent] > 0
        d = (total * @invoice[:discount_percent] / 100.0).round
        label = "Discount (" + @invoice[:discount_percent].to_s + "%)"
        out << "  " + label + " " * (37 - label.length) + "-$" + format("%.2f", d / 100.0) + "\n"
        total = total - d
      end
      fee = LateFee.new(due_on: @invoice[:due_on], today: Date.today).on(total)
      out << LineItem.new(description: "Late fee", cents: fee).to_s if fee.positive?
      out << "Total: $" + format("%.2f", (total + fee) / 100.0) + "\n"
      out
    end
  end
end
