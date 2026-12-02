require "minitest/autorun"
require "fileutils"
require "tmpdir"
require "open3"
require "rbconfig"

module InstallerTests
  # Exercise the installer as a separate process so HOME and PATH discovery match
  # the environment a user would see, while keeping all changes in a scratch dir.
  class Case < Minitest::Test
    ROOT = File.expand_path("..", __dir__)
    INSTALLER = File.join(ROOT, "exe", "jez")

    def setup
      @scratch = Dir.mktmpdir("jez-install")
      @home = File.join(@scratch, "home")
      @path = File.join(@scratch, "path")
      FileUtils.mkdir_p([@home, @path])
    end

    def teardown
      FileUtils.remove_entry(@scratch)
    end

    private

    def run_installer(*)
      stdout, stderr, process = Open3.capture3(environment, RbConfig.ruby, INSTALLER, "install", *, chdir: ROOT)
      [process.exitstatus, stdout, stderr]
    end

    def environment
      { "HOME" => @home, "PATH" => [@path, "/usr/bin", "/bin"].join(File::PATH_SEPARATOR) }
    end

    def executable(name)
      path = File.join(@path, name)
      File.write(path, "#!/bin/sh\nexit 0\n")
      File.chmod(0o755, path)
    end

    def assert_link_to_jez(relative)
      path = File.join(@home, relative)
      assert File.symlink?(path), "expected #{path} to be a symlink"
      assert_equal File.realpath(ROOT), File.realpath(path)
    end
  end

  class FallbackTest < Case
    def test_discovers_each_agent_from_path
      %w[claude codex agy].each { |name| executable(name) }

      status, _out, err = run_installer

      assert_equal 0, status, err
      assert_link_to_jez(".claude/skills/jez")
      assert_link_to_jez(".agents/skills/jez")
      assert_link_to_jez(".gemini/config/skills/jez")
    end

    def test_discovers_agent_specific_home_config_but_not_generic_agents_dir
      FileUtils.mkdir_p(File.join(@home, ".claude"))
      FileUtils.mkdir_p(File.join(@home, ".codex"))
      FileUtils.mkdir_p(File.join(@home, ".gemini", "antigravity-cli"))
      status, _out, err = run_installer

      assert_equal 0, status, err
      assert_link_to_jez(".claude/skills/jez")
      assert_link_to_jez(".agents/skills/jez")
      assert_link_to_jez(".gemini/config/skills/jez")
    end

    def test_generic_shared_agents_directory_does_not_trigger_discovery
      FileUtils.mkdir_p(File.join(@home, ".agents", "skills"))

      status, _out, err = run_installer

      assert_equal 1, status
      assert_match(/No supported agent detected/, err)
      refute File.exist?(File.join(@home, ".agents", "skills", "jez"))
    end

    def test_gemini_directory_without_antigravity_cli_config_does_not_trigger_discovery
      FileUtils.mkdir_p(File.join(@home, ".gemini"))

      status, _out, err = run_installer

      assert_equal 1, status
      assert_match(/No supported agent detected/, err)
    end

    def test_explicit_flags_combine_and_select_absent_agents
      FileUtils.mkdir_p(File.join(@home, ".claude"))

      status, _out, err = run_installer("--codex", "--antigravity")

      assert_equal 0, status, err
      assert_link_to_jez(".agents/skills/jez")
      assert_link_to_jez(".gemini/config/skills/jez")
      refute File.exist?(File.join(@home, ".claude", "skills", "jez"))
    end

    def test_fallback_links_are_idempotent
      status, _out, err = run_installer("--claude", "--codex", "--antigravity")
      assert_equal 0, status, err

      status, _out, err = run_installer("--claude", "--codex", "--antigravity")
      assert_equal 0, status, err
      assert_link_to_jez(".claude/skills/jez")
      assert_link_to_jez(".agents/skills/jez")
      assert_link_to_jez(".gemini/config/skills/jez")
    end

    def test_fallback_preserves_a_broken_symlink
      destination = File.join(@home, ".gemini/config/skills/jez")
      FileUtils.mkdir_p(File.dirname(destination))
      File.symlink("missing-target", destination)

      status, _, error = run_installer("--antigravity")

      assert_equal 1, status
      assert_includes error, destination
      assert_equal "missing-target", File.readlink(destination)
    end
  end

  class DelegationTest < Case
    SKILLS_STUB = <<~'RUBY'.freeze
      require "fileutils"
      File.open(log, "wx") { |file| file.write(ARGV.join("\n")) }
      if exit_status.zero?
        root = ARGV[1]
        home = ENV.fetch("HOME")
        agents = ARGV.drop_while { |arg| arg != "--agent" }.drop(1).take_while { |arg| !arg.start_with?("--") }
        destinations = {
          "claude-code" => ".claude/skills/jez",
          "codex" => ".agents/skills/jez",
          "antigravity" => ".gemini/config/skills/jez"
        }
        canonical = File.join(home, destinations.fetch("codex"))
        FileUtils.mkdir_p(canonical)
        FileUtils.cp(File.join(root, "SKILL.md"), canonical)
        FileUtils.cp_r(File.join(root, "references"), canonical)
        agents.each do |agent|
          destination = File.join(home, destinations.fetch(agent))
          next if destination == canonical
          FileUtils.mkdir_p(File.dirname(destination))
          File.symlink(canonical, destination)
        end
      end
      exit exit_status
    RUBY

    def test_dry_run_does_not_write_or_delegate
      log = File.join(@scratch, "skills.log")
      skills_stub(log)
      executable("claude")

      status, _out, err = run_installer("--dry-run", "--claude")

      assert_equal 0, status, err
      refute File.exist?(File.join(@home, ".claude", "skills", "jez"))
      refute File.exist?(log)
    end

    def test_vercel_skills_receives_local_skill_global_and_selected_agents
      log = File.join(@scratch, "skills.log")
      skills_stub(log)

      status, _out, err = run_installer("--claude", "--antigravity")

      assert_equal 0, status, err
      args = File.read(log).split("\n")
      assert_equal ["add", ROOT, "--global", "--skill", "jez", "--agent", "claude-code", "antigravity", "--yes"], args
      assert_path_exists File.join(@home, ".claude/skills/jez/SKILL.md")
      assert_path_exists File.join(@home, ".gemini/config/skills/jez/SKILL.md")

      second_status, _second_out, second_err = run_installer("--claude", "--antigravity")
      assert_equal 0, second_status, second_err
    end

    def test_vercel_does_not_run_when_the_shared_skill_path_conflicts
      log = File.join(@scratch, "skills.log")
      skills_stub(log)
      destination = File.join(@home, ".agents/skills/jez")
      FileUtils.mkdir_p(File.dirname(destination))
      File.write(destination, "user data")

      status, _, error = run_installer("--claude")

      assert_equal 1, status
      assert_includes error, destination
      assert_equal "user data", File.read(destination)
      refute_path_exists log
    end

    def test_vercel_failure_is_reported_without_direct_fallback
      log = File.join(@scratch, "skills.log")
      skills_stub(log, exit_status: 17)

      status, _out, err = run_installer("--claude")

      assert_equal 1, status
      assert_match(/skills|install/i, err)
      assert File.file?(log)
      refute File.exist?(File.join(@home, ".claude", "skills", "jez"))
    end

    private

    def skills_stub(log, exit_status: 0)
      path = File.join(@path, "skills")
      script = "#!#{RbConfig.ruby}\nlog = #{log.inspect}\nexit_status = #{exit_status}\n"
      File.write(path, script + SKILLS_STUB)
      File.chmod(0o755, path)
    end
  end
end
