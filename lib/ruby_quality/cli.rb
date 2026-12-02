module RubyQuality
  # Command-line boundary: assembles the check, prints the report, and maps
  # outcomes to exit codes (0 pass, 1 findings, 2 usage or tool error).
  class Cli
    def initialize(stdout: $stdout, stderr: $stderr, shell: Shell.new, directory: Dir.pwd)
      @stdout = stdout
      @stderr = stderr
      @shell = shell
      @directory = directory
    end

    def run(argv)
      report(check(Options.parse(argv)))
    rescue Error => error
      hint = error.is_a?(ToolError) ? " (check optional analyzer setup)" : ""
      @stderr.puts "jez check: #{error.message}#{hint}"
      2
    end

    private

    def report(result)
      @stdout.print Report.new(result)
      result.passed? ? 0 : 1
    end

    def check(options)
      repository = Repository.discover(directory: @directory, shell: @shell)
      base = options.base
      repository.verify(base)
      toolchain = Toolchain.new(directory: repository.root, shell: @shell)
      Check.new(repository:, gate: options.gate, measures: options.measures(toolchain))
           .run(base:, paths: repository.scope(paths: options.paths, base:, from: @directory))
    end
  end
end
