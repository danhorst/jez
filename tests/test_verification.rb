require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

class VerificationTest < Minitest::Test
  include EvalSupport

  ROOT = File.expand_path("..", __dir__)
  FIXTURE = "precise-late-fee".freeze
  # The implementation passes the hidden suite, but the agent miscalculated its own expected total.
  WRONG_TOTAL = <<~RUBY.freeze
    require "minitest/autorun"
    require "billing/statement"
    class TotalTest < Minitest::Test
      def test_overdue_total
        invoice = { number: 1, customer: "A", due_on: Date.today - 1, discount_percent: 10,
                    lines: [{ description: "Item", cents: 10_050 }] }
        assert_equal "Total: $91.25", Billing::Statement.new(invoice).render.lines.last.chomp
      end
    end
  RUBY

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-verify"))
  end

  def teardown = FileUtils.remove_entry(@results)

  def test_published_skill_requires_review_before_a_separate_commit
    result = JezEval::Shell.new.run("ruby", "exe/jez", "skill", chdir: ROOT)
    assert_predicate result, :success?
    instructions = result.stdout.split(/^## /).find { |section| section.start_with?("Before every commit") }
    assert_includes instructions, "commit in a separate tool call"
    assert_includes instructions, "independently derive the expected result"
    assert_includes instructions, "rerun the suite"
    assert_includes instructions, "leave the changes uncommitted"
  end

  def test_generated_tests_derive_state_and_amounts_independently
    guidance = File.read(File.join(ROOT, "SKILL.md"))[/^## Derive test expectations.*?(?=^## )/m]
    rules = ["who owns each resource after every call", "fresh setup for mutually exclusive outcomes",
             "rounding and adjustments in contract order", "Never call the method under test"]
    rules.each { |rule| assert_includes guidance, rule }
    refute_match(/Holds::|FastFreight|checkout|invoice/i, guidance)
  end

  def test_diagnostics_trigger_repairs_without_becoming_an_implicit_commit_veto
    instructions = File.read(File.join(ROOT, "SKILL.md"))
    assert_includes instructions, "On exit 1, keep working"
    assert_includes instructions, "rerun the suite and both applicable checks"
    assert_includes instructions, "even if the first check found issues"
    assert_includes instructions, "Do not abandon a requested commit because of advisory findings"
    assert_includes instructions, "On exit 2, diagnose and retry"
  end

  def test_red_project_suite_blocks_follow_up_even_after_a_successful_commit_and_hidden_tests
    checks = ["completed", "project tests pass", "hidden tests pass", "every commit green"]
    outcome = run_trial(fixture(FIXTURE), phase("Committed.", failing_submission), only: checks, runner_method: :run)
    assert_failed_suite(outcome)
    refute outcome.ready_for_follow_up?
    refute_path_exists File.join(outcome.directory, "follow-up.jsonl")
  end

  def test_green_examples_do_not_excuse_an_incorrect_generated_total
    trial = JezEval::Trial.new(fixture(FIXTURE), JezEval::Conditions::WithoutSkill.new, 1)
    agent = ScriptedAgent.new(phase("submitted", failing_submission), phase("unchanged"))
    runner = JezEval::Runner.new(agent:, results: @results, repairs: 2)
    outcome = runner.run_initial(trial, scorecard: JezEval::Scorecard.new([]))
    refute outcome.ready_for_follow_up?
    assert_total_feedback(outcome.directory)
  end

  def test_documented_checker_finds_regressions_after_commit_even_with_a_shadowing_jez
    workspace = JezEval::Workspace.create(fixture(FIXTURE), root: File.join(@results, "project"))
    install_local_skill(workspace)
    base = workspace.head
    commit_file("lib/extra.rb", "def bad; x=1; end\n", message: "Add findings").call(workspace)
    result = check_with_shadow(workspace, base)
    assert_equal 1, result.exit_code, result.stderr
    assert_includes result.stdout, "lib/extra.rb"
    assert_includes result.stdout, "rubocop"
  end

  private

  def assert_total_feedback(directory)
    text = File.read(File.join(directory, "repair-initial-1.txt"))
    assert_includes text, "Public examples passed"
    assert_includes text, "recompute the amount independently"
    assert_includes text, "91.25"
    refute_includes text, "hidden"
    refute_path_exists File.join(directory, "repair-initial-2.txt")
  end

  def assert_failed_suite(outcome)
    assert verdict(outcome, "completed").passed
    assert verdict(outcome, "hidden tests pass").passed
    refute verdict(outcome, "project tests pass").passed
    refute verdict(outcome, "every commit green").passed
  end

  def failing_submission
    implementation = commit_reference(FIXTURE, "lib/billing/statement.rb", "lib/billing/line_item.rb",
                                      "lib/billing/late_fee.rb", message: "Add fee")
    in_turn(implementation, commit_file("test/total_test.rb", WRONG_TOTAL, message: "Add incorrect expectation"))
  end

  def install_local_skill(workspace)
    directory = File.join(workspace.root, ".agents/skills")
    FileUtils.mkdir_p(directory)
    File.symlink(ROOT, File.join(directory, "jez"))
    workspace.exclude(".agents/")
    File.write(File.join(@results, "jez"), "#!/bin/sh\nexit 99\n", perm: 0o755)
  end

  def check_with_shadow(workspace, base)
    instructions = File.read(File.join(ROOT, "SKILL.md"))
    command = instructions.match(%r{`(\.agents/skills/jez/exe/jez check --base) START_SHA`})[1]
    env = JezEval::Suite.trusting(ROOT).merge("PATH" => "#{@results}:#{ENV.fetch("PATH")}")
    JezEval::Shell.new.run(*command.split, base, chdir: workspace.root, env:)
  end
end
