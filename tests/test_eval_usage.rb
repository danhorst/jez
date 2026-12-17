require "minitest/autorun"
require "tmpdir"
require "stringio"
require_relative "eval_support"

class EvalUsageTest < Minitest::Test
  include EvalSupport

  class UnmeteredAgent < EvalSupport::ScriptedAgent
    private

    def events(phase)
      super.tap { |records| records.last.delete(:usage) }
    end
  end

  class BusyAgent < EvalSupport::ScriptedAgent
    private

    def events(phase)
      super.tap { |records| records.last[:usage][:input_tokens] = 100_000 }
    end
  end

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-usage"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_token_limit_option_is_removed
    assert_raises(JezEval::UsageError) { JezEval::Options.parse(%w[--token-budget 30000]) }
    assert_equal 0.5, JezEval::Options.parse(%w[--budget 0.5]).budget
  end

  def test_large_counts_allow_approval_and_follow_up
    build = commit_reference("pragmatic-holds", "lib/holds.rb", message: "Build holds")
    agent = BusyAgent.new(phase("Plan"), phase("Done", build), phase("No changes."))
    summary = evaluate(agent, "pragmatic-holds")
    score = recorded_score(File.join(@results, "pragmatic-holds-none-1"))
    assert_equal "evaluated", score.fetch("follow_up")
    assert_equal 300_000, score.dig("usage", "input_tokens")
    assert_includes summary, "300060 uncached input, 90 cached input, 120 output"
    refute_includes summary, "per success"
  end

  def test_missing_counts_do_not_interrupt_the_next_trial
    agent = UnmeteredAgent.new(phase("First"), phase("Second"))
    summary = evaluate(agent, "precise-late-fee", "--runs", "2")
    assert_includes summary, "usage unavailable"
    assert_nil recorded_score(File.join(@results, "precise-late-fee-none-2")).fetch("tokens")
    manifest = JSON.parse(File.read(File.join(@results, "manifest.json")))
    refute manifest.fetch("agent").key?("token_budget")
  end

  private

  def evaluate(agent, name, *extra)
    output = StringIO.new
    cli = JezEval::Cli.new(stdout: output, agent:)
    assert_equal 0, cli.run(["--fixture", name, "--condition", "none", "--results", @results, *extra])
    output.string
  end
end
