# Run from the checkout with bundle exec ruby scripts/benchmark_analyzers.rb.
require "json"
require "stringio"
require "tmpdir"

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "ruby_quality"
require "jez_eval"

# Compare analyzer process costs for the same edits under both gates.
module AnalyzerBenchmark
  # Reproduce the former process count using the unchanged single-source path.
  module PerFile
    def observe(sources)
      sources.flat_map { |source| super([source]) }
    end
  end

  def self.elapsed
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    yield
    Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
  end

  # Time each real subprocess, including Bundler and interpreter startup.
  class TimedShell
    attr_reader :samples

    def initialize(shell = RubyQuality::Shell.new)
      @shell = shell
      @samples = Hash.new { |groups, name| groups[name] = [] }
    end

    def run(*argv, **)
      result = nil
      elapsed = AnalyzerBenchmark.elapsed { result = @shell.run(*argv, **) }
      @samples[tool(argv)] << elapsed
      result
    end

    private

    def tool(argv)
      return "rubocop" if argv.include?(RubyQuality::Toolchain::RUBOCOP_BATCH)

      index = argv.rindex("exec")
      index ? argv.fetch(index + 1) : argv.first
    end
  end

  # A single CLI invocation against an explicit scope of tracked edits.
  class Check
    def initialize(directory, shell: TimedShell.new)
      @shell = shell
      @output = StringIO.new
      @cli = RubyQuality::Cli.new(directory:, shell:, stdout: @output, stderr: @output)
    end

    def run(arguments)
      seconds = AnalyzerBenchmark.elapsed do
        raise RubyQuality::ToolError, @output.string unless @cli.run(arguments).zero?
      end
      { seconds:, calls: @shell.samples.transform_values(&:size), times: @shell.samples.transform_values(&:sum) }
    end
  end

  # Use the shipping reference in a fresh repository with fixture settings.
  class Workload
    FIXTURE = File.expand_path("../evals/fixtures/progressive-shipping", __dir__)
    PATHS = %w[calculator carriers parcel rates/postal rates/courier].map { |name| "lib/shipping/#{name}.rb" }.freeze

    def run
      Dir.mktmpdir("jez-benchmark") do |root|
        workspace = JezEval::Workspace.create(JezEval::Fixture.load(FIXTURE), root:)
        prepare(workspace)
        tree = workspace.git("rev-parse", "HEAD^{tree}").strip
        { paths: PATHS, source_tree: tree, workloads: measure(workspace.root) }
      end
    end

    private

    def prepare(workspace)
      FileUtils.cp_r(File.join(FIXTURE, "reference", "lib", "."), File.join(workspace.root, "lib"))
      workspace.git("add", "lib")
      workspace.git("commit", "-qm", "Benchmark baseline")
      PATHS.each { |path| File.open(File.join(workspace.root, path), "a") { |file| file.puts "# Edited" } }
    end

    def measure(root)
      Check.new(root).run(["--strict", PATHS.first])
      [1, PATHS.size].product(%w[ratchet strict]).map do |size, gate|
        flags = gate == "strict" ? ["--strict"] : []
        runs = Array.new(3) { Check.new(root).run(flags + PATHS.take(size)) }
        { size:, gate:, runs: }
      end
    end
  end
end

if $PROGRAM_NAME == __FILE__
  abort "usage: benchmark_analyzers.rb [--per-file]" unless ARGV.empty? || ARGV == ["--per-file"]
  RubyQuality::Measures::Rubocop.prepend(AnalyzerBenchmark::PerFile) if ARGV.any?
  report = AnalyzerBenchmark::Workload.new.run.merge(per_file: ARGV.any?)
  puts JSON.pretty_generate(report.merge(evaluator: JezEval::Provenance.new.evaluator))
end
