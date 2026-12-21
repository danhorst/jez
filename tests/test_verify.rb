require "minitest/autorun"
require "open3"
require "tmpdir"
require "json"
require "fileutils"

class VerifyTest < Minitest::Test
  module VerifyRepository
    JEZ = File.expand_path("../exe/jez", __dir__)
    HOOK = ".git/hooks/pre-commit".freeze

    def setup
      @root = File.realpath(Dir.mktmpdir("jez-stage"))
      git("init", "-q", "--initial-branch=main")
      git("config", "user.name", "Test")
      git("config", "user.email", "test@example.org")
      git("config", "commit.gpgsign", "false")
      git("config", "maintenance.auto", "false")
      seed
    end

    def seed
      stage("value", "pass")
      stage("Rakefile", <<~RUBY)
        # frozen_string_literal: true

        task :test do
          abort 'incorrect value' unless File.read('value') == 'pass'
        end
      RUBY
      git("commit", "-qm", "start")
    end

    def teardown = FileUtils.remove_entry(@root)

    private

    def exception_id = verify("--staged").dig("diagnostics", 0, "findings", 0, "exception", "id")

    def commit_policy(**policy)
      stage(".jez.yml", JSON.generate(policy))
      git("commit", "-qm", "policy", "--only", ".jez.yml")
    end

    def verify(*, status: 0) = JSON.parse(execute(JEZ, "verify", "--json", *, status:))

    def install(*) = execute(JEZ, "install", "--git-hook", *)

    def git(*) = execute("git", *)

    def path(name) = File.join(@root, name)

    def write(name, text) = File.write(path(name), text)

    def stage(name, text)
      write(name, text)
      git("add", name)
    end

    def execute(*args, status: 0)
      output, error, process = Open3.capture3(*args, chdir: @root)
      assert_equal status, process.exitstatus, "#{args}: #{output} #{error}"
      output + (status == 1 && args.first == "git" ? error : "")
    end
  end

  include VerifyRepository

  def test_checks_only_the_index_and_resists_a_proposed_policy_override
    stage("value", "bad")
    stage(".jez.yml", "tests: [true]")
    write("value", "pass")
    report = verify("--staged", status: 1)
    assert_includes report.dig("tests", "detail"), "incorrect value"
    assert_equal git("write-tree").strip, report["tree"]
    assert_equal "passed", verify("--commit", "HEAD").dig("tests", "status")
  end

  def test_cache_only_reuses_the_exact_passing_tree
    commit_policy(cache: true)
    stage("notes", "ok")
    refute verify("--staged")["cached"]
    assert verify("--staged")["cached"]
    refute verify("--staged", "--no-cache")["cached"]
    stage("value", "bad")
    refute verify("--staged", status: 1)["cached"]
  end

  def test_hook_preserves_previous_veto
    write(HOOK, "#!/bin/sh\ntest ! -e veto\n")
    File.chmod(0o755, path(HOOK))
    install("--dry-run")
    refute File.exist?(path("#{HOOK}.before-jez"))
    install
    assert_includes install, "Already installed"
    stage("notes", "ok")
    write("veto", "")
    execute("git", "commit", "-qm", "veto", status: 1)
  end

  def test_hook_checks_partial_staging
    install
    stage("value", "bad")
    write("value", "pass")
    assert_includes execute("git", "commit", "-qm", "broken", status: 1), "incorrect value"
    stage("value", "pass")
    stage("notes", "ok")
    write("value", "bad")

    git("commit", "-qm", "accepted")
    assert_equal "bad", File.read(path("value"))
  end

  def test_strict_and_ratchet_report_separately_and_exceptions_are_exact
    id = staged_finding
    commit_policy(diagnostics: "advisory", exceptions: [{ id:, reason: "legacy", revisit: "migration" }])
    assert_equal id, exception_id
    stage("new.rb", "b=1\n")
    assert_nil exception_id
  end

  def staged_finding
    stage("old.rb", "class Old; end\n")
    git("commit", "-qm", "base")
    stage("old.rb", "class Old\nend\n")
    stage("new.rb", "a=1\n")
    report = verify("--staged", status: 1)
    strict, ratchet = report.fetch("diagnostics")
    assert_equal(%w[strict ratchet], [strict, ratchet].map { |scope| scope["gate"] })
    strict.fetch("findings").first.fetch("id")
  end

  def test_unavailable_project_command_blocks_even_with_advisory_diagnostics
    commit_policy(tests: ["jez-deliberately-missing-command"], diagnostics: "advisory")
    assert_equal "unmeasured", verify("--staged", status: 2).dig("tests", "status")
  end

  def test_conflicting_modes_and_unknown_bases_are_usage_errors
    assert_includes verify("--staged", "--commit", "HEAD", status: 2)["error"], "Usage"
    assert verify("--staged", "--base", "missing-base", status: 2)["error"]
  end

  def test_hook_does_not_replace_a_custom_hooks_path
    git("config", "core.hooksPath", ".custom-hooks")
    execute(JEZ, "install", "--git-hook", status: 2)
    refute File.exist?(path(HOOK))
  end

  def test_missing_measurement_and_invalid_policy_block_verification
    File.symlink("value", path("linked.rb"))
    git("add", "linked.rb")
    assert_equal "unmeasured", verify("--staged", status: 2).dig("diagnostics", 0, "status")
    commit_policy(exceptions: [{ id: "anything" }])
    assert_includes verify("--staged", status: 2)["error"], "exceptions"
  end
end
