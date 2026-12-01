require "billing/statement"

module Billing
  class Mailer
    def initialize(outbox)
      @outbox = outbox
    end

    def subject(invoice)
      "Invoice #{invoice[:number]} from Northwind Supply"
    end

    def deliver(invoice)
      @outbox << { to: invoice[:email], subject: subject(invoice), body: Statement.new(invoice).render }
    end
  end
end
