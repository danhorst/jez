require "minitest/autorun"
require_relative "eval_support"

class EditRecoveryTest < Minitest::Test
  include EvalSupport

  EMPTY = "/bin/zsh -lc ''".freeze

  # Reproduce the successful but empty shell events from the shipping trial.
  class EmptyShell
    attr_reader :prompts

    def initialize
      @prompts = []
    end

    def run(*, stdin:, **)
      prompts << stdin
      events = [{ type: "thread.started", thread_id: "shipping" }, empty_command, empty_command,
                { type: "turn.completed", usage: { input_tokens: 80, cached_input_tokens: 30, output_tokens: 9 } }]
      JezEval::Shell::Result.new(events.map(&:to_json).join("\n"), "", 0)
    end

    private

    def empty_command
      { type: "item.completed", item: { type: "command_execution", command: EMPTY, exit_code: 0,
                                        aggregated_output: "irrelevant output" } }
    end
  end

  def setup
    @directory = File.realpath(Dir.mktmpdir("edit-recovery"))
  end

  def teardown = FileUtils.remove_entry(@directory)

  def test_empty_invocation_survives_a_final_message
    hint = hint_for(command(EMPTY), { type: "agent_message", text: "done" })
    assert_includes hint, "apply_patch"
    assert_includes hint, "git diff HEAD"
    assert_includes hint_for(command('/bin/bash -c " "')), "empty"
  end

  def test_a_later_edit_or_nonempty_command_supersedes_the_hint
    assert_nil hint_for(command(EMPTY), { type: "file_change", status: "completed" })
    assert_nil hint_for(command(EMPTY), command("/bin/zsh -lc 'git diff'"))
    assert_nil hint_for(command("echo ''"))
  end

  def test_output_and_prose_are_never_treated_as_shell_commands
    assert_nil hint_for(command("git status").merge(aggregated_output: EMPTY))
    assert_nil hint_for({ type: "agent_message", text: EMPTY })
    assert_nil JezEval::RepairPlan.edit_hint(nil)
  end

  def test_empty_shell_does_not_buy_an_extra_attempt
    shell = EmptyShell.new
    outcome = attempt(shell)
    refute outcome.ready_for_follow_up?
    assert_approval_and_repair(shell.prompts)
    assert_equal 50, outcome.run.tokens.uncached_input
  end

  private

  def command(text) = { type: "command_execution", command: text, exit_code: 0, aggregated_output: "" }

  def hint_for(*items)
    path = File.join(@directory, "turn.jsonl")
    events = items.map { |item| JSON.generate(type: "item.completed", item:) }
    File.write(path, events.join("\n"))
    turn = JezEval::CodexTranscript.new(path, session: "thread", exit_code: 0)
    JezEval::RepairPlan.edit_hint(turn)
  end

  def attempt(shell)
    trial = JezEval::Trial.new(fixture("progressive-shipping"), JezEval::Conditions::WithoutSkill.new, 1)
    agent = JezEval::Codex.new(model: "luna", structural_model: "sol", shell:)
    runner = JezEval::Runner.new(agent:, results: @directory, repairs: 2)
    runner.run_initial(trial, scorecard: JezEval::Scorecard.new([]))
  end

  def assert_approval_and_repair(prompts)
    assert_equal 3, prompts.size
    assert_equal JezEval::Runner::APPROVAL, prompts[1]
    assert_recovery(prompts.last)
  end

  def assert_recovery(prompt)
    assert_includes prompt, "apply_patch"
    assert_includes prompt, "Public examples failed"
    refute_includes prompt, "irrelevant output"
    assert_operator prompt.size, :<=, 3000
  end
end
