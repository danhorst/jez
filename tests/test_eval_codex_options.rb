require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

class EvalCodexOptionsTest < Minitest::Test
  include EvalSupport

  def test_cli_selects_a_driver_without_changing_the_fixture_matrix
    options = JezEval::Options.parse(%w[--agent codex --no-rtk --results output])
    default = JezEval::Options.parse([])
    assert_instance_of JezEval::Claude, default.agent(shell: RecordingShell.new)
    assert_instance_of JezEval::Codex, options.agent
    assert_equal labels(default), labels(options)
    assert_equal "output/codex", options.result_directory
  end

  def test_unknown_drivers_and_unsupported_budgets_are_usage_errors
    assert_raises(JezEval::UsageError) { JezEval::Options.parse(%w[--agent other]) }
    assert_raises(JezEval::UsageError) { JezEval::Options.parse(%w[--agent codex --budget 3]) }
  end

  def test_the_codex_probe_targets_the_codex_hook
    Dir.mktmpdir do |directory|
      path = File.join(directory, "rtk")
      File.write(path, "", perm: 0o755)
      shell = RecordingShell.new
      probe(directory, shell)
      assert_equal [[path, "hook", "codex", "--help"]], shell.probes
    end
  end

  def test_fixture_commands_do_not_inherit_the_codex_key
    previous = ENV.fetch("CODEX_API_KEY", nil)
    ENV["CODEX_API_KEY"] = "fixture-test"
    result = JezEval::Shell.new.run("ruby", "-e", 'exit !ENV.key?("CODEX_API_KEY")', chdir: Dir.pwd)
    assert result.success?, result.stderr
  ensure
    ENV["CODEX_API_KEY"] = previous
  end

  private

  def labels(options) = options.trials(JezEval::Catalog.new(FIXTURES)).map(&:label)

  def probe(directory, shell)
    previous = ENV.fetch("PATH")
    ENV["PATH"] = directory
    JezEval::Options.parse(%w[--agent codex]).agent(shell:)
  ensure
    ENV["PATH"] = previous
  end
end
