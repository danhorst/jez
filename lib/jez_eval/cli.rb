module JezEval
  # Command-line boundary: runs each trial, reports progress and a summary, and maps outcomes to
  # exit codes (0 when every trial ran, 2 on a usage or tool error).
  class Cli
    FIXTURES = File.expand_path("../../evals/fixtures", __dir__)

    def initialize(stdout: $stdout, stderr: $stderr, agent: nil, catalog: Catalog.new(FIXTURES))
      @stdout = stdout
      @stderr = stderr
      @agent = agent
      @catalog = catalog
    end

    def run(argv)
      options = Options.parse(argv)
      outcomes = execute(options)
      @stdout.puts "", Summary.new(outcomes), "Results: #{options.results}"
      0
    rescue Error => error
      @stderr.puts "jez-eval: #{error.message}"
      2
    end

    private

    def execute(options)
      runner = Runner.new(agent: @agent || options.agent, results: options.results)
      options.trials(@catalog).map { |trial| runner.run(trial).tap { |outcome| @stdout.puts outcome } }
    end
  end
end
