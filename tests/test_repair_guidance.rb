require "minitest/autorun"
require_relative "eval_support"
require_relative "../lib/jez/verification/result"

class RepairGuidanceTest < Minitest::Test
  def setup
    @plan = JezEval::RepairPlan.new
    @finding = { path: "test/order_test.rb", context: "(file)", measure: "rubocop Metrics/MethodLength",
                 message: "too long", details: ["line 21: method length"] }
  end

  def test_hook_and_repair_both_trace_failures_before_structural_edits
    data = report("failed", @finding)
    [render(data), @plan.prompt(**data)].each do |text|
      assert_operator text.index("state before"), :<, text.index("setup helper")
      assert_includes text, "first divergence"
      assert_includes text, "restage"
    end
    refute_includes data.to_json, "setup helper"
  end

  def test_passing_and_advisory_checks_do_not_request_required_repairs
    data = report("passed", @finding)
    refute_includes render(data.merge(required: false, exit_code: 0)), "setup helper"
    refute_includes render(data.merge(exit_code: 2)), "setup helper"
    accepted = report("failed", @finding.merge(exception: true))
    refute_includes render(accepted), "setup helper"
  end

  def test_test_complexity_gets_a_distinct_second_strategy
    data = report("passed", @finding)
    assert_includes @plan.prompt(**data), "setup helper"
    retry_text = @plan.prompt(**data)
    assert_includes retry_text, "Split independent scenarios"
    refute_includes retry_text, "state before"
  end

  def test_example_only_failures_also_require_independent_predictions
    examples = { status: "failed", text: "operation returned the wrong value" }
    text = @plan.prompt(**report("passed", @finding), examples:)
    assert_includes text, "predicted result"
    refute_includes text, "Public tests failed"
    refute_includes text, "setup helper"
  end

  def test_failed_examples_preserve_trace_and_recheck_even_with_long_failures
    examples = { status: "failed", text: "x" * 650 }
    data = report("failed", @finding)
    text = @plan.prompt(**data, examples:, hint: JezEval::RepairPlan::EMPTY_COMMAND)
    assert_includes text, "first divergence"
    assert_includes text, "restage"
    assert_includes text, "Commit separately once green"
    refute_includes text, "order_test.rb"
    assert_operator text.size, :<=, 3000
  end

  private

  def report(status, finding)
    { diagnostics: [{ gate: "strict", status: "findings", findings: [finding] }],
      tests: { status:, detail: "y" * 650 }, required: true, exit_code: 1 }
  end

  def render(data) = Jez::Verification::Report.new(data).to_s
end
