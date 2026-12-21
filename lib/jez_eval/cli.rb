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
      argv.first == "replay" ? replay(*argv.drop(1)) : evaluate(Options.parse(argv))
      0
    rescue Error => error
      @stderr.puts "jez-eval: #{error.message}"
      2
    end

    private

    def evaluate(options)
      outcomes = execute(options, options.result_directory)
      @stdout.puts "", Summary.new(outcomes), "Results: #{options.result_directory}"
    end

    def replay(*args)
      raise UsageError, "usage: jez-eval replay SOURCE NEW_FILE" unless args.size == 2

      Replay.new(@catalog).write(*args)
      @stdout.puts "Replay saved to #{args.last}"
    end

    def execute(options, directory)
      trials = options.trials(@catalog)
      agent = @agent || options.agent
      manifest = Manifest.new(directory)
      manifest.start(options, trials)
      run_trials(trials, Runner.new(agent:, results: directory, repairs: options.repairs), manifest)
    end

    def run_trials(trials, runner, manifest)
      trials.map do |trial|
        outcome = runner.run(trial)
        manifest.record(outcome)
        @stdout.puts outcome
        outcome
      end
    end
  end
end
