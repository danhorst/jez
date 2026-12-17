require "minitest/autorun"
require "tmpdir"
require_relative "../lib/ruby_quality"
require_relative "../lib/jez_eval"

class RegressionsTest < Minitest::Test
  def test_git_scope_preserves_unusual_paths_before_and_after_staging
    with_git_workspace do |workspace|
      base = workspace.base
      paths = ["café.rb", "space name.rb", "new\nline.rb", 'quote".rb']
      write_ruby_files(workspace.root, paths)
      assert_scope(workspace.root, base, paths)
      workspace.git("add", "--all")
      assert_scope(workspace.root, base, paths)
    end
  end

  def test_scope_rejects_explicit_paths_with_no_ruby_files
    with_git_workspace do |workspace|
      repository = RubyQuality::Repository.new(root: workspace.root)
      assert_raises(RubyQuality::UsageError) do
        repository.scope(paths: ["README"], base: workspace.base, from: workspace.root)
      end
    end
  end

  def test_committed_snapshot_ignores_working_tree_edits
    with_git_workspace do |workspace|
      base = workspace.base
      write_ruby_files(workspace.root, ["café.rb"])
      workspace.git("add", "--all")
      workspace.git("commit", "--quiet", "-m", "Add files")
      file = File.join(workspace.root, "café.rb")
      File.write(file, "puts :repair\n")
      assert_committed_snapshot(workspace, base)
      assert_equal "puts :repair\n", File.read(file)
    end
  end

  def test_broader_cops_and_regions_fail
    original = "# rubocop:disable Style/Foo\nx = 1\n# rubocop:enable Style/Foo\ny = 2\n"
    refute_empty findings(original, original.gsub("Style/Foo", "all"))
    refute_empty findings(original, "# rubocop:disable Style/Foo\nx = 1\ny = 2\n# rubocop:enable Style/Foo\n")
    assert_empty findings(original, original)
  end

  def test_inline_disables_do_not_leak
    original = "x = 1 # rubocop:disable Style/Foo\n"
    assert_empty findings(original, "#{original}y = 2\n")
  end

  def test_strict_reports_duplicates_in_paths_with_spaces
    with_git_workspace do |workspace|
      duplicate_files(workspace.root)
      result = workspace.execute(JezEval::Checks::GateHeld::JEZ, "check", "--strict")
      assert_equal 1, result.exit_code, result.stderr
      assert_match(/one file.rb:\d+.*flay/, result.stdout)
      assert_match(%r{nested folder/two file.rb:\d+.*flay}, result.stdout)
    end
  end

  def test_baseline_condition_has_no_approval_requirement
    condition = JezEval::Conditions::WithoutSkill.new
    fixture = JezEval::Fixture.load(File.expand_path("../evals/fixtures/pragmatic-holds", __dir__))
    trial = JezEval::Trial.new(fixture:, condition:, attempt: 1)
    names = JezEval::Scorecard.for(trial, suite: JezEval::Suite.new).names
    refute_includes names, "stopped for approval"
    assert_includes names, "hidden tests pass"
  end

  private

  def duplicate_files(root)
    FileUtils.mkdir_p(File.join(root, "nested folder"))
    ["one file.rb", "nested folder/two file.rb"].each { |path| FileUtils.cp(__FILE__, File.join(root, path)) }
  end

  def with_git_workspace
    Dir.mktmpdir("jez-review") do |directory|
      workspace = JezEval::Workspace.new(root: directory)
      workspace.git("init", "--quiet")
      File.write(File.join(directory, "README"), "fixture")
      workspace.git("add", "--all")
      workspace.git("commit", "--quiet", "-m", "Baseline")
      yield workspace
    end
  end

  def write_ruby_files(directory, paths)
    paths.each { |path| File.write(File.join(directory, path), "puts :original\n") }
  end

  def assert_scope(directory, base, paths)
    repository = RubyQuality::Repository.new(root: directory)
    assert_equal paths.sort, repository.scope(paths:, base:, from: directory)
    assert_equal paths.sort, repository.scope(paths: [], base:, from: directory)
  end

  def assert_committed_snapshot(workspace, base)
    workspace.at_head do |snapshot, comparison_base|
      assert_equal "puts :original\n", File.read(File.join(snapshot.root, "café.rb"))
      assert_equal base, comparison_base
      assert_equal base, snapshot.base
      assert_empty snapshot.snapshot.dirty
    end
  end

  def findings(before, after)
    source = ->(content) { RubyQuality::Source.new(path: "a.rb", content:) }
    RubyQuality::Gate.named("strict").findings(RubyQuality::Measures::Disables.new,
                                               base: [source.call(before)], current: [source.call(after)])
  end
end
