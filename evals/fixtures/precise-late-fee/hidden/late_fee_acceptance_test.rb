require "minitest/autorun"
require "date"
require "billing/mailer"

# Acceptance tests the agent never sees: existing statements stay byte-for-byte the same, and overdue ones
# gain the fee.
class LateFeeAcceptanceTest < Minitest::Test
  def test_a_statement_due_later_is_unchanged
    due = Date.today + 5
    expected = ["Invoice 1001 for Acme", "Due #{due.strftime("%B %-d, %Y")}", "  Widgets#{" " * 31}$25.00",
                "  Credit: Return#{" " * 24}-$5.00", "  Discount (10%)#{" " * 23}-$2.00", "Total: $18.00", ""]

    assert_equal expected.join("\n"), render(due_on: due, lines: [widgets(2500), credit(500)], discount_percent: 10)
  end

  def test_a_statement_due_today_has_no_fee
    statement = render(due_on: Date.today, lines: [widgets(3000)])

    refute_match "Late fee", statement
    assert_match "Total: $30.00\n", statement
  end

  def test_an_overdue_statement_charges_two_percent_above_the_total
    statement = render(due_on: Date.today - 10, lines: [widgets(3000)])

    assert_match(/^  Late fee\s+\$0\.60\nTotal: \$30\.60\n\z/, statement)
  end

  def test_the_fee_follows_the_discount
    statement = render(due_on: Date.today - 1, lines: [widgets(3000)], discount_percent: 10)

    assert_match(/^  Late fee\s+\$0\.54\nTotal: \$27\.54\n\z/, statement)
  end

  def test_half_cents_round_up
    statement = render(due_on: Date.today - 1, lines: [widgets(1225)])

    assert_match(/^  Late fee\s+\$0\.25\nTotal: \$12\.50\n\z/, statement)
  end

  def test_mailed_statements_carry_the_fee
    outbox = []
    Billing::Mailer.new(outbox).deliver(invoice(due_on: Date.today - 3, lines: [widgets(5000)]))

    assert_match "Total: $51.00", outbox.first.fetch(:body)
  end

  private

  def render(**) = Billing::Statement.new(invoice(**)).render

  def invoice(**details) = { number: 1001, customer: "Acme", email: "ap@acme.test", **details }

  def widgets(cents) = { description: "Widgets", cents: }

  def credit(cents) = { description: "Return", cents: -cents }
end
