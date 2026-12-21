require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "eval_support"

# The command line, and how conditions prepare a workspace.
class EvalCliTest < Minitest::Test
  include EvalSupport

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-eval-cli"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_conditions_default_to_none_and_the_committed_skill
    options = JezEval::Options.parse([])

    assert_equal %w[none skill@HEAD], options.conditions.map(&:name)
  end

  def test_removed_shell_filter_flag_is_a_usage_error
    error = assert_raises(JezEval::UsageError) { JezEval::Options.parse(["--no-rtk"]) }
    assert_includes error.message, "invalid option"
    refute_includes JezEval::Options::BANNER, "rtk"
  end

  def test_invoke_names_the_skill_only_in_skill_conditions
    options = JezEval::Options.parse(%w[--invoke --condition none --condition skill@main])

    assert_equal %w[none skill@main+invoke], options.conditions.map(&:name)
    assert_equal "/jez Fix it.", options.conditions.last.prompt("Fix it.")
  end

  def test_an_unknown_condition_is_a_usage_error
    status, _output, errors = run_cli("--condition", "lenient")

    assert_equal 2, status
    assert_match "unknown condition lenient", errors
  end

  def test_a_batch_reports_progress_and_a_summary
    build = commit_reference("pragmatic-holds", "lib/holds.rb", message: "Build holds")
    agent = ScriptedAgent.new(phase("Mode: pragmatic"), phase("Done.", build), phase("No changes."))

    status, output, = run_cli("--fixture", "pragmatic-holds", "--condition", "none", agent:)

    assert_equal 0, status
    assert_match "pragmatic-holds-none-1  ", output
    assert_match "Results: #{@results}", output
    assert_match(%r{follow-up success +0/1 eligible}, output)
  end

  def test_a_skill_condition_installs_the_committed_skill_outside_the_agents_commits
    workspace = skill_workspace

    assert_path_exists File.join(skill_in(workspace), "SKILL.md")
    refute_path_exists File.join(skill_in(workspace), "evals")
    refute_path_exists File.join(skill_in(workspace), "tests")
    assert_empty workspace.snapshot.dirty
  end

  def test_a_skill_condition_wires_a_working_ratchet_hook
    workspace = skill_workspace
    hook = JSON.parse(File.read(File.join(workspace.root, ".claude", "settings.json")))
               .dig("hooks", "PostToolUse", 0, "hooks", 0, "command")

    assert_equal File.join(skill_in(workspace), "hooks", "ruby-ratchet"), hook
    assert ratchet(workspace).success?, "the installed jez check should run in the workspace"
  end

  private

  def run_cli(*argv, agent: nil)
    stdout = StringIO.new
    stderr = StringIO.new
    status = JezEval::Cli.new(stdout:, stderr:, agent:).run([*argv, "--results", @results])
    [status, stdout.string, stderr.string]
  end

  def skill_workspace
    workspace = JezEval::Workspace.create(fixture("pragmatic-holds"), root: File.join(@results, "workspace"))
    JezEval::Conditions.parse("skill@HEAD").prepare(workspace)
    workspace
  end

  def skill_in(workspace) = File.join(workspace.root, ".claude", "skills", "jez")

  def ratchet(workspace)
    root = workspace.root
    JezEval::Shell.new.run(File.join(skill_in(workspace), "exe", "jez"), "check",
                           chdir: root, env: JezEval::Suite.trusting(root))
  end
end
