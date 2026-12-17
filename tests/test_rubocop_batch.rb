require "minitest/autorun"
require "tmpdir"
require "fileutils"
require_relative "../lib/ruby_quality"

class RubocopBatchTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir("jez-batch")
    FileUtils.mkdir_p(File.join(@root, "nested"))
    configure_root
    configure_nested
    @measure = RubyQuality::Measures::Rubocop.new(toolchain: RubyQuality::Toolchain.new(directory: @root))
  end

  def configure_root
    write(".rubocop.yml", <<~YAML)
      AllCops:
        DisabledByDefault: true
        Exclude:
          - ignored.rb
      Layout/SpaceAroundOperators:
        Enabled: true
    YAML
  end

  def configure_nested
    write("nested/.rubocop.yml", <<~YAML)
      AllCops:
        DisabledByDefault: true
      Style/StringLiterals:
        Enabled: true
    YAML
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_batch_matches_separate_checks_for_nested_excluded_and_historical_sources
    sources = ["nested/a b.rb", "ignored.rb", "top.rb"].map { |path| snapshot(path) }
    separate = sources.flat_map { |source| @measure.observe([source]) }
    assert_counts(separate)
    assert_equal separate, @measure.observe(sources)
    assert_equal separate.reverse, @measure.observe(sources.reverse)
  end

  def test_ratchet_reports_only_the_regression_under_its_original_path
    original = %w[first.rb second.rb].map { |path| snapshot(path) }
    changed = original.last.with(content: "a=1\nb=2\nc=3\n")
    current = [original.first, changed]
    findings = RubyQuality::Gate.named("ratchet").findings(@measure, current:, base: original)
    assert_regression(findings)
  end

  def test_a_later_configuration_error_fails_the_whole_batch
    write("nested/.rubocop.yml", "not: [valid")
    assert_raises(RubyQuality::ToolError) { @measure.observe([snapshot("top.rb"), snapshot("nested/file.rb")]) }
  end

  private

  def assert_regression(findings)
    assert_equal 1, findings.size
    finding = findings.first
    assert_equal "second.rb", finding.observation.path
    assert_equal [2, 3], [finding.before, finding.observation.value]
  end

  def assert_counts(observations)
    assert_equal ["nested/a b.rb", "top.rb"], observations.map(&:path)
    assert_equal [1, 2], observations.map(&:value)
  end

  def write(path, body) = File.write(File.join(@root, path), body)

  def snapshot(path)
    write(path, "# clean on disk\n")
    RubyQuality::Source.new(path:, content: %(first="hello"\nsecond=1\n))
  end
end
