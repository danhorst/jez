require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

# The original reference must fail the held-back tests, then pass both contracts after the patch.
class EvalExtensionsTest < Minitest::Test
  include EvalSupport

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-extensions"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_precise_changes_the_fee_policy_without_changing_callers
    check_extension("precise-late-fee", "AgingAcceptanceTest", %w[lib/billing/late_fee.rb test/aging_test.rb])
  end

  def test_pragmatic_adds_cancellation_to_the_public_library
    check_extension("pragmatic-holds", "CancellationAcceptanceTest", %w[lib/holds.rb test/cancellation_test.rb])
  end

  private

  def check_extension(name, acceptance, paths)
    subject = fixture(name)
    initial = phase("Implemented.", apply_reference(subject.directory))
    extension = phase("Extended.", extend_reference(subject, acceptance))
    outcome = run_trial(subject, initial, extension, only: "hidden tests pass", runner_method: :run)
    assert_empty outcome.verdicts.reject(&:passed)
    assert_evidence(outcome.directory, paths)
  end

  def extend_reference(subject, acceptance)
    lambda do |workspace|
      initial = File.join(File.dirname(workspace.root), "initial-score.json")
      assert_path_exists initial
      assert_unmet_requirement(workspace, subject, acceptance)
      apply_reference(File.join(subject.directory, "follow-up")).call(workspace)
    end
  end

  def assert_unmet_requirement(workspace, subject, acceptance)
    result = workspace.export("HEAD") do |directory|
      JezEval::Suite.new.run(directory, files: subject.follow_up_tests)
    end
    refute result.success?
    assert_includes result.stdout, acceptance
  end

  def apply_reference(directory)
    lambda do |workspace|
      FileUtils.cp_r(File.join(directory, "reference", "."), workspace.root)
      commit(workspace, "Apply reference")
    end
  end

  def assert_evidence(directory, paths)
    evidence = JSON.parse(File.read(File.join(directory, "change-evidence.json")))
    assert_equal paths, evidence.fetch("changed_paths")
    assert_equal "evaluated", recorded_score(directory).fetch("follow_up")
    refute_equal evidence.fetch("initial_commit"), evidence.fetch("final_commit")
  end
end
