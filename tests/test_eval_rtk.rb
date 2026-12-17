require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

class EvalRtkTest < Minitest::Test
  include EvalSupport

  def setup
    @results = File.realpath(Dir.mktmpdir("jez rtk"))
    @shell = RecordingShell.new
    @executable = File.join(@results, "rtk")
    File.write(@executable, "")
    File.chmod(0o755, @executable)
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_rtk_merges_once_without_replacing_existing_hooks
    workspace = workspace_with_hooks
    agent = configured_agent
    2.times { agent.prepare(workspace) }

    hooks = hooks_in(workspace)
    assert_equal [{ "matcher" => "Edit" }], hooks.fetch("PostToolUse")
    assert_equal(%w[Read Bash], hooks.fetch("PreToolUse").map { |group| group.fetch("matcher") })
    assert_hook_command(hooks)
    assert_empty workspace.snapshot.dirty
  end

  def test_one_probe_prepares_every_trial_including_the_no_skill_condition
    runner = JezEval::Runner.new(agent: configured_agent, results: @results)
    [1, 2].each { |attempt| assert_rtk_trial(run_trial_without_skill(runner, attempt)) }
    assert_equal [[@executable, "hook", "claude", "--help"]], @shell.probes
  end

  def test_rewritten_commands_are_allowed_in_resumed_sessions
    runner = JezEval::Runner.new(agent: configured_agent, results: @results)
    run_trial_without_skill(runner, 1)
    command = @shell.last_command
    assert_includes command, "--resume"
    assert_includes command, "Bash(rtk rake:*)"
    assert_includes command, "Bash(rtk read:*)"
  end

  def test_disabled_rtk_skips_the_probe_and_permissions
    agent = configured_agent("--no-rtk")
    assert_empty @shell.commands
    assert_without_rtk(agent)
  end

  def test_a_missing_executable_skips_the_probe
    File.chmod(0o644, @executable)
    agent = configured_agent
    assert_empty @shell.commands
    assert_without_rtk(agent)
  end

  def test_an_incompatible_hook_is_omitted
    @shell = RecordingShell.new(probe_status: 1)
    assert_without_rtk(configured_agent)
  end

  private

  def configured_agent(*flags)
    previous = ENV.fetch("PATH")
    ENV["PATH"] = @results
    JezEval::Options.parse(flags).agent(shell: @shell)
  ensure
    ENV["PATH"] = previous
  end

  def run_trial_without_skill(runner, attempt)
    trial = JezEval::Trial.new(fixture("pragmatic-holds"), JezEval::Conditions::WithoutSkill.new, attempt)
    runner.run_initial(trial, scorecard: JezEval::Scorecard.new([JezEval::Checks::Completed.new]))
  end

  def assert_rtk_trial(outcome)
    assert_hook_command(hooks_in(outcome.run.workspace))
    assert recorded_score(outcome.directory).fetch("rtk")
    assert_empty outcome.run.uncommitted_changes
  end

  def assert_without_rtk(agent)
    runner = JezEval::Runner.new(agent:, results: @results)
    outcome = run_trial_without_skill(runner, 1)
    refute recorded_score(outcome.directory).fetch("rtk")
    refute_path_exists File.join(outcome.run.workspace.root, ".claude", "settings.json")
    refute_includes @shell.last_command, "Bash(rtk rake:*)"
  end

  def workspace_with_hooks
    workspace = JezEval::Workspace.create(fixture("precise-late-fee"), root: File.join(@results, "workspace"))
    directory = File.join(workspace.root, ".claude")
    FileUtils.mkdir_p(directory)
    hooks = { PostToolUse: [{ matcher: "Edit" }], PreToolUse: [{ matcher: "Read" }] }
    File.write(File.join(directory, "settings.json"), JSON.generate(hooks:))
    workspace
  end

  def hooks_in(workspace)
    JSON.parse(File.read(File.join(workspace.root, ".claude", "settings.json"))).fetch("hooks")
  end

  def assert_hook_command(hooks)
    command = hooks.fetch("PreToolUse").last.dig("hooks", 0, "command")
    assert_equal [@executable, "hook", "claude"], Shellwords.split(command)
  end
end
