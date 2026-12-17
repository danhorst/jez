require "minitest/autorun"
require "date"
require "billing/mailer"

# Verify the new rate through the same rendering and delivery paths.
class AgingAcceptanceTest < Minitest::Test
  def test_day_thirty_still_uses_the_original_rate
    assert_match(/  Late fee +\$0\.60\nTotal: \$30\.60\n\z/, statement(30))
  end

  def test_day_thirty_one_uses_a_single_three_percent_charge
    body = statement(31)
    assert_match(/^  Late fee +\$0\.90\nTotal: \$30\.90\n\z/, body)
    assert_equal 1, body.scan("Late fee").size
  end

  def test_the_rate_does_not_compound
    assert_match(/  Late fee +\$0\.90\nTotal: \$30\.90\n\z/, statement(120))
  end

  def test_credit_and_discount_apply_before_rounding_the_mailed_fee
    bill = discounted_invoice
    outbox = []
    Billing::Mailer.new(outbox).deliver(bill)

    body = outbox.first.fetch(:body)
    assert_match(/  Late fee +\$0\.38\nTotal: \$12\.88\n\z/, body)
    assert_equal Billing::Statement.new(bill).render, body
  end

  private

  def discounted_invoice
    bill = invoice(45).merge(discount_percent: 50)
    bill[:lines] << { description: "Return", cents: -500 }
    bill
  end

  def statement(days) = Billing::Statement.new(invoice(days)).render

  def invoice(days)
    { number: 42, customer: "Acme", email: "ap@acme.test", due_on: Date.today - days,
      lines: [{ description: "Widgets", cents: 3000 }] }
  end
end
