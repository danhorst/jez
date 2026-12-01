require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"

class CheckCommandTest < Minitest::Test
  EXECUTABLE = File.expand_path("../exe/jez", __dir__)

  def test_help_is_available_without_mise_or_git
    Dir.mktmpdir("jez-check-path") do |directory|
      output, errors, status = check(directory, "--help")

      assert_predicate status, :success?, errors
      assert_includes output, "jez check"
      assert_includes output, "--strict"
      assert_includes output, "--base"
    end
  end

  def test_missing_mise_is_a_tool_error
    Dir.mktmpdir("jez-check-path") do |directory|
      _, errors, status = check(directory)

      assert_equal 2, status.exitstatus
      assert_match(/mise/, errors)
      assert_includes errors, "bin/install"
    end
  end

  def test_mise_exit_one_is_a_tool_error
    Dir.mktmpdir("jez-check-path") do |directory|
      mise = File.join(directory, "mise")
      File.write(mise, "#!/bin/sh\necho 'could not select Ruby' >&2\nexit 1\n")
      File.chmod(0o755, mise)

      _, errors, status = check(directory)

      assert_equal 2, status.exitstatus
      assert_includes errors, "could not select Ruby"
    end
  end

  private

  def check(path, *)
    environment = { "PATH" => path, "RUBYOPT" => nil, "RUBYLIB" => nil, "BUNDLE_GEMFILE" => nil }
    Open3.capture3(environment, RbConfig.ruby, EXECUTABLE, "check", *)
  end
end
