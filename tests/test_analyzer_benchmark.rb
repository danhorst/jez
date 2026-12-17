require "minitest/autorun"
require_relative "../scripts/benchmark_analyzers"

class AnalyzerBenchmarkTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir("jez-benchmark-test")
    fixture = JezEval::Fixture.load(AnalyzerBenchmark::Workload::FIXTURE)
    @workspace = JezEval::Workspace.create(fixture, root: @root)
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_one_tracked_file_measures_both_revisions_only_in_ratchet
    path = "test/checkout_test.rb"
    ratchet = AnalyzerBenchmark::Check.new(@root).run([path])
    strict = AnalyzerBenchmark::Check.new(@root).run(["--strict", path])
    assert_calls(ratchet, { "rubocop" => 2, "reek" => 2, "flog" => 2 })
    assert_calls(strict, { "rubocop" => 1, "reek" => 1, "flog" => 1, "flay" => 1 })
  end

  def test_multiple_files_share_one_rubocop_process_per_revision
    File.write(File.join(@root, "empty.rb"), "# clean\n")
    @workspace.git("add", "empty.rb")
    @workspace.git("commit", "-qm", "Add second clean source")
    paths = %w[test/checkout_test.rb empty.rb]
    ratchet = AnalyzerBenchmark::Check.new(@root).run(paths)
    strict = AnalyzerBenchmark::Check.new(@root).run(["--strict", *paths])
    counts = [ratchet, strict].map { |sample| sample.dig(:calls, "rubocop") }
    assert_equal [2, 1], counts
  end

  def test_an_invalid_scope_cannot_produce_a_fast_sample
    assert_raises(RubyQuality::ToolError) { AnalyzerBenchmark::Check.new(@root).run(["missing.rb"]) }
  end

  private

  def assert_calls(sample, expected)
    assert_equal expected, sample.fetch(:calls).except("git")
    assert_equal sample.fetch(:calls).keys, sample.fetch(:times).keys
    assert_operator sample.fetch(:seconds), :>=, sample.fetch(:times).values.sum
  end
end
