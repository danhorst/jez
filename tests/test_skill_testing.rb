require "minitest/autorun"
require "open3"
require "rbconfig"

class SkillTestingTest < Minitest::Test
  def setup
    command = File.expand_path("../exe/jez", __dir__)
    skill, errors, status = Open3.capture3(RbConfig.ruby, command, "skill")
    assert_predicate status, :success?, errors
    @guidance = skill[/^## Derive test expectations\n.*?(?=^## )/m]
    refute_nil @guidance
  end

  def test_follow_ups_distinguish_the_new_rule_through_the_caller
    assert_match(/follow-up.*caller.*previous behavior/i, @guidance)
    assert_match(/new API.*wrong result/i, @guidance)
    assert_match(/confirm.*assertion.*ran/i, @guidance)
  end

  def test_stateful_scenarios_are_planned_before_writing_tests
    planning = @guidance.partition("For each behavior change").first
    assert_match(/before writing a stateful test.*one line per scenario/i, planning)
    assert_match(/starting state.*action.*expected changes.*unchanged/i, planning)
  end

  def test_scenario_setup_and_observations_are_checked
    assert_match(/setup.*required states.*eligible choices.*action/i, @guidance)
    assert_match(/public call.*each prediction/i, @guidance)
  end

  def test_state_trace_carries_predictions_forward_before_execution
    assert_match(/before running.*state before.*predicted result.*state after/i, @guidance)
    assert_match(/carry.*unchanged.*next call/i, @guidance)
    assert_match(/same resource/i, @guidance)
  end

  def test_selection_requires_competing_candidates_and_observable_order
    assert_match(/two eligible candidates/i, @guidance)
    assert_match(/first.*B received.*A is still waiting/, @guidance)
    assert_match(/second.*A receives it next/, @guidance)
  end

  def test_bulk_changes_cover_membership_and_preserve_unrelated_state
    assert_match(/multiple matching.*unrelated/i, @guidance)
    assert_match(/which.*changed.*unchanged/i, @guidance)
    assert_match(/specified count/i, @guidance)
  end

  def test_return_values_and_formatting_need_a_contract
    assert_match(/only promised details.*return values and formatting/, @guidance)
  end

  def test_guidance_is_independent_of_the_benchmark
    refute_match(/Holds::|cancel_holds|ready_for|FastFreight|invoice|fixture|reference implementation/i, @guidance)
  end
end
