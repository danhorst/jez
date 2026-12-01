module JezEval
  # Runs a fixture's tests on the fixture's own Ruby, in any directory holding a copy of its repository.
  class Suite
    REQUIRE_EACH = "ARGV.each { |path| require File.expand_path(path) }".freeze

    def initialize(shell: Shell.new)
      @shell = shell
    end

    # The whole suite through its Rakefile, or only the named test files.
    def run(directory, files: nil)
      command = files ? ["ruby", "-Ilib", "-Itest", "-e", REQUIRE_EACH, *files] : %w[rake test]
      @shell.run("mise", "exec", "--", *command, chdir: directory, env: Suite.trusting(directory))
    end

    # Lets mise use a fixture's mise.toml without a trust prompt or a change to the user's trust list.
    def self.trusting(directory) = { "MISE_TRUSTED_CONFIG_PATHS" => directory }
  end
end
