require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

class EvalFollowUpTest < Minitest::Test
  include EvalSupport

  SHIPPING = "progressive-shipping".freeze
  HIDDEN_TESTS = "hidden tests pass".freeze

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-follow-up"))
  end

  def teardown = FileUtils.remove_entry(@results)

  def test_follow_up_preserves_initial_score_and_checks_both_requirements
    outcome = shipping(extend_shipping)
    assert_correctness(outcome)
    gate = verdict(outcome, "quality gate")
    assert gate.passed, gate.detail
    assert_change_evidence(outcome.directory)
    assert_stages(outcome.directory)
    assert_mixed_summary(outcome)
    assert_follow_up(outcome)
  end

  def test_a_follow_up_that_does_nothing_fails_the_new_requirement
    outcome = shipping(nothing)
    failed = verdict(outcome, "follow-up hidden tests pass")
    refute failed.passed
    refute outcome.successful?
    assert_match(%r{follow-up success +0/1 eligible}, JezEval::Summary.new([outcome]).to_s)
    assert_includes failed.detail, "InsuranceAcceptanceTest"
    assert verdict(outcome, "preserved hidden tests pass").passed
  end

  def test_a_broken_initial_result_does_not_receive_the_follow_up
    stub = commit_file("broken.rb", "# stub\n", message: "Stub")
    outcome = run_trial(fixture(SHIPPING), phase("Done.", stub), only: HIDDEN_TESTS, runner_method: :run)
    refute verdict(outcome, HIDDEN_TESTS).passed
    refute_path_exists File.join(outcome.directory, "follow-up.jsonl")
    assert_equal "not run", read_result(outcome.directory, "score.json").fetch("follow_up")
  end

  def test_diagnostic_findings_are_not_correctness_failures
    diagnostic = JezEval::Verdict.diagnostic("quality gate", "findings", "duplication")
    assert_equal "diagnostic", diagnostic.category
    assert_equal "diagnostic", diagnostic.to_h.fetch(:category)
  end

  private

  def assert_stages(directory)
    initial = read_result(directory, "initial-score.json").fetch("verdicts")
    final = read_result(directory, "score.json").fetch("verdicts")
    assert_equal(initial, final.select { |item| item.fetch("stage") == "initial" })
    assert_equal ["follow_up"], (final - initial).map { |item| item.fetch("stage") }.uniq
  end

  def assert_mixed_summary(outcome)
    failure = JezEval::Verdict.failure(HIDDEN_TESTS, "broken", category: "correctness")
    failed = outcome.with(verdicts: [failure])
    summary = JezEval::Summary.new([failed, outcome]).to_s
    assert_match(%r{overall success +1/2}, summary)
    assert_includes summary, "280.0 uncached input + output per success"
    assert_match(%r{follow-up success +1/1 eligible, 1 not run}, summary)
    assert_match(%r{initial hidden tests pass +1/2}, summary)
    assert_match(%r{follow-up hidden tests pass +1/1}, summary)
    refute_match(/^ +hidden tests pass /, summary)
  end

  def assert_correctness(outcome)
    failures = outcome.verdicts.select { |item| item.category == "correctness" && !item.passed }
    assert_empty failures
    initial = read_result(outcome.directory, "initial-score.json")
    hidden_tests = initial.fetch("verdicts").find { |item| item["check"] == HIDDEN_TESTS }
    assert hidden_tests.fetch("passed")
  end

  def assert_change_evidence(directory)
    evidence = read_result(directory, "change-evidence.json")
    assert_equal %w[lib/shipping/calculator.rb lib/shipping/insurance.rb], evidence.fetch("changed_paths")
    refute_equal evidence.fetch("initial_commit"), evidence.fetch("final_commit")
    assert_equal "pending; use evals/design-review.md", evidence.fetch("design_review")
    assert File.file?(File.join(directory, "follow-up.diff"))
  end

  def assert_follow_up(outcome)
    assert outcome.successful?
    assert_equal "passes_both", outcome.observations.last.dig(:committed, :sensitivity)
    assert_equal 2, outcome.run.transcripts.size
    refute_includes outcome.run.trial.prompt, "declared_value"
  end

  def read_result(directory, name) = JSON.parse(File.read(File.join(directory, name)))

  def shipping(second)
    tests = commit_reference(SHIPPING, "test/fast_freight_test.rb", "test/shipping_characterization_test.rb",
                             message: "Pin existing shipping behavior")
    run_trial(solved_shipping, phase("Verified.", tests), phase("Done.", second),
              only: HIDDEN_TESTS, runner_method: :run)
  end

  def solved_shipping
    original = fixture(SHIPPING)
    copy = original.with(directory: File.join(@results, "solved-shipping"))
    FileUtils.cp_r(original.directory, copy.directory)
    # The progressive test covers the initial refactor. Start follow-ups with that implementation
    # in the baseline so the quality gate measures the new work once the second requirement arrives.
    FileUtils.cp_r(File.join(original.directory, "reference/lib/."), File.join(copy.repository, "lib"))
    copy
  end

  def extend_shipping
    lambda do |workspace|
      reference = File.join(FIXTURES, SHIPPING, "follow-up", "reference")
      Dir[File.join(reference, "**", "*.rb")].each do |path|
        place(workspace, path.delete_prefix("#{reference}/"), File.read(path))
      end
      commit(workspace, "Add optional insurance")
    end
  end
end
