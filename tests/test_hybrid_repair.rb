require "minitest/autorun"
require_relative "eval_support"

class HybridRepairTest < Minitest::Test
  include EvalSupport

  FLAGS = %w[--agent codex --model luna --structural-model sol --verify].freeze
  FINDING = { path: "lib/holds.rb", measure: "flog", context: "place", message: "complex", details: [] }.freeze

  # Each public report represents a distinct proposal. The second has a test regression.
  class Checks
    def initialize(tree)
      @tree = tree
      @statuses = %w[passed failed passed]
    end

    def measure(_workspace, outcome)
      status = @statuses.shift
      { tests: { status: }, diagnostics: [{ findings: [FINDING] }], dirty: [status], tree: @tree, outcome:,
        exit_code: 1 }
    end
  end

  # Capture model selection independently of the rollout's observed name.
  class Shell
    attr_reader :calls

    def initialize
      @calls = []
    end

    def run(*argv, **)
      calls << argv
      usage = { input_tokens: calls.length * 100, cached_input_tokens: 10, output_tokens: 20 }
      events = [{ type: "thread.started", thread_id: "thread" }, { type: "turn.completed", usage:, model: "resolved" }]
      JezEval::Shell::Result.new(events.map(&:to_json).join("\n"), "", 0)
    end
  end

  def test_requires_an_explicit_codex_implementation_model_and_available_repairs
    [%w[--agent claude --verify --model luna], %w[--agent codex --verify],
     %w[--agent codex --model luna], %w[--agent codex --model luna --repairs 0]].each do |args|
      assert_raises(JezEval::UsageError) { JezEval::Options.parse([*args, "--structural-model", "sol"]) }
    end
  end

  def test_single_model_runs_keep_their_driver
    primary = JezEval::Codex.new(model: "luna", structural_model: "sol")
    specialist = primary.structural_agent
    refute_same primary, specialist
    assert_same specialist, specialist.structural_agent
  end

  def test_examples_must_be_present_and_green
    refute route(nil)
    refute route("unmeasured")
    refute route("failed")
    assert route("passed")
  end

  def test_only_outstanding_structural_findings_qualify
    examples = "passed"
    style = FINDING.merge(measure: "rubocop Layout/LineLength")
    refute route(examples, [])
    refute route(examples, [style, FINDING.merge(exception: true)])
    assert route(examples, [style, FINDING])
  end

  def test_switches_back_on_regression_without_resetting_the_repair_limit_or_usage
    Dir.mktmpdir do |directory|
      shell = Shell.new
      options = JezEval::Options.parse(FLAGS)
      result, verdicts = exercise(options.agent(shell:), directory, options.repairs)
      assert_enforcement(result, verdicts)
      assert_routing(shell.calls)
      assert_budget(directory)
      assert_manifest(options, result, directory)
    end
  end

  private

  def assert_enforcement(result, verdicts)
    assert_equal "failed", verdicts.first.status
    assert_equal 290, result.tokens.uncached_input
  end

  def assert_budget(directory)
    first, last = Dir[File.join(directory, "repair-initial-*.txt")].map { |path| File.read(path) }
    assert_includes first, "Repair turns left including this one: 2"
    assert_includes last, "Final repair turn"
    assert_includes last, "first divergence"
  end

  def assert_routing(calls)
    assert_equal(%w[luna sol luna], calls.map { |args| args[args.index("--model") + 1] })
    calls.drop(1).each { |args| assert_equal %w[resume thread -], args.last(3) }
  end

  def route(status, findings = [FINDING])
    examples = { status:, text: "fixture" } if status
    JezEval::RepairPlan.new.request(examples:, tests: { status: "passed" }, diagnostics: [{ findings: }]).structural
  end

  def exercise(agent, directory, limit)
    trial = JezEval::Trial.new(fixture: fixture("pragmatic-holds"), condition: JezEval::Conditions::WithoutSkill.new,
                               attempt: 1)
    workspace = trial.prepare_workspace(directory, shell: JezEval::Shell.new)
    agent.prepare(workspace)
    initial = agent.converse("build", workspace:, transcript: File.join(directory, "initial.jsonl"))
    submission = JezEval::Run.new(trial, workspace, [initial], nil)
    JezEval::Repair.new(agent, directory, "initial").perform(submission, checks(submission), limit)
  end

  def checks(submission)
    workspace = submission.workspace
    FileUtils.cp_r(File.join(submission.fixture.directory, "reference", "."), workspace.root)
    workspace.git("add", "--all")
    Checks.new(workspace.git("write-tree").strip)
  end

  def record_manifest(options, result, directory)
    manifest = JezEval::Manifest.new(directory)
    manifest.start(options, [result.trial])
    manifest.record(JezEval::Outcome.new(result, [], directory, "codex"))
    JSON.parse(File.read(File.join(directory, "manifest.json")))
  end

  def assert_manifest(options, result, directory)
    data = record_manifest(options, result, directory)
    assert_equal "sol", data.dig("agent", "structural_model")
    phases = data.dig("trials", result.trial.label, "phases")
    assert_equal(%w[luna sol luna], phases.map { |phase| phase["requested_model"] })
    assert_equal ["resolved"], phases[1]["models"]
  end
end
