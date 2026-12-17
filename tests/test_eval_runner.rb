require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

# Runs scripted agents through real workspaces, fixture suites, and checks.
class EvalRunnerTest < Minitest::Test
  include EvalSupport

  HIDDEN = "hidden tests pass".freeze

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-eval-results"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_a_reference_solution_passes_the_hidden_tests_and_is_recorded
    outcome = run_trial(fixture("pragmatic-holds"), *good_holds, only: HIDDEN)

    assert verdict(outcome, HIDDEN).passed
    assert_recorded_score(outcome.directory)
  end

  def test_missing_behavior_fails_the_hidden_tests
    stub = commit_file("lib/holds.rb", "module Holds; end\n", message: "Stub holds")

    outcome = run_trial(fixture("pragmatic-holds"), phase("Mode: pragmatic"), phase("Done.", stub), only: HIDDEN)

    refute verdict(outcome, HIDDEN).passed
    assert_match "Holds::Library", verdict(outcome, HIDDEN).detail
  end

  def test_the_summary_tallies_checks_per_fixture_and_condition
    outcome = run_trial(fixture("pragmatic-holds"), *good_holds, only: HIDDEN)

    summary = JezEval::Summary.new([outcome]).to_s

    assert_match "pragmatic-holds  none  (1 runs, $0.50)", summary
    assert_match(%r{hidden tests pass\s+1/1}, summary)
  end

  private

  def assert_recorded_score(directory)
    score = recorded_score(directory)
    assert_equal "pragmatic-holds", score.fetch("fixture")
    assert_in_delta 0.5, score.fetch("cost_usd")
    assert_equal({ "input_tokens" => 20, "cache_creation_input_tokens" => 40,
                   "cache_read_input_tokens" => 60, "output_tokens" => 80 }, score.fetch("usage"))
    refute score.fetch("rtk")
  end

  def good_holds
    build = commit_reference("pragmatic-holds", "test/library_test.rb", "lib/holds.rb",
                             message: "Build the holds queue")
    [phase("Mode: pragmatic\nWaiting for approval."), phase("Done.", build)]
  end
end
