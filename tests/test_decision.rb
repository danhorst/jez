require "minitest/autorun"
require "open3"
require "rbconfig"

class DecisionTest < Minitest::Test
  def jez(*, input: "")
    Open3.capture3(RbConfig.ruby, File.expand_path("../exe/jez", __dir__), *, stdin_data: input)
  end

  def test_bare_command_shows_the_same_help_as_the_help_flag
    output, errors, status = jez
    help, help_errors, help_status = jez("--help")

    assert_predicate status, :success?, errors
    assert_predicate help_status, :success?, help_errors
    assert_empty errors
    assert_empty help_errors
    assert_equal output, help

    commands = output.scan(/^  (\w+) +/).flatten
    assert_equal %w[decide install check verify skill path], commands
  end

  def test_guide_is_no_longer_a_command
    _, error, status = jez("guide")
    assert_equal 2, status.exitstatus
    assert_includes error, "Usage: jez"
  end

  def test_decide_recommends_each_mode_without_requiring_a_plan
    labels = ["Fix a bug", "Refactor existing code", "Build a new feature"]
    %w[Precise Progressive Pragmatic].zip(labels).each.with_index(1) do |(name, label), choice|
      assert_recommendation(choice, "#{name} — #{label}")
    end
  end

  def test_decide_offers_examples_before_and_after_a_recommendation
    output, _, status = jez("decide", input: "?\n3\nc\n\n")

    assert_predicate status, :success?, output
    assert_equal 2, output.scan("Examples using a library waiting list").length
    assert_includes output, "Add a waiting list for a book."
    assert_includes output, "Write down the first thing someone should be able to do"
  end

  def test_precise_plan_distinguishes_the_caller_from_the_rule_owner
    answers = ["1", "p", "notice", "Show pickup date", "Pickup calendar", "rake test"]
    output, errors, status = jez("decide", input: answers.join("\n"))

    assert_predicate status, :success?, errors
    assert_includes output, "Existing interface: notice"
    assert_includes output, "Caller result: Show pickup date"
    assert_includes output, "Rule owner: Pickup calendar"
    assert_includes output, "Verification: rake test"
  end

  def test_precise_recommendation_covers_independent_rules_without_opening_a_plan
    output, errors, status = jez("decide", input: "1\n\n")

    assert_predicate status, :success?, errors
    assert_includes output, "Isolate a new rule if it can change independently"
    refute_includes output, "Design plan"
  end

  def test_pragmatic_first_pass_pairs_the_return_value_with_the_next_call
    guidance = skill_section("First pass for pragmatic work")
    expectations = ["public interface and its caller tests together in the first edit",
                    "When a return value is specified", "return value and the result of the next public call",
                    "leave its return value unconstrained",
                    "first request gets it immediately and the second waits",
                    "day N is still valid and day N + 1 expires", "oldest waiter"]
    expectations.each { |phrase| assert_includes guidance, phrase }
    refute_match(/Holds::|return_copy|place_hold|cancel_holds/, guidance)
  end

  def test_pragmatic_checks_guard_against_false_green_runs_and_assignment_results
    skill = skill_section("First pass for pragmatic work")
    assert_includes skill, "Confirm the caller tests actually ran"
    assert_includes skill, "an assignment returns the assigned value"
    assert_includes skill, "explicitly return `nil` on that branch"
  end

  def test_bundled_skill_teaches_both_precise_choices_without_the_reference
    precise = skill_section("Precise changes")
    assert_includes precise, "Keep new business calculations out of rendering"
    assert_includes precise, "named method or a small object"
    assert_includes precise, "move the decision behind the call"
    assert_includes precise, "straightforward correction to an existing rule in place"
    assert_includes precise, "regression test through the caller"
    refute_match(/late fee|invoice|30 days/i, precise)
  end

  def test_decide_asks_for_preserved_behavior_in_a_progressive_plan
    output, _, status = jez("decide", input: "2\np\nMove queue ordering\nKeep return order\nrake test\n")

    assert_predicate status, :success?, output
    assert_includes output, "Design plan (Progressive)"
    assert_includes output, "Scope: Move queue ordering"
    assert_includes output, "Behavior to preserve: Keep return order"
    assert_includes output, "Verification: rake test"
  end

  def test_decide_reports_an_incomplete_plan_without_printing_it
    output, _, status = jez("decide", input: "1\np\nplace_hold\n")

    assert_equal 1, status.exitstatus
    assert_includes output, "session ended"
    refute_includes output, "Design plan"
  end

  private

  def skill_section(heading)
    skill, errors, status = jez("skill")
    assert_predicate status, :success?, errors
    skill.split(/^## /).find { |section| section.start_with?(heading) }
  end

  def assert_recommendation(choice, label)
    output, _, status = jez("decide", input: "#{choice}\n")
    assert_predicate status, :success?, output
    assert_equal "What kind of change do you need?", output.lines.first.chomp
    assert_includes output, "#{choice}  #{label}"
    assert_includes output.lines.map(&:chomp), label
    refute_match(/library waiting list|Design plan/, output)
  end
end
