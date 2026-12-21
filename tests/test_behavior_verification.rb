require "minitest/autorun"
require_relative "eval_support"

class BehaviorVerificationTest < Minitest::Test
  include EvalSupport

  FIXTURE = "precise-late-fee".freeze

  def setup
    @directory = File.realpath(Dir.mktmpdir("behavior-verification"))
    @trial = JezEval::Trial.new(fixture(FIXTURE), JezEval::Conditions::WithoutSkill.new, 1)
  end

  def teardown = FileUtils.remove_entry(@directory)

  def test_unchanged_initial_tree_fails_even_with_green_project_checks_and_zero_retries
    outcome = evaluate(0, phase("done"))
    refute outcome.ready_for_follow_up?
    assert_missing_behavior(reports(outcome).first)
    refute_path_exists File.join(outcome.run.workspace.root, ".git/jez-initial-examples.rb")
  end

  def test_repeated_unchanged_tree_stops_after_one_behavior_repair
    outcome = evaluate(2, phase("done"), phase("still unchanged"))
    refute outcome.ready_for_follow_up?
    assert_equal %w[failed failed], statuses(outcome)
    assert_equal 0.5, outcome.run.cost
  end

  def test_unrelated_commit_cannot_rescue_an_unchanged_implementation
    notes = commit_file("notes", "finished", message: "notes only")
    outcome = evaluate(1, phase("done"), phase("notes", notes))
    assert_equal %w[failed failed], statuses(outcome)
    refute outcome.ready_for_follow_up?
  end

  def test_unchanged_follow_up_receives_only_public_feedback_and_can_recover
    outcome = evaluate(2, phase("initial", solution), phase("edit failed"), phase("fixed", extension))
    assert outcome.successful?
    assert_equal %w[passed failed passed], statuses(outcome)
    assert_follow_up(outcome)
  end

  def test_unmeasured_examples_cannot_pass_or_trigger_another_repair
    result = JezEval::PublicExamples::Feedback.new("unmeasured", "export failed")
    assert_equal 2, result.apply(exit_code: 0)[:exit_code]
  end

  private

  def evaluate(repairs, *phases)
    agent = ScriptedAgent.new(*phases)
    runner = JezEval::Runner.new(agent:, results: @directory, repairs:)
    runner.run(@trial, scorecard: JezEval::Scorecard.new([]))
  end

  def reports(outcome)
    path = File.join(outcome.directory, "verification.jsonl")
    File.readlines(path).map { |line| JSON.parse(line) }
  end

  def statuses(outcome) = reports(outcome).map { |item| item.dig("examples", "status") }

  def assert_missing_behavior(report)
    assert_equal "passed", report.dig("tests", "status")
    assert_empty report.fetch("dirty")
    assert_equal "failed", report.dig("examples", "status")
    assert_equal 1, report.fetch("exit_code")
  end

  def assert_follow_up(outcome)
    assert_equal 120, outcome.run.summary[:usage]["output_tokens"]
    initial, attempted = reports(outcome)
    assert_equal initial["tree"], attempted["tree"]
    assert_missing_behavior(attempted)
    assert_public_prompt(outcome.directory)
  end

  def assert_public_prompt(directory)
    text = File.read(File.join(directory, "repair-follow_up-1.txt"))
    assert_includes text, "Day 31 uses 3%"
    refute_includes text, "hidden"
  end

  def solution
    commit_reference(FIXTURE, "lib/billing/statement.rb", "lib/billing/late_fee.rb",
                     "lib/billing/line_item.rb", message: "Add fee")
  end

  def extension
    commit_reference("#{FIXTURE}/follow-up", "lib/billing/late_fee.rb", message: "Adjust fee")
  end
end
