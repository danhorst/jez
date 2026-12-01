require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "json"
require "open3"

class HookAdviceTest < Minitest::Test
  def test_findings_are_advisory_but_tool_errors_remain_errors
    Dir.mktmpdir("jez-hook") do |directory|
      FileUtils.mkdir_p([File.join(directory, "hooks"), File.join(directory, "exe")])
      hook = File.join(directory, "hooks", "ruby-ratchet")
      FileUtils.cp(File.expand_path("../hooks/ruby-ratchet", __dir__), hook)
      tool = File.join(directory, "exe", "jez")
      File.write(tool, "#!/bin/sh\nprintf 'finding for review\\n'\nexit \"$JEZ_TEST_EXIT\"\n")
      File.chmod(0o755, tool)
      system("git", "init", "--quiet", directory, exception: true)
      File.write(File.join(directory, "sample.rb"), "puts :hello\n")
      input = JSON.generate(cwd: directory, tool_input: { file_path: "sample.rb" })
      output, errors, status = Open3.capture3({ "JEZ_TEST_EXIT" => "1" }, "sh", hook, stdin_data: input)
      assert status.success?, errors
      assert_includes output, "Advisory:"
      refute_includes output, "before continuing"
      _, errors, status = Open3.capture3({ "JEZ_TEST_EXIT" => "2" }, "sh", hook, stdin_data: input)
      assert_equal 1, status.exitstatus
      assert_includes errors, "could not run"
    end
  end
end
