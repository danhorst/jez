require "minitest/autorun"
require "tmpdir"
require_relative "eval_support"

class EvalProvenanceTest < Minitest::Test
  include EvalSupport

  def setup
    @results = File.realpath(Dir.mktmpdir("jez-provenance"))
  end

  def teardown
    FileUtils.remove_entry(@results)
  end

  def test_fixture_digest_is_portable_and_covers_hidden_inputs_and_dotfiles
    original = fixture("progressive-shipping").directory
    FileUtils.cp_r(File.join(original, "."), @results)
    copy = JezEval::Fingerprint.new(@results)
    assert_equal JezEval::Fingerprint.new(original).tree, copy.tree
    assert_digest_changes(copy, "repo/.reek.yml")
    assert_digest_changes(copy, "follow-up/hidden/insurance_acceptance_test.rb")
  end

  def test_plan_records_resolved_invoked_revision_and_evaluator
    options = JezEval::Options.parse(%w[--invoke --condition skill@HEAD --runs 2 --no-rtk])
    trials = options.trials(JezEval::Catalog.new(FIXTURES))
    plan = write_plan(options, trials)
    assert_evaluator(plan.fetch("evaluator"))
    assert_equal 6, plan.fetch("trials").size
    assert_invoked(plan, trials.last)
  end

  def test_archive_stays_pinned_after_head_moves
    source = workspace("source")
    skill = JezEval::Conditions::SkillAt.new(revision: "HEAD", source: source.root, shell: ArchiveShell.new)
    assert_equal source.head, skill.commit
    commit_file("late.rb", "# later", message: "Advance HEAD").call(source)
    refute_equal source.head, skill.commit
    assert_original_archive(skill)
  end

  # Exercise the real Git archive without installing a bundle in the synthetic source.
  class ArchiveShell < JezEval::Shell
    def run(*argv, **)
      return Result.new("", "", 0) if argv.first == "mise"

      super
    end
  end

  def test_version_probes_are_optional_and_preserve_prereleases
    shell = ArchiveShell.new
    shell.define_singleton_method(:run) do |command, *args, **|
      raise JezEval::ToolError, "missing" if command == "codex"

      JezEval::Shell::Result.new("rtk 1.2.3-alpha.4", "", 0) if args == ["--version"]
    end
    metadata = JezEval::Provenance.new(shell:)
    options = JezEval::Options.parse(%w[--agent codex])
    settings = options.agent_settings(metadata, JezEval::RtkHook.new("rtk hook codex"))
    assert_nil settings.fetch(:version)
    assert_equal "1.2.3-alpha.4", settings.dig(:rtk, :version)
  end

  private

  def assert_original_archive(skill)
    target = workspace("target")
    skill.prepare(target)
    installed = File.join(target.root, ".claude", "skills", "jez")
    assert_path_exists File.join(installed, "lib", "billing", "statement.rb")
    refute_path_exists File.join(installed, "late.rb")
  end

  def workspace(name)
    JezEval::Workspace.create(fixture("precise-late-fee"), root: File.join(@results, name))
  end

  def write_plan(options, trials)
    JezEval::Manifest.new(@results).start(options, trials, options.agent)
    JSON.parse(File.read(File.join(@results, "manifest.json")))
  end

  def assert_digest_changes(copy, relative)
    before = copy.tree
    File.open(File.join(@results, relative), "a") { |file| file.puts "# changed" }
    refute_equal before, copy.tree
  end

  def assert_evaluator(evaluator)
    assert_match(/\A\h{40,64}\z/, evaluator.fetch("commit"))
    assert_includes [true, false], evaluator.fetch("dirty")
    assert_match(/\A\h{64}\z/, evaluator.fetch("sha256"))
    assert_equal %w[flay flog reek rubocop], evaluator.fetch("locked_analyzers").keys
  end

  def assert_invoked(plan, trial)
    entry = plan.fetch("trials").fetch(trial.label)
    assert entry.fetch("invoked")
    assert_equal 2, entry.fetch("attempt")
    assert_equal plan.dig("evaluator", "commit"), entry.fetch("skill_commit")
    assert_equal Digest::SHA256.hexdigest(trial.prompt), entry.fetch("prompt_sha256")
  end
end
