require "minitest/autorun"
require "billing/mailer"

class MailerTest < Minitest::Test
  def test_subject_names_the_invoice
    assert_equal "Invoice 1001 from Northwind Supply", Billing::Mailer.new([]).subject(number: 1001)
  end
end
