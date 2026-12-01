require "optparse"

module JezEval
  # The parsed command line: which fixtures, under which conditions, how many times, and where results go.
  Options = Data.define(:fixtures, :conditions, :runs, :model, :budget, :results)

  # Parsing, and the trials the options describe.
  class Options
    BANNER = "usage: jez-eval [--fixture NAME]... [--condition none|skill@REVISION]... [--runs N] " \
             "[--model MODEL] [--budget USD] [--invoke] [--results DIR]".freeze
    DEFAULT_CONDITIONS = %w[none skill@HEAD].freeze

    RESULTS = File.expand_path("../../evals/results", __dir__)
    BATCH = {
      runs: ["--runs N", Integer, "Attempts per trial (default 1)"],
      results: ["--results DIR", "Directory for this batch's results"],
      model: ["--model MODEL", "Model for the agent (default Claude Code's)"],
      budget: ["--budget USD", Float, "Spending cap per phase (default 5)"]
    }.freeze

    def self.parse(argv)
      settings = defaults
      rest = parser(settings).parse(argv)
      raise UsageError, "unexpected arguments: #{rest.join(" ")}" if rest.any?

      chosen = conditions(settings)
      new(**settings, conditions: chosen)
    rescue OptionParser::ParseError, UsageError => error
      raise UsageError, "#{error.message}\n#{BANNER}"
    end

    def self.defaults
      { fixtures: [], conditions: [], invoke: false, runs: 1, model: nil, budget: 5.0,
        results: File.join(RESULTS, Time.now.utc.strftime("%Y%m%dT%H%M%SZ")) }
    end

    def self.conditions(settings)
      names = settings.delete(:conditions)
      invoke = settings.delete(:invoke)
      (names.empty? ? DEFAULT_CONDITIONS : names).map do |name|
        condition = Conditions.parse(name)
        invoke && condition.skill? ? Conditions::Invoked.new(condition) : condition
      end
    end

    def self.parser(settings)
      OptionParser.new(BANNER) do |parser|
        selection(parser, settings)
        batch(parser, settings)
      end
    end

    def self.selection(parser, settings)
      parser.on("--fixture NAME", "Run this fixture (repeatable; default all)") { |name| settings[:fixtures] << name }
      parser.on("--condition NAME", "none or skill@REVISION (repeatable; default none and skill@HEAD)") do |name|
        settings[:conditions] << name
      end
      parser.on("--invoke", "Name the skill in the prompt instead of relying on its description") do
        settings[:invoke] = true
      end
    end

    def self.batch(parser, settings)
      BATCH.each { |setting, spec| parser.on(*spec) { |value| settings[setting] = value } }
    end
    private_class_method :defaults, :conditions, :parser, :selection, :batch

    def agent = Claude.new(model:, budget:)

    def trials(catalog)
      catalog.fixtures(fixtures).product(conditions, (1..runs).to_a).map do |fixture, condition, attempt|
        Trial.new(fixture:, condition:, attempt:)
      end
    end
  end
end
