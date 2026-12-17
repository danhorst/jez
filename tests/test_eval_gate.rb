require "minitest/autorun"
require_relative "eval_support"

class EvalGateTest < Minitest::Test
  class GateWorkspace
    CHANGES = { "A" => ["new.rb", "README.md"].freeze, "M" => ["old.rb"].freeze }.freeze

    attr_reader :commands, :snapshot_checked

    def initialize
      @commands = []
    end

    def at_head
      @snapshot_checked = true
      yield self, "baseline"
    end

    def changed(filter:) = CHANGES.fetch(filter)

    def execute(*arguments)
      @commands << arguments
      RubyQuality::Shell::Result.new(stdout: "", stderr: "", exit_code: 0)
    end
  end

  def test_quality_checks_combine_matching_gates_on_a_committed_snapshot
    workspace = GateWorkspace.new
    assert check_gate(workspace, "strict").passed
    assert workspace.snapshot_checked
    commands = workspace.commands.map { |args| args.drop(1) }
    assert_equal [%w[check --strict --base baseline new.rb old.rb]], commands
  end

  def test_a_missing_executable_is_unmeasured
    workspace = GateWorkspace.new
    workspace.define_singleton_method(:execute) { |*| raise JezEval::ToolError, "missing executable" }
    result = check_gate(workspace, "strict")
    assert_equal "unmeasured", result.to_h.fetch(:status)
    assert_equal "strict: missing executable", result.detail
  end

  def test_a_tool_error_keeps_other_findings_but_leaves_the_gate_unmeasured
    workspace = GateWorkspace.new
    workspace.define_singleton_method(:execute) do |*args|
      next RubyQuality::Shell::Result.new("duplication", "", 1) if args.include?("--strict")

      RubyQuality::Shell::Result.new("", "missing tool", 2)
    end
    result = check_gate(workspace, "ratchet")
    assert_equal "unmeasured", result.status
    assert_nil result.passed
    assert_equal "strict: duplication\nratchet: missing tool", result.detail
  end

  private

  def check_gate(workspace, modified)
    policy = JezEval::GatePolicy.new("strict", modified)
    JezEval::Checks::GateHeld.new(policy).call(Struct.new(:workspace).new(workspace))
  end
end
