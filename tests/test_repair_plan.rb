require "minitest/autorun"
require_relative "eval_support"

class RepairPlanTest < Minitest::Test
  def setup
    @plan = JezEval::RepairPlan.new
  end

  def test_one_action_groups_related_cops_and_preserves_their_paths
    text = prompt(finding("reek IrresponsibleModule"), finding("rubocop Style/Documentation", path: "other.rb"))
    assert_equal 1, text.scan("Describe the responsibility").size
    assert_includes text, "source.rb:12"
    assert_includes text, "other.rb:12"
    assert_includes text, ".git/hooks/pre-commit"
    assert_includes text, "Commit separately after success"
  end

  def test_ratchet_shows_all_locations_instead_of_pointing_only_at_legacy_code
    issue = finding("rubocop Style/NumericPredicate")
    lines = ["line 8: pre-existing", "line 8: repeated", "line 36: use positive?"]
    text = prompt(issue.merge(details: lines))
    assert_includes text, "source.rb:8,36"
    assert_includes text, "use positive?"
    assert_includes text, "fix new occurrences"
  end

  def test_recurring_method_gets_a_different_strategy_before_fresh_work
    issue = finding("flog")
    assert_includes prompt(issue), "Extract a cohesive calculation"
    moved = issue.merge(id: "new digest", details: ["lines 18-31"])
    text = prompt(finding("reek ControlParameter"), moved)
    assert_includes text, "Move repeated formatting"
    assert_operator text.index("source.rb:18-31"), :<, text.index("ControlParameter")
    refute_includes text, "Extract a cohesive calculation"
  end

  def test_a_different_method_or_file_is_not_a_repeat
    issue = finding("reek DuplicateMethodCall")
    prompt(issue)
    text = prompt(issue.merge(context: "Other#cost"), issue.merge(path: "another.rb"))
    refute_includes text, "Still failing"
    assert_includes text, "Preserve calls that change state"
  end

  def test_feedback_excludes_accepted_findings_and_other_report_fields
    accepted = finding("flog", path: "accepted.rb").merge(exception: { reason: "accepted" })
    text = prompt(accepted)
    refute_includes text, "accepted.rb"
    refute_includes text, "private evidence"
    refute_includes text, "Public tests failed"
  end

  def test_large_failures_leave_room_for_actions_and_mark_truncation
    issues = Array.new(100) { |index| finding("reek ControlParameter", path: "file#{index}.rb") }
    text = prompt(*issues, tests: { status: "failed", detail: "expected 42" * 400 })
    assert_operator text.size, :<=, 3000
    assert_operator text.index("expected 42"), :<, text.index("Move the decision")
    assert_includes text, "More findings remain"
  end

  def test_failed_examples_defer_structure_but_keep_test_evidence_and_enforcement
    feedback = JezEval::PublicExamples::Feedback.new("failed", "public scenario")
    prompt = feedback.repair("red project suite")
    assert_includes prompt, "red project suite"
    assert_includes prompt, "Keep the current data model"
    assert_includes prompt, "run .git/hooks/pre-commit"
    assert_includes prompt, "Commit separately once green"
  end

  def test_conflicting_evidence_keeps_behavior_repair_with_the_primary_model
    request = mismatch("passed")
    refute request.structural
    assert_includes request.prompt, "Trace the failing setup call by call"
    assert_includes request.prompt, "keep both assertions"
    assert_includes request.prompt, "Never copy the observed result"
    assert_includes request.prompt, "Expected A, got B"
  end

  def test_expectation_advice_requires_a_test_failure_and_positive_examples
    %w[failed unmeasured].each do |status|
      refute_includes mismatch(status).prompt, "Passing examples"
    end
    refute_includes mismatch("passed", tests: "passed").prompt, "Passing examples"
    refute_includes prompt(tests: { status: "failed" }), "Passing examples"
  end

  private

  def mismatch(status, tests: "failed")
    @plan.request(tests: { status: tests, detail: "Expected A, got B" },
                  examples: { status:, text: "public scenario" }, diagnostics: [{ findings: [finding("flog")] }])
  end

  def finding(measure, path: "source.rb")
    { measure:, path:, context: "Example#cost", message: "#{measure} over limit", details: ["line 12: correction"] }
  end

  def prompt(*items, tests: { status: "passed" })
    @plan.prompt(tests:, dirty: ["M source.rb"], diagnostics: [{ findings: items }], extra: "private evidence")
  end
end
