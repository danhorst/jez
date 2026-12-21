require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "eval_support"

class EvalManifestTest < Minitest::Test
  include EvalSupport

  # Answers both drivers without contacting either model service.
  class AgentShell
    def run(*, env:, **)
      events = env.key?("CODEX_HOME") ? codex(env.fetch("CODEX_HOME")) : claude
      JezEval::Shell::Result.new(events.map(&:to_json).join("\n"), "", 0)
    end

    private

    def claude
      [{ type: "assistant", session_id: "session", message: { model: "resolved-claude", content: [] } },
       { type: "result", subtype: "success", result: "private text", modelUsage: { "resolved-claude" => {} } }]
    end

    def codex(home)
      directory = File.join(home, "sessions", "year")
      FileUtils.mkdir_p(directory)
      event = { type: "turn_context", payload: { model: "resolved-codex", instructions: "private text" } }
      File.write(File.join(directory, "rollout-date-thread.jsonl"), event.to_json)
      [{ type: "thread.started", thread_id: "thread" }, { type: "turn.completed" }]
    end
  end

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-manifest"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_both_drivers_keep_their_own_manifest_and_observed_models
    claude = evaluate("claude", "--budget", "2")
    codex = evaluate("codex")
    assert_equal 2, claude.dig("agent", "budget_usd_per_phase")
    assert_nil codex.dig("agent", "budget_usd_per_phase")
    assert_driver(claude, "claude")
    assert_driver(codex, "codex")
    assert_equal claude.fetch("fixtures"), codex.fetch("fixtures")
    assert_equal claude, read_manifest(@results)
  end

  def test_an_existing_manifest_is_never_overwritten
    path = File.join(@results, "manifest.json")
    File.write(path, "original")
    assert_equal 2, run_scripted
    assert_equal "original", File.read(path)
  end

  def test_an_existing_trial_is_rejected_before_any_trial_starts
    Dir.mkdir(File.join(@results, "precise-late-fee-none-2"))
    assert_equal 2, run_scripted("--runs", "2")
    refute_path_exists File.join(@results, "precise-late-fee-none-1")
  end

  def test_duplicate_trial_labels_are_rejected
    assert_equal 2, run_scripted("--condition", "none")
    refute_path_exists File.join(@results, "manifest.json")
  end

  def test_failed_launch_keeps_the_plan_and_completed_trials
    agent = ScriptedAgent.new(phase("done"), phase("stop", ->(_) { raise JezEval::ToolError, "stopped" }))
    assert_equal 2, run_scripted("--runs", "2", agent:)
    trials = read_manifest(@results).fetch("trials")
    assert_equal "success", trials.dig("precise-late-fee-none-1", "phases", 0, "outcome")
    refute trials.fetch("precise-late-fee-none-2").key?("phases")
  end

  private

  def evaluate(driver, *flags)
    args = ["--agent", driver, "--model", "alias", *flags]
    agent = JezEval::Options.parse(args).agent(shell: AgentShell.new)
    assert_equal 0, run_scripted(*args, agent:)
    read_manifest(JezEval::Options.parse([*args, "--results", @results]).result_directory)
  end

  def run_scripted(*args, agent: ScriptedAgent.new)
    cli = JezEval::Cli.new(stdout: StringIO.new, stderr: StringIO.new, agent:)
    cli.run(["--fixture", "precise-late-fee", "--condition", "none", "--results", @results, *args])
  end

  def read_manifest(directory)
    text = File.read(File.join(directory, "manifest.json"))
    refute_includes text, "private text"
    JSON.parse(text)
  end

  def assert_driver(manifest, driver)
    assert_equal driver, manifest.dig("agent", "name")
    assert_equal "alias", manifest.dig("agent", "requested_model")
    assert_equal 2, manifest.fetch("schema_version")
    refute manifest.fetch("agent").key?("rtk")
    assert_trial(manifest.fetch("trials").fetch("precise-late-fee-none-1"), driver)
  end

  def assert_trial(trial, driver)
    refute trial.key?("rtk")
    assert_nil trial.fetch("skill_commit")
    assert_equal ["resolved-#{driver}"], trial.dig("phases", 0, "models")
  end
end
