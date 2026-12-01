require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

class EvalFollowUpTest < Minitest::Test
  include EvalSupport

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-follow-up"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_follow_up_preserves_initial_score_and_checks_both_requirements
    outcome = shipping(extend_shipping)
    correctness = outcome.verdicts.select { |item| item.category == "correctness" }
    assert correctness.all?(&:passed), correctness.reject(&:passed).inspect
    initial = JSON.parse(File.read(File.join(outcome.directory, "initial-score.json")))
    assert initial.fetch("verdicts").find { |item| item["check"] == "hidden tests pass" }.fetch("passed")
    evidence = JSON.parse(File.read(File.join(outcome.directory, "change-evidence.json")))
    assert_equal ["lib/shipping/calculator.rb", "lib/shipping/insurance.rb"], evidence.fetch("changed_paths")
    refute_equal evidence.fetch("initial_commit"), evidence.fetch("final_commit")
    assert_equal "pending; use evals/design-review.md", evidence.fetch("design_review")
    assert_equal 2, outcome.run.transcripts.size
    refute_includes outcome.run.trial.prompt, "declared_value"
    assert File.file?(File.join(outcome.directory, "follow-up.diff"))
  end

  def test_a_follow_up_that_does_nothing_fails_the_new_requirement
    outcome = shipping(nothing)
    failed = verdict(outcome, "follow-up hidden tests pass")
    refute failed.passed
    assert_includes failed.detail, "InsuranceAcceptanceTest"
    assert verdict(outcome, "preserved hidden tests pass").passed
  end

  def test_a_broken_initial_result_does_not_receive_the_follow_up
    stub = commit_file("broken.rb", "# stub\n", message: "Stub")
    outcome = run_trial(fixture("progressive-shipping"), phase("Done.", stub),
                        only: "hidden tests pass", follow_up: true)
    refute verdict(outcome, "hidden tests pass").passed
    refute File.exist?(File.join(outcome.directory, "follow-up.jsonl"))
    score = JSON.parse(File.read(File.join(outcome.directory, "score.json")))
    assert_equal "not run", score.fetch("follow_up")
  end

  def test_diagnostic_findings_are_not_correctness_failures
    diagnostic = JezEval::Verdict.failure("quality gate", "duplication retained for different business rules")
    assert_equal "diagnostic", diagnostic.category
    assert_equal "diagnostic", diagnostic.to_h.fetch(:category)
  end

  private

  def shipping(second)
    shipping = fixture("progressive-shipping")
    copy = shipping.with(directory: File.join(@results, "solved-shipping"))
    FileUtils.cp_r(shipping.directory, copy.directory)
    # The progressive test covers the initial refactor. Start follow-ups with that implementation
    # in the baseline so the quality gate measures the new work once the second requirement arrives.
    FileUtils.cp_r(File.join(shipping.directory, "reference/lib/."), File.join(copy.repository, "lib"))
    tests = commit_reference(shipping.name, "test/fast_freight_test.rb", "test/shipping_characterization_test.rb",
                             message: "Pin existing shipping behavior")
    run_trial(copy, phase("Verified.", tests), phase("Done.", second), only: "hidden tests pass", follow_up: true)
  end

  def extend_shipping
    lambda do |workspace|
      reference = File.join(FIXTURES, "progressive-shipping", "follow-up", "reference")
      Dir[File.join(reference, "**", "*.rb")].each do |path|
        place(workspace, path.delete_prefix("#{reference}/"), File.read(path))
      end
      commit(workspace, "Add optional insurance")
    end
  end
end
