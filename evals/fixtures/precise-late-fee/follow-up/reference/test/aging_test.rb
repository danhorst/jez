require "minitest/autorun"
require "date"
require "billing/late_fee"

# The original and extended rates meet at the end of day thirty.
class AgingTest < Minitest::Test
  def test_the_rate_changes_after_thirty_days
    due = Date.new(2026, 3, 1)
    assert_equal 25, Billing::LateFee.new(due_on: due, today: due + 30).on(1250)
    assert_equal 38, Billing::LateFee.new(due_on: due, today: due + 31).on(1250)
  end
end
