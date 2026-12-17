require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

class EvalCodexTest < Minitest::Test
  include EvalSupport

  # A local Codex process with a two-phase response and cumulative token reporting.
  class CodexShell
    attr_reader :calls

    def initialize(exit_code: 0)
      @exit_code = exit_code
      @calls = []
    end

    def run(*argv, stdin:, chdir:, env:)
      @calls << { argv:, stdin:, chdir:, env: }
      JezEval::Shell::Result.new(events.map(&:to_json).join("\n"), "", @exit_code)
    end

    private

    def usage
      { input_tokens: calls.size * 12, cached_input_tokens: 4, output_tokens: 9, reasoning_output_tokens: 2 }
    end

    def events
      [{ type: "thread.started", thread_id: "thread-1" }, { type: "turn.started" },
       { type: "item.completed", item: { type: "command_execution", aggregated_output: "Mode: precise" } },
       { type: "item.completed", item: { type: "agent_message", text: "Mode: pragmatic" } },
       { type: "turn.completed", usage: }]
    end
  end

  def setup
    @results = File.realpath(Dir.mktmpdir("jez codex"))
    @shell = CodexShell.new
    @options = JezEval::Options.parse(["--agent", "codex", "--no-rtk", "--model", "example", "--results", @results])
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_resumes_the_same_thread_in_the_trial_home
    attempt
    initial, resumed = @shell.calls
    assert_equal JezEval::Runner::APPROVAL, resumed[:stdin]
    assert_equal %w[resume thread-1 -], resumed[:argv].last(3)
    assert_equal initial[:env]["CODEX_HOME"], resumed[:env]["CODEX_HOME"]
    assert_initial_command(initial)
  end

  def test_cumulative_tokens_and_unknown_cost_are_recorded
    outcome = attempt
    score = recorded_score(outcome.directory)
    assert_equal "codex", score.fetch("agent")
    assert_nil score.fetch("cost_usd")
    assert_tokens(score)
    refute score.fetch("rtk")
    assert_includes JezEval::Summary.new([outcome]).to_s, "cost unavailable"
  end

  def test_only_agent_messages_count_and_skill_discovery_is_unmeasured
    run = attempt.run
    assert_equal "Mode: pragmatic", run.transcripts.first.text
    assert JezEval::Checks::ModeDeclared.new("pragmatic").call(run).passed
    assert_equal "unmeasured", JezEval::Checks::SkillTriggered.new.call(run).status
  end

  def test_a_failed_first_turn_does_not_receive_approval
    @shell = CodexShell.new(exit_code: 1)
    outcome = attempt
    refute outcome.successful?
    assert_equal([outcome.run.fixture.task], @shell.calls.map { |call| call.fetch(:stdin) })
  end

  def test_failed_or_incomplete_streams_do_not_count_as_completed
    assert_equal "error", transcript("turn.failed").outcome
    assert_equal "error", transcript("turn.completed", exit_code: 1).outcome
    assert_equal "no result", transcript("turn.started").outcome
  end

  def test_installs_only_the_committed_skill_and_both_codex_hooks
    trial = invoked_trial
    assert_equal "$jez #{trial.fixture.task}", trial.prompt
    workspace = trial.prepare_workspace(@results, shell: JezEval::Shell.new)
    hook = JezEval::RtkHook.new("rtk hook codex")
    assert JezEval::Codex.new(rtk_hook: hook).prepare(workspace).fetch(:rtk)
    assert_installed_skill(workspace)
    assert_hooks
  end

  private

  def invoked_trial
    options = JezEval::Options.parse(%w[--agent codex --condition skill@HEAD --invoke])
    options.trials(JezEval::Catalog.new(FIXTURES)).first
  end

  def assert_tokens(score)
    assert_equal 24, score.dig("usage", "input_tokens")
    assert_equal 4, score.dig("usage", "cached_input_tokens")
    assert_equal({ "uncached_input" => 20, "cached_input" => 4, "output" => 9 }, score.fetch("tokens"))
  end

  def attempt
    runner = JezEval::Runner.new(agent: @options.agent(shell: @shell), results: @options.result_directory)
    trial = JezEval::Trial.new(fixture("pragmatic-holds"), JezEval::Conditions::WithoutSkill.new, 1)
    runner.run_initial(trial, scorecard: JezEval::Scorecard.new([JezEval::Checks::Completed.new]))
  end

  def assert_initial_command(call)
    argv = call.fetch(:argv)
    assert_equal %w[codex exec --json], argv.first(3)
    assert_includes argv.each_cons(2).to_a, %w[--model example]
    assert_includes argv.each_cons(2).to_a, %w[--sandbox workspace-write]
    refute_includes argv, "--dangerously-bypass-hook-trust"
    refute_equal Dir.home, call.dig(:env, "HOME")
  end

  def transcript(event, exit_code: 0)
    path = File.join(@results, "turn.jsonl")
    File.write(path, "noise\n#{JSON.generate(type: event)}\n")
    JezEval::CodexTranscript.new(path, session: "thread-1", exit_code:)
  end

  def assert_installed_skill(workspace)
    skill = File.join(workspace.root, ".agents", "skills", "jez")
    assert_path_exists File.join(skill, "SKILL.md")
    refute_path_exists File.join(skill, "evals")
    refute_path_exists File.join(skill, "tests")
    refute_path_exists File.join(workspace.root, ".claude")
    assert_empty workspace.snapshot.dirty
  end

  def assert_hooks
    hooks = JSON.parse(File.read(File.join(@results, "codex-home", "hooks.json"))).fetch("hooks")
    assert_equal "rtk hook codex", hooks.dig("PreToolUse", 0, "hooks", 0, "command")
    assert_equal "^apply_patch$", hooks.dig("PostToolUse", 0, "matcher")
    command = hooks.dig("PostToolUse", 0, "hooks", 0, "command")
    assert_path_exists Shellwords.split(command).first
  end
end
