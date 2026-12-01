require "minitest/autorun"
require "json"
require "tmpdir"

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "jez/harness"

class HooksFileTest < Minitest::Test
  HOOK = "/skills/jez/hooks/ruby-ratchet".freeze
  NEIGHBOR = { "hooks" => [{ "type" => "command", "command" => "/bin/status" }] }.freeze

  def setup
    @directory = Dir.mktmpdir("jez-hooks")
    @path = File.join(@directory, "settings.json")
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def test_adds_the_hook_beside_existing_settings_and_hooks
    write("model" => "opus", "hooks" => { "PostToolUse" => [NEIGHBOR] })

    assert_equal :added, install

    assert_equal "opus", settings["model"]
    assert_equal [NEIGHBOR, claude_group(HOOK)], post_tool_use
  end

  def test_is_idempotent
    install

    assert_equal :unchanged, install
    assert_equal [claude_group(HOOK)], post_tool_use
  end

  def test_replaces_a_ratchet_hook_that_points_elsewhere
    write("hooks" => { "PostToolUse" => [NEIGHBOR, claude_group("/old/agents/claude/hooks/ruby-ratchet")] })

    assert_equal :updated, install
    assert_equal [NEIGHBOR, claude_group(HOOK)], post_tool_use
  end

  def test_creates_a_missing_settings_file
    assert_equal :added, install
    assert_equal [claude_group(HOOK)], post_tool_use
  end

  def test_writes_through_a_symlink_to_its_target
    target = File.join(@directory, "managed.json")
    File.write(target, "{}\n")
    File.symlink(target, @path)

    install

    assert File.symlink?(@path)
    assert_equal [claude_group(HOOK)], JSON.parse(File.read(target)).dig("hooks", "PostToolUse")
  end

  def test_codex_matches_apply_patch_and_labels_the_hook
    install(harness("codex"))

    group = post_tool_use.first
    assert_equal ["^apply_patch$", "jez check"], [group["matcher"], group.dig("hooks", 0, "statusMessage")]
  end

  def test_keeps_the_file_mode
    File.write(@path, "{}\n")
    File.chmod(0o600, @path)

    install

    assert_equal 0o600, File.stat(@path).mode & 0o777
  end

  private

  def harness(name) = Jez::Harness.all.find { |candidate| candidate.name == name }

  def install(target = harness("claude")) = target.hooks_file(@path).install_hook(HOOK)

  def settings = JSON.parse(File.read(@path))

  def post_tool_use = settings.dig("hooks", "PostToolUse")

  def write(content)
    File.write(@path, "#{JSON.pretty_generate(content)}\n")
  end

  def claude_group(command)
    hook = { "type" => "command", "command" => command, "timeout" => 120 }
    { "matcher" => "Edit|Write|MultiEdit", "hooks" => [hook] }
  end
end
