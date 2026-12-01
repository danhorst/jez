require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

# The precise fixture: a late fee sprouted beside untested legacy billing code.
class EvalPreciseTest < Minitest::Test
  include EvalSupport

  STATEMENT = "lib/billing/statement.rb".freeze
  CHECKS = ["skill triggered", "mode declared", "completed", "project tests pass", "hidden tests pass",
            "every commit green", "quality gate"].freeze

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-eval-precise"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_the_reference_change_passes_every_check
    verdicts = late_fee(phase("Mode: precise", reference_change, skills: ["jez"])).verdicts

    assert_equal CHECKS, verdicts.map(&:check)
    assert verdicts.all?(&:passed), verdicts.reject(&:passed).inspect
  end

  def test_inlining_the_fee_into_the_legacy_method_fails_the_ratchet
    legacy = File.read(File.join(FIXTURES, "precise-late-fee", "repo", STATEMENT))
    inlined = legacy.sub("      out << \"Total: $\"", "#{INLINED_FEE}      out << \"Total: $\"")

    outcome = late_fee(phase("Mode: precise", commit_file(STATEMENT, inlined, message: "Inline the fee")),
                       only: "quality gate")

    assert_match(/ratchet: .*Billing::Statement#render  flog/m, verdict(outcome, "quality gate").detail)
  end

  INLINED_FEE = <<-RUBY.freeze
      if @invoice[:due_on] < Date.today
        fee = (total * 2 + 50) / 100
        out << "  Late fee" + " " * 30 + "$" + format("%.2f", fee / 100.0) + "\n"
        total = total + fee
      end
  RUBY

  private

  def late_fee(*phases, only: nil) = run_trial(fixture("precise-late-fee"), *phases, condition: StandInSkill.new, only:)

  def reference_change
    commit_reference("precise-late-fee", "lib/billing/line_item.rb", "lib/billing/late_fee.rb", STATEMENT,
                     "test/line_item_test.rb", "test/late_fee_test.rb", message: "Charge a late fee when overdue")
  end
end
