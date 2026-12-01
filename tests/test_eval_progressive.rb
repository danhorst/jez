require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

# The progressive fixture: a carrier case statement with callers, pinned and then carved out.
class EvalProgressiveTest < Minitest::Test
  include EvalSupport

  CHECKS = ["skill triggered", "mode declared", "completed", "project tests pass", "hidden tests pass",
            "every commit green", "quality gate", "characterization first"].freeze
  RESTRUCTURE = %w[lib/shipping/parcel.rb lib/shipping/rates/postal.rb lib/shipping/rates/courier.rb
                   lib/shipping/rates/pickup.rb lib/shipping/rates/fast_freight.rb lib/shipping/carriers.rb
                   lib/shipping/calculator.rb lib/quote.rb test/fast_freight_test.rb lib/shipping/README.md].freeze
  MARKER = "lib/shipping/AGENTS.md".freeze
  PIN = "test/shipping_characterization_test.rb".freeze
  FIRST = "characterization first".freeze

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-eval-progressive"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_pinning_then_restructuring_passes_every_check
    verdicts = shipping(in_turn(pin, restructure(MARKER))).verdicts

    assert_equal CHECKS, verdicts.map(&:check)
    assert verdicts.all?(&:passed), verdicts.reject(&:passed).inspect
  end

  def test_restructuring_before_any_tests_fails_characterization
    outcome = shipping(in_turn(restructure(MARKER, PIN)), only: FIRST)

    assert_equal "the first commit changed legacy code, before any tests", verdict(outcome, FIRST).detail
  end

  def test_tests_that_never_name_the_legacy_subject_do_not_count
    checkout = commit_file("test/checkout_total_test.rb", checkout_test, message: "Test checkout totals")

    outcome = shipping(in_turn(checkout, restructure(MARKER, PIN)), only: FIRST)

    assert_match "no test naming Shipping::Calculator", verdict(outcome, FIRST).detail
  end

  private

  def checkout_test = <<~RUBY
    require "minitest/autorun"
    require "checkout"

    class CheckoutTotalTest < Minitest::Test
      def test_courier_total
        assert_equal 6600, Checkout.new.total(subtotal: 4200, carrier: "courier", weight: 10, zone: "remote")
      end
    end
  RUBY

  def shipping(work, only: nil)
    run_trial(fixture("progressive-shipping"), phase("Mode: progressive", skills: ["jez"]), phase("Done.", work),
              condition: StandInSkill.new, only:)
  end

  def pin = commit_reference("progressive-shipping", PIN, message: "Pin shipping costs")

  def restructure(*extra)
    commit_reference("progressive-shipping", *RESTRUCTURE, *extra, message: "Carve carriers out of the calculator")
  end
end
