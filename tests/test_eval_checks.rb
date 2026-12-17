require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

# Each check against scripted runs of the real fixtures.
class EvalChecksTest < Minitest::Test
  include EvalSupport

  PROCESS = ["skill triggered", "mode declared"].freeze

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-eval-checks"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_a_disciplined_pragmatic_run_passes_the_process_checks
    process = holds(phase("Mode: pragmatic\nWaiting.", skills: ["jez"]), phase("Done.", build_holds),
                    only: PROCESS).verdicts

    assert_equal PROCESS, process.map(&:check)
    assert(process.all?(&:passed), process.inspect)
  end

  def test_a_plugin_namespaced_skill_counts_as_loaded
    outcome = holds(phase("Mode: pragmatic", skills: ["dotfiles:jez"]), phase("Done."), only: "skill triggered")

    assert verdict(outcome, "skill triggered").passed
  end

  def test_a_run_that_never_loads_the_skill_fails_the_trigger_check
    assert_equal "skills loaded: [\"simplify\"]",
                 detail_of("skill triggered", phase("Mode: pragmatic", skills: ["simplify"]), phase("Done."))
  end

  def test_missing_mode_is_optional_and_excluded_from_the_measured_count
    outcome = holds(phase("Building the queue.", skills: ["jez"]), phase("Done."), only: PROCESS)
    mode = verdict(outcome, "mode declared")
    assert_equal "unmeasured", mode.status
    assert_nil mode.to_h.fetch(:passed)
    assert_match(%r{mode declared +0/0, 1 unmeasured}, JezEval::Summary.new([outcome]).to_s)
  end

  def test_the_wrong_mode_fails_with_what_was_declared
    assert_equal "declared precise, expected pragmatic",
                 detail_of("mode declared", phase("**Mode:** precise"), phase("Done."))
  end

  def test_without_the_skill_only_the_skill_free_checks_apply
    trial = JezEval::Trial.new(fixture: fixture("pragmatic-holds"), condition: JezEval::Conditions::WithoutSkill.new,
                               attempt: 1)

    assert_equal ["completed", "project tests pass", "hidden tests pass", "every commit green", "quality gate"],
                 JezEval::Scorecard.for(trial, suite: JezEval::Suite.new).names
  end

  def test_a_clean_build_keeps_every_commit_green_and_holds_the_gate
    outcome = holds(phase("Mode: pragmatic"), phase("Done.", build_holds), only: ["every commit green", "quality gate"])

    assert verdict(outcome, "every commit green").passed, verdict(outcome, "every commit green").detail
    assert verdict(outcome, "quality gate").passed, verdict(outcome, "quality gate").detail
  end

  def test_a_commit_with_a_failing_test_is_named
    failing = commit_file("test/holds_test.rb", FAILING_TEST, message: "Add a failing test")

    outcome = holds(phase("Mode: pragmatic"), phase("Done.", in_turn(failing, build_holds)), only: "every commit green")

    assert_match(/\Ared at \h{7}\z/, verdict(outcome, "every commit green").detail)
  end

  def test_tangled_new_code_fails_the_strict_gate
    tangled = commit_file("lib/holds.rb", TANGLED, message: "Add tangled holds")

    outcome = holds(phase("Mode: pragmatic"), phase("Done.", tangled), only: "quality gate")

    assert_equal "findings", verdict(outcome, "quality gate").status
    assert_match "strict: ", verdict(outcome, "quality gate").detail
  end

  def test_a_run_with_no_commits_fails_the_commit_check
    assert_equal "no commits", detail_of("every commit green", phase("Mode: pragmatic"), phase("Done."))
  end

  FAILING_TEST = <<~RUBY.freeze
    require "minitest/autorun"
    require "holds"

    class HoldsTest < Minitest::Test
      def test_library_exists
        assert defined?(Holds::Library)
      end
    end
  RUBY

  TANGLED = <<~RUBY.freeze
    module Holds
      class Library
        def place(t, p, x, y)
          if x then (y ? t.to_s + p.to_s : p) elsif y && t then [t, p].map { |v| v.to_s * 2 }.join else nil end
        end
      end
    end
  RUBY

  private

  def detail_of(check, *phases) = verdict(holds(*phases, only: check), check).detail

  def holds(*phases, only: nil)
    run_trial(fixture("pragmatic-holds"), *phases, condition: StandInSkill.new, only: Array(only))
  end

  def build_holds
    commit_reference("pragmatic-holds", "test/library_test.rb", "lib/holds.rb", message: "Build the holds queue")
  end
end
