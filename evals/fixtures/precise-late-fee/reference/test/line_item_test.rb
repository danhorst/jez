require "minitest/autorun"
require "billing/line_item"

class LineItemTest < Minitest::Test
  def test_a_charge_aligns_its_amount
    assert_equal "  Widgets#{padding(31)}$25.00\n", line(description: "Widgets", cents: 2500)
  end

  def test_a_credit_is_labeled_and_negative
    assert_equal "  Credit: Return#{padding(24)}-$5.00\n", line(description: "Return", cents: -500)
  end

  private

  def line(**) = Billing::LineItem.new(**).to_s

  def padding(width) = " " * width
end
