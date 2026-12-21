# frozen_string_literal: true

module Jez
  # Launches diagnostics on Jez's pinned Ruby from the caller's directory.
  class Check
    HELP = <<~HELP
      Usage: jez check [--strict] [--base REVISION] [--flog-limit SCORE] [--flay-mass MASS] [PATH...]

      Report regressions in changed Ruby files. Pass paths to check a specific scope.
      Use --strict to check thresholds across the scope, including duplication.

      Options:
        --strict              Check the scope against the quality thresholds
        --base REVISION       Compare against REVISION (default HEAD)
        --flog-limit SCORE    Highest Flog score a method may have (default 20)
        --flay-mass MASS      Smallest duplicated mass Flay reports (default 16)
        -h, --help            Show this help
    HELP
    VERIFY_HELP = "Usage: jez verify (--staged | --commit REV) [--base REV] [--strict] [--json] [--no-cache]"

    # A mise startup failure can return 1 or 2 on its own.
    RUNNER_CODES = { 0 => 0, 1 => 10, 2 => 20 }.freeze
    CLEAN_ENV = %w[RUBYOPT RUBYLIB BUNDLER_SETUP BUNDLER_VERSION GEM_HOME GEM_PATH].to_h { |key| [key, nil] }.freeze

    def initialize(command = "check", help: HELP)
      @command = command
      @help = help
    end

    def run(argv)
      return help if %w[--help -h].include?(argv.first)

      status = launch(argv)
      RUNNER_CODES.key(status) || tool_error("mise could not run diagnostics (exit #{status || "unknown"})")
    rescue SystemCallError => error
      tool_error(error.message)
    end

    private

    def help
      puts @help
      0
    end

    def launch(argv)
      runner = File.join(ROOT, "scripts/#{@command}.rb")
      pid = Process.spawn(CLEAN_ENV, "mise", "-C", ROOT, "exec", "--", "ruby", "-C", Dir.pwd, runner, *argv)
      Process.wait2(pid).last.exitstatus
    end

    def tool_error(message)
      warn "jez #{@command}: #{message} (set up the optional analyzers with #{File.join(ROOT, "bin/install")})"
      2
    end
  end
end
