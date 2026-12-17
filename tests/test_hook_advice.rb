require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "json"
require "open3"

class HookAdviceTest < Minitest::Test
  def setup
    @directory = Dir.mktmpdir("jez-hook")
    FileUtils.mkdir_p(%w[hooks exe].map { |name| File.join(@directory, name) })
    @hook = File.join(@directory, "hooks", "ruby-ratchet")
    FileUtils.cp(File.expand_path("../hooks/ruby-ratchet", __dir__), @hook)
    install_check_stub
    system("git", "init", "--quiet", @directory, exception: true)
    File.write(File.join(@directory, "sample.rb"), "puts :hello\n")
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def test_findings_are_advisory
    output, errors, status = run_hook("1")
    assert_predicate status, :success?, errors
    assert_includes output, "Advisory:"
    refute_includes output, "before continuing"
  end

  def test_tool_errors_remain_errors
    _, errors, status = run_hook("2")
    assert_includes errors, "could not run"
    assert_equal 1, status.exitstatus
  end

  def test_patch_checks_both_paths_in_one_invocation
    File.write(File.join(@directory, "second file.rb"), "")
    output, errors, status = patch("second file.rb")
    assert_predicate status, :success?, errors
    assert_equal 1, output.scan("finding for review").size
    assert_includes output, "sample.rb"
    assert_includes output, "second file.rb"
  end

  def test_batch_failure_keeps_other_advice_and_the_error
    File.write(File.join(@directory, "broken.rb"), "")
    output, errors, status = patch("broken.rb")
    refute_predicate status, :success?
    assert_includes output, "sample.rb"
    assert_includes errors, "broken.rb"
  end

  private

  def patch(name)
    command = "*** Update File: sample.rb\n*** Add File: #{name}\n"
    input = JSON.generate(cwd: @directory, tool_input: { command: })
    Open3.capture3({ "JEZ_TEST_EXIT" => "1" }, "sh", @hook, stdin_data: input)
  end

  def install_check_stub
    tool = File.join(@directory, "exe", "jez")
    File.write(tool, <<~SH)
      #!/bin/sh
      echo "finding for review $*"
      case "$*" in *broken.rb*) exit 2 ;; esac
      exit "$JEZ_TEST_EXIT"
    SH
    File.chmod(0o755, tool)
  end

  def run_hook(exit_code)
    input = JSON.generate(cwd: @directory, tool_input: { file_path: "sample.rb" })
    Open3.capture3({ "JEZ_TEST_EXIT" => exit_code }, "sh", @hook, stdin_data: input)
  end
end
