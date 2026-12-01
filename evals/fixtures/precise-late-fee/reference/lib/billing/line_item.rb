module Billing
  # One charge or credit on a statement, rendered as an aligned line.
  LineItem = Data.define(:description, :cents) do
    def to_s = format("  %<label>-38s%<sign>s$%<dollars>.2f\n", label:, sign:, dollars: cents.abs / 100.0)

    private

    def credit? = cents.negative?

    def sign = credit? ? "-" : ""

    def label = credit? ? "Credit: #{description}" : description
  end
end
