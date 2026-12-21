require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

# How the Claude adapter invokes Claude Code.
class EvalClaudeTest < Minitest::Test
  include EvalSupport

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-eval-claude"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_claude_runs_headless_on_project_settings_only
    command, prompt = converse_once

    assert_equal "Build it.", prompt
    assert_equal %w[claude --print --setting-sources project], command.first(4)
    assert_includes command.each_cons(2).to_a, ["--model", "opus"]
    refute_includes command, "--resume"
  end

  def test_claude_allows_the_skills_gate_by_a_relative_path
    command, = converse_once

    assert_includes command, "Bash(.claude/skills/jez/exe/jez check:*)"
  end

  def test_claude_resumes_the_session_it_names
    command, = converse_once(session: "abc")

    assert_includes command.each_cons(2).to_a, ["--resume", "abc"]
  end

  def test_initial_and_resumed_turns_leave_shell_commands_alone
    [nil, "abc"].each do |session|
      command, = converse_once(session:)
      refute(command.any? { |argument| argument.start_with?("Bash(rtk") })
      assert_includes command, "Bash(rake)"
    end
    refute_path_exists File.join(@results, ".claude", "settings.json")
  end

  def test_a_success_subtype_with_an_error_does_not_count_as_success
    path = File.join(@results, "phase.jsonl")
    File.write(path, { type: "result", subtype: "success", is_error: true }.to_json)

    assert_equal "error", JezEval::Transcript.new(path).outcome
  end

  private

  def converse_once(session: nil)
    shell = RecordingShell.new
    claude = JezEval::Claude.new(model: "opus", budget: 2.0, shell:)
    workspace = JezEval::Workspace.new(root: @results)
    assert_equal "claude", claude.prepare(workspace)
    claude.converse("Build it.", workspace:,
                                 transcript: File.join(@results, "phase.jsonl"), session:)
    shell.commands.last
  end
end
