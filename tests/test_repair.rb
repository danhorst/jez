require "minitest/autorun"
require_relative "eval_support"

class RepairTest < Minitest::Test
  include EvalSupport

  class RecordingAgent < EvalSupport::ScriptedAgent
    def public_feedback?
      prompt = @prompts.last
      prompt.include?("public failure") && !prompt.include?("hidden")
    end

    def converse(prompt, **)
      @prompts ||= []
      @prompts << prompt
      super
    end
  end

  def setup
    @directory = File.realpath(Dir.mktmpdir("repair"))
    @trial = JezEval::Trial.new(fixture: without_examples,
                                condition: JezEval::Conditions::WithoutSkill.new, attempt: 1)
  end

  def teardown = FileUtils.remove_entry(@directory)

  def test_verification_is_opt_in_for_both_drivers
    %w[codex claude].each do |driver|
      options = ["--agent", driver]
      assert_nil JezEval::Options.parse(options).repairs
      assert_equal 2, JezEval::Options.parse([*options, "--verify"]).repairs
      assert_equal 0, JezEval::Options.parse([*options, "--repairs", "0"]).repairs
    end
    assert_raises(JezEval::UsageError) { JezEval::Options.parse(%w[--agent codex --repairs -1]) }
  end

  def test_public_failure_is_repaired_and_both_turns_are_accounted_for
    outcome = evaluate(2, phase("done", broken), phase("fixed", fix))
    assert outcome.ready_for_follow_up?
    assert_accounted(outcome)
    assert @agent.public_feedback?
    assert_equal [1, 0], statuses(outcome)
  end

  def test_no_progress_stops_early_and_withholds_follow_up
    outcome = evaluate(2, phase("done", broken), phase("no progress"))
    refute outcome.ready_for_follow_up?
    assert_equal 2, reports(outcome).length
    assert_empty outcome.run.workspace.git("diff", "--cached")
  end

  def test_zero_repairs_still_catches_a_bypassed_hook
    work = commit_file("test/bad_test.rb", "abort 'public failure'\n", message: "bad")
    outcome = evaluate(0, phase("done", work))
    refute outcome.ready_for_follow_up?
    assert_equal 1, reports(outcome).length
    assert_equal "failed", outcome.verdicts.first.status
  end

  def test_follow_up_repair_counts_the_whole_stage_and_never_retries_hidden_failures
    agent = RecordingAgent.new(phase("initial"), phase("follow-up", broken), phase("repair", fix))
    runner = JezEval::Runner.new(agent:, results: @directory, repairs: 2)
    outcome = runner.run(@trial, scorecard: JezEval::Scorecard.new([]))
    assert_equal [0, 1, 0], statuses(outcome)
    assert_follow_up_cost(outcome)
    refute outcome.successful?
  end

  private

  def without_examples
    source = fixture("precise-late-fee")
    %w[repo hidden follow-up].each { |path| FileUtils.cp_r(File.join(source.directory, path), @directory) }
    File.delete(File.join(@directory, "follow-up", "public_examples.rb"))
    source.with(directory: @directory)
  end

  def assert_follow_up_cost(outcome)
    evidence = JSON.parse(File.read(File.join(outcome.directory, "change-evidence.json")))
    assert_equal 0.5, evidence["follow_up_cost_usd"]
    assert_equal 0.75, outcome.run.cost
  end

  def assert_accounted(outcome)
    proposals = outcome.observations.first.fetch(:proposals)
    assert_equal([0, 1], proposals.map { |row| row[:attempt] })
    run = outcome.run
    assert_equal 0.5, run.cost
    assert_equal 80, run.summary[:usage]["output_tokens"]
  end

  def broken = ->(workspace) { place(workspace, "test/bad_test.rb", "abort 'public failure'\n") }

  def fix
    lambda do |workspace|
      File.delete(File.join(workspace.root, "test/bad_test.rb"))
      commit_file("notes", "fixed", message: "repair").call(workspace)
    end
  end

  def statuses(outcome) = reports(outcome).map { |entry| entry["exit_code"] }

  def reports(outcome)
    File.readlines(File.join(outcome.directory, "verification.jsonl")).map { |line| JSON.parse(line) }
  end

  def evaluate(repairs, *phases)
    @agent = RecordingAgent.new(*phases)
    runner = JezEval::Runner.new(agent: @agent, results: @directory, repairs:)
    runner.run_initial(@trial, scorecard: JezEval::Scorecard.new([]))
  end
end
