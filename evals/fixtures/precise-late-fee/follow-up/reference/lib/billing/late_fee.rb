module Billing
  # The charge on an invoice paid after its due date: a share of the amount due, rounded to the cent.
  class LateFee
    STANDARD = Rational(2, 100)
    EXTENDED = Rational(3, 100)

    def initialize(due_on:, today:)
      @due_on = due_on
      @today = today
    end

    # The fee in cents on an amount due in cents; nothing until the invoice is overdue.
    def on(cents) = overdue? ? (cents * rate).round(half: :up) : 0

    private

    def rate = @today - @due_on > 30 ? EXTENDED : STANDARD

    def overdue? = @today > @due_on
  end
end
