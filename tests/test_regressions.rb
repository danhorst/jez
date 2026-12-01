require "minitest/autorun"
require "tmpdir"
require_relative "../lib/ruby_quality"
require_relative "../lib/jez_eval"

class RegressionsTest < Minitest::Test
  def test_git_paths_and_committed_snapshots
    Dir.mktmpdir("jez-review") do |directory|
      workspace = JezEval::Workspace.new(root: directory)
      workspace.git("init", "--quiet")
      File.write(File.join(directory, "README"), "fixture")
      workspace.git("add", "--all")
      workspace.git("commit", "--quiet", "-m", "Baseline")
      base = workspace.base
      paths = ["café.rb", "space name.rb", "new\nline.rb", 'quote".rb']
      paths.each { |path| File.write(File.join(directory, path), "puts :original\n") }
      repository = RubyQuality::Repository.new(root: directory)
      assert_equal paths.sort, repository.scope(paths:, base:, from: directory)
      assert_equal paths.sort, repository.scope(paths: [], base:, from: directory)
      workspace.git("add", "--all")
      assert_equal paths.sort, repository.scope(paths: [], base:, from: directory)
      assert_raises(RubyQuality::UsageError) { repository.scope(paths: ["README"], base:, from: directory) }
      workspace.git("commit", "--quiet", "-m", "Add files")
      File.write(File.join(directory, paths.first), "puts :repair\n")
      workspace.at_commit("HEAD") do |snapshot|
        assert_equal "puts :original\n", File.read(File.join(snapshot.root, paths.first))
        assert_equal base, snapshot.base
        assert_empty snapshot.snapshot.dirty
      end
      assert_equal "puts :repair\n", File.read(File.join(directory, paths.first))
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

  class GateWorkspace
    attr_reader :commands, :revision

    def initialize
      @commands = []
    end

    def base = "baseline"

    def at_commit(revision)
      @revision = revision
      yield self
    end

    def changed(filter:) = filter == "A" ? ["new.rb", "README.md"] : ["old.rb"]

    def execute(*arguments)
      @commands << arguments
      RubyQuality::Shell::Result.new(stdout: "", stderr: "", exit_code: 0)
    end
  end

  def test_quality_checks_combine_matching_gates_on_a_committed_snapshot
    workspace = GateWorkspace.new
    run = Struct.new(:workspace).new(workspace)
    policy = Struct.new(:added, :modified).new("strict", "strict")
    assert JezEval::Checks::GateHeld.new(policy).call(run).passed
    assert_equal "HEAD", workspace.revision
    assert_equal 1, workspace.commands.size
    assert_equal ["check", "--strict", "--base", "baseline", "new.rb", "old.rb"], workspace.commands.first.drop(1)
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

  def findings(before, after)
    source = ->(content) { RubyQuality::Source.new(path: "a.rb", content:) }
    RubyQuality::Gate.named("strict").findings(RubyQuality::Measures::Disables.new,
                                               base: [source.call(before)], current: [source.call(after)])
  end
end
