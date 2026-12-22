require "minitest/autorun"
require_relative "eval_support"

module EvidenceTests
  class EvidenceCase < Minitest::Test
    include EvalSupport

    TEST = <<~RUBY_TEST.freeze
      require "minitest/autorun"
      require "holds"
      require_relative "helper"

      class ContractTest < Minitest::Test
        def test_interface
          assert_includes Holds::Library.instance_methods, FEATURE
        end
      end
    RUBY_TEST

    def setup
      @results = File.realpath(Dir.mktmpdir("jez-observations"))
      @fixture = fixture("pragmatic-holds")
      @directory = File.join(@results, "trial")
      @workspace = JezEval::Workspace.create(@fixture, root: File.join(@directory, "workspace"))
    end

    def teardown
      FileUtils.remove_entry(@results)
    end

    def submit
      place(@workspace, "test/helper.rb", "FEATURE = :cancel_holds")
      place(@workspace, "test/contract_test.rb", TEST)
      commit_reference("pragmatic-holds/follow-up", "lib/holds.rb", message: "Submit").call(@workspace)
    end
  end

  class EvalObservationsTest < EvidenceCase
    def test_reference_is_stage_specific_and_only_includes_submitted_tests
      submit
      initial = observe("initial", @workspace.base)
      refute initial.key?(:initial_reference)
      refute initial.key?(:sensitivity)
      assert_equal "passed", initial.dig(:project, :status)
      assert_equal "failed", initial.dig(:reference, :status)
      assert_equal 1, initial.dig(:reference, :runs)
      assert_includes initial.dig(:changes, :added), "test/helper.rb"
    end

    def test_follow_up_inherits_unchanged_suite
      submit
      follow = observe("follow_up", @workspace.head)
      assert_equal "passed", follow.dig(:reference, :status)
      assert_equal "failed", follow.dig(:initial_reference, :status)
      assert_equal "sensitive", follow.fetch(:sensitivity)
      assert_includes follow.dig(:changes, :inherited), "test/contract_test.rb"
      assert_empty follow.dig(:changes, :modified)
    end

    def test_modified_file_is_distinct_from_an_inherited_helper
      submit
      before = @workspace.head
      commit_file("test/contract_test.rb", "#{TEST}\n", message: "Edit test").call(@workspace)
      changes = observe("follow_up", before).fetch(:changes)
      assert_equal ["test/contract_test.rb"], changes.fetch(:modified)
      assert_includes changes.fetch(:inherited), "test/helper.rb"
    end

    def test_empty_suite_and_unknown_baseline
      row = observe("initial", nil)
      assert_equal "empty", row.dig(:reference, :status)
      assert_equal "unavailable", row.dig(:changes, :attribution)
    end

    def test_tool_errors_and_skips_are_distinct_from_failed_expectations
      assert_equal "tool_error", status("rake aborted!", 1)
      assert_equal "incompatible", status("LoadError", 1)
      assert_equal "empty", status("1 runs, 0 assertions, 0 failures, 0 errors, 1 skips", 0)
      assert_equal "errors", status("1 runs, 0 assertions, 0 failures, 1 errors, 0 skips", 1)
      assert_equal "unavailable", status("", 0)
    end

    def test_conflict_leaves_eligibility_and_grading_unchanged
      work = lambda do |workspace|
        @workspace = workspace
        submit
      end
      result = run_trial(@fixture, phase("submitted", work), only: "project tests pass")
      assert result.ready_for_follow_up?
      assert_equal ["project tests pass"], result.verdicts.map(&:check)
      assert_equal "failed", result.observations.first.dig(:committed, :reference, :status)
    end

    private

    def observe(stage, before)
      JezEval::Observations.new(@workspace, @fixture, stage).collect([], @workspace.head, before).fetch(:committed)
    end

    def status(output, code)
      JezEval::TestEvidence.new(JezEval::Shell::Result.new(output, "", code)).report.fetch(:status)
    end
  end

  class SensitivityTest < EvidenceCase
    def test_only_assertion_failures_on_the_initial_reference_demonstrate_sensitivity
      assert_equal "extended_failed", classify("failed", "failed")
      assert_equal "extended_failed", classify("passed", "failed")
      assert_equal "initial_errors", classify("errors", "passed")
      assert_equal "empty", classify("empty", "passed")
      %w[incompatible tool_error unavailable errors].each do |state|
        assert_equal "unavailable", classify("failed", state)
      end
      assert_equal "unavailable", classify("tool_error", "passed")
    end

    def test_empty_follow_up_is_unmeasured_on_both_references
      row = observations([]).fetch(:committed)
      assert_equal "empty", row.dig(:initial_reference, :status)
      assert_equal "empty", row.dig(:reference, :status)
      assert_equal "empty", row.fetch(:sensitivity)
    end

    def test_compare_the_same_tests_on_each_reference_for_every_saved_tree
      submit
      sensitive = proposal
      commit_file("test/helper.rb", "FEATURE = :checkout", message: "Use shared API").call(@workspace)
      stage = observations([sensitive, proposal, { stage: "follow_up", tree: "a" * 40 }])
      assert_equal "passes_both", stage.dig(:committed, :sensitivity)
      assert_tallies(JezEval::TestSummary.stages([stage]))
    end

    private

    def assert_tallies(summary)
      assert_equal({ "sensitive" => 1 }, summary.dig(:first, :sensitivity))
      assert_equal({ "passes_both" => 1, "unavailable" => 1 }, summary.dig(:repairs, :sensitivity))
      assert_equal({ "passes_both" => 1 }, summary.dig(:committed, :sensitivity))
      assert_equal 1, summary.dig(:first, :initial_reference, :failures)
      assert_equal 0, summary.dig(:first, :reference, :failures)
    end

    def proposal = { stage: "follow_up", tree: @workspace.git("rev-parse", "HEAD^{tree}").strip }

    def observations(rows)
      JezEval::Observations.new(@workspace, @fixture, "follow_up").collect(rows, @workspace.head, @workspace.base)
    end

    def classify(*) = JezEval::Sensitivity.classify(*)
  end

  class EvalReplayTest < EvidenceCase
    def test_replay_reads_saved_proposals_and_leaves_workspace_and_artifacts_intact
      # A background Git lock can disappear while the fingerprint reads every file.
      @workspace.git("config", "--local", "maintenance.auto", "false")
      submit
      tree = save_proposals
      result = replay_without_changes
      assert_equal tree, result.dig("committed", "tree")
      assert_equal "failed", result.dig("proposals", 0, "reference", "status")
      assert result.dig("proposals", 1, "unavailable")
    end

    def save_proposals
      tree = @workspace.git("rev-parse", "HEAD^{tree}").strip
      save_trial
      write("verification.jsonl", { stage: "initial", tree: }.to_json, { stage: "initial", tree: "a" * 40 }.to_json)
      commit_file("test/contract_test.rb", "# changed", message: "Advance HEAD").call(@workspace)
      place(@workspace, "test/helper.rb", "# dirty")
      tree
    end

    def replay_without_changes
      before = JezEval::Fingerprint.new(@directory).tree
      result = replay.fetch("stages").first
      assert_equal before, JezEval::Fingerprint.new(@directory).tree
      result
    end

    def test_legacy_trial_and_missing_evidence
      save_trial
      assert_equal "unavailable", replay.fetch("verification")
      score = { fixture: @fixture.name, follow_up: "evaluated", commit: @workspace.head, verdicts: [] }
      write("score.json", score.to_json)
      assert replay.dig("stages", 0, "committed", "unavailable")
      write("../manifest.json", "{}")
      assert_match(/trial plan/, replay.fetch("omitted"))
    end

    def test_replay_summary_counts_a_copied_trial_once
      submit
      save_proposals
      copy = File.join(@results, "copy")
      FileUtils.mkdir_p(copy)
      FileUtils.cp_r(@directory, copy)
      FileUtils.cp(File.join(@results, "manifest.json"), copy)
      target = File.join(@results, "audit.json")
      JezEval::Replay.new(JezEval::Catalog.new(FIXTURES)).write(@results, target)
      assert_summary(JSON.parse(File.read(target)))
    end

    def assert_summary(data)
      stages = data.dig("summary", @fixture.name, "initial")
      assert_equal 1, stages.dig("first", "sample")
      assert_equal 1, stages.dig("first", "conflicts")
      assert_equal 1, stages.dig("repairs", "reference", "statuses", "unavailable")
      assert_equal 1, stages.dig("committed", "project", "runs")
    end

    def test_replay_refuses_overwrite_and_reports_mismatches
      save_trial("old")
      target = File.join(@results, "audit.json")
      command = JezEval::Replay.new(JezEval::Catalog.new(FIXTURES))
      command.write(@results, target)
      assert_equal "fixture digest mismatch", JSON.parse(File.read(target)).dig("trials", "trial", "omitted")
      assert_raises(JezEval::UsageError) { command.write(@results, target) }
    end

    private

    def replay
      result = JezEval::SavedTrial.new(@directory, JezEval::Catalog.new(FIXTURES)).replay
      JSON.parse(result.to_json)
    end

    def write(name, *lines) = File.write(File.join(@directory, name), lines.join("\n"))

    def save_trial(digest = JezEval::Fingerprint.new(@fixture.directory).tree)
      name = @fixture.name
      write("score.json", { fixture: name, commit: @workspace.head, verdicts: [] }.to_json)
      plan = { trials: { trial: { fixture: name } }, fixtures: { name => { sha256: digest } } }
      write("../manifest.json", plan.to_json)
    end
  end
end
