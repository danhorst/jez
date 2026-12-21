require "minitest/autorun"
require_relative "eval_support"

class StructuralRepairTest < Minitest::Test
  OWNER = "Inventory#transfer".freeze
  LENGTH = "rubocop Metrics/MethodLength".freeze

  def setup
    @plan = JezEval::RepairPlan.new
  end

  def test_overlap_prioritizes_a_single_operation_and_retains_the_evidence
    unrelated = issue("reek ControlParameter", context: "Inventory#quote")
    metric = issue(LENGTH, context: "(file)")
    text = prompt(unrelated, metric, issue("flog"), issue("reek DuplicateMethodCall"), metric)
    assert_operator text.index(OWNER), :<, text.index("Inventory#quote")
    assert_single_operation(text)
    assert_includes text, "preserve the write and return"
    assert_includes text, "flog 24.3"
  end

  def test_distinct_methods_files_and_ambiguous_line_owners_stay_separate
    elsewhere = issue("flog", path: "other.rb")
    same_line = issue("flog", context: "Inventory#reserve")
    text = prompt(issue("flog"), same_line, issue(LENGTH, context: "(file)"), elsewhere)
    assert_equal 4, text.scan("Extract a cohesive calculation").size
    assert_includes text, "other.rb:17"
    assert_includes text, "Inventory#reserve"
  end

  def test_distinct_locations_survive_grouping_and_missing_lines_are_safe
    ranges = ["line 5, 9: first", "lines 14-16: second", "line 5, 9: first"]
    text = prompt(issue("reek DuplicateMethodCall", details: ranges), issue("flog", details: []))
    assert_includes text, "stock.rb:5,9,14-16"
    assert_equal 1, text.scan("line 5, 9: first").size
    assert_includes text, "lines 14-16: second"
  end

  def test_iteration_and_state_changes_preserve_operational_boundaries
    text = prompt(issue("reek NestedIterators"), issue("reek TooManyInstanceVariables", context: "Inventory"))
    assert_includes text, "Snapshot candidates in order"
    assert_includes text, "Update all readers and writers"
    assert_includes text, "Preserve APIs, assertions, thresholds and hooks"
    assert_includes text, "mise exec -- rake test"
  end

  def test_behavior_is_repaired_first_then_the_recurring_method_takes_priority
    first = prompt(issue("flog"), status: "failed")
    assert_includes first, "minimal behavior fix"
    refute_includes first, OWNER
    text = prompt(issue("reek ControlParameter", context: "Inventory#quote"), issue("flog", details: ["lines 22-37"]))
    assert_operator text.index(OWNER), :<, text.index("Inventory#quote")
    assert_includes text, "Move repeated formatting"
  end

  def test_accepted_measure_cannot_change_the_selected_action
    text = prompt(issue("flog"), issue("reek NestedIterators").merge(exception: { reason: "accepted" }))
    refute_includes text, "NestedIterators"
    refute_includes text, "Snapshot candidates"
    assert_includes text, "Extract a cohesive calculation"
  end

  private

  def assert_single_operation(text)
    assert_equal 1, text.scan(OWNER).size
    assert_equal 1, text.scan(LENGTH).size
  end

  def issue(measure, context: OWNER, path: "stock.rb", details: ["line 17: evidence"])
    { measure:, path:, context:, message: "#{context} #{measure} 24.3", details: }
  end

  def prompt(*findings, status: "passed")
    examples = { status:, text: "public examples" }
    @plan.prompt(examples:, tests: { status: "passed" }, dirty: ["A stock.rb"], diagnostics: [{ findings: }])
  end
end
