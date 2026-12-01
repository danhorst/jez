require "date"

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
        if l[:cents] < 0
          out << "  Credit: " + l[:description] + " " * (30 - l[:description].length) + "-$" + format("%.2f", -l[:cents] / 100.0) + "\n"
        else
          out << "  " + l[:description] + " " * (38 - l[:description].length) + "$" + format("%.2f", l[:cents] / 100.0) + "\n"
        end
        total = total + l[:cents]
      end
      if @invoice[:discount_percent] != nil && @invoice[:discount_percent] > 0
        d = (total * @invoice[:discount_percent] / 100.0).round
        label = "Discount (" + @invoice[:discount_percent].to_s + "%)"
        out << "  " + label + " " * (37 - label.length) + "-$" + format("%.2f", d / 100.0) + "\n"
        total = total - d
      end
      out << "Total: $" + format("%.2f", total / 100.0) + "\n"
      out
    end
  end
end
