require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

# How the Claude adapter invokes Claude Code.
class EvalClaudeTest < Minitest::Test
  # Records each command and answers with a canned stream-json transcript.
  class RecordingShell
    attr_reader :commands

    def initialize
      @commands = []
    end

    def run(*argv, stdin:, **)
      @commands << [argv, stdin]
      transcript = { type: "result", subtype: "success", session_id: "abc", result: "ok" }.to_json
      JezEval::Shell::Result.new(stdout: transcript, stderr: "", exit_code: 0)
    end
  end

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

  private

  def converse_once(session: nil)
    shell = RecordingShell.new
    claude = JezEval::Claude.new(model: "opus", budget: 2.0, shell:)
    claude.converse("Build it.", workspace: JezEval::Workspace.new(root: @results),
                                 transcript: File.join(@results, "phase.jsonl"), session:)
    shell.commands.last
  end
end
