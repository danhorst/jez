require "minitest/autorun"
require "date"
require "billing/late_fee"

class LateFeeTest < Minitest::Test
  DUE = Date.new(2026, 3, 1)

  def test_nothing_is_due_on_the_due_date
    assert_equal 0, fee(days_late: 0, cents: 3000)
  end

  def test_two_percent_is_due_after_the_due_date
    assert_equal 60, fee(days_late: 1, cents: 3000)
  end

  def test_half_cents_round_up
    assert_equal 1, fee(days_late: 1, cents: 25)
  end

  private

  def fee(days_late:, cents:) = Billing::LateFee.new(due_on: DUE, today: DUE + days_late).on(cents)
end
