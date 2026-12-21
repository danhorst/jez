require "optparse"

module JezEval
  # The parsed command line: which fixtures, under which conditions, how many times, and where results go.
  Options = Data.define(:fixtures, :conditions, :runs, :model, :budget, :results, :driver, :repairs,
                        :structural_model)

  # Parsing, and the trials the options describe.
  class Options
    BANNER = "usage: jez-eval [--agent claude|codex] [--fixture NAME]... [--condition none|skill@REVISION]... " \
             "[--runs N] [--model MODEL] [--structural-model MODEL] [--budget USD] " \
             "[--verify] [--repairs N] [--invoke] [--results DIR]".freeze
    DEFAULT_CONDITIONS = %w[none skill@HEAD].freeze

    RESULTS = File.expand_path("../../evals/results", __dir__)
    BATCH = {
      runs: ["--runs N", Integer, "Attempts per trial (default 1)"],
      results: ["--results DIR", "Directory for this batch's results"],
      model: ["--model MODEL", "Model for the agent (default chosen by the agent)"],
      structural_model: ["--structural-model MODEL", "Codex model for verified structural repairs"],
      budget: ["--budget USD", Float, "Claude spending cap per phase (default 5)"]
    }.freeze

    def self.parse(argv)
      settings = defaults
      rest = parser(settings).parse(argv)
      raise UsageError, "unexpected arguments: #{rest.join(" ")}" if rest.any?

      chosen = conditions(settings, driver_layout(settings))
      new(**settings, conditions: chosen)
    rescue OptionParser::ParseError, UsageError => error
      raise UsageError.with_banner(error, BANNER)
    end

    def self.defaults
      { fixtures: [], conditions: [], invoke: false, runs: 1, model: nil, budget: nil, driver: "claude",
        structural_model: nil, repairs: nil, results: File.join(RESULTS, Time.now.utc.strftime("%Y%m%dT%H%M%SZ")) }
    end

    def self.validate_routing(settings)
      return unless settings[:structural_model]
      return if settings[:driver] == "codex" && settings[:model] && settings[:repairs].to_i.positive?

      raise UsageError, "--structural-model requires --agent codex, --model and --verify or positive --repairs"
    end
    private_class_method :validate_routing

    def self.driver_layout(settings)
      validate_routing(settings)
      case settings[:driver]
      when "claude"
        settings[:budget] ||= 5.0
        Conditions::CLAUDE
      when "codex"
        raise UsageError, "--budget is only supported by Claude" if settings[:budget]

        Conditions::CODEX
      else raise UsageError, "unknown agent #{settings[:driver]}; use claude or codex"
      end
    end

    def self.conditions(settings, layout)
      names = settings.delete(:conditions)
      invoke = settings.delete(:invoke)
      (names.empty? ? DEFAULT_CONDITIONS : names).map do |name|
        condition = Conditions.parse(name, layout:)
        invoke && condition.skill? ? Conditions::Invoked.new(condition) : condition
      end
    end

    def self.parser(settings)
      OptionParser.new(BANNER) do |parser|
        selection(parser, settings)
        batch(parser, settings)
        verification(parser, settings)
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
      parser.on("--agent NAME", "claude (default) or codex") { |name| settings[:driver] = name }
      BATCH.each { |setting, spec| parser.on(*spec) { |value| settings[setting] = value } }
    end

    def self.verification(parser, settings)
      parser.on("--verify", "Enforce verification with up to two repairs per stage") { settings[:repairs] ||= 2 }
      parser.on("--repairs N", Integer, "Enable verification with N repairs per stage") do |count|
        raise UsageError, "negative repair limit" if count.negative?

        settings[:repairs] = count
      end
    end
    private_class_method :verification, :defaults, :driver_layout, :conditions, :parser, :selection, :batch

    def agent(shell: Shell.new)
      return Codex.new(model:, structural_model:, shell:) if driver == "codex"

      Claude.new(model:, budget:, shell:)
    end

    def agent_settings(provenance)
      info = { name: driver, version: provenance.version(driver), requested_model: model,
               budget_usd_per_phase: budget }
      info[:structural_model] = structural_model if structural_model
      repairs ? info.merge(repairs_per_stage: repairs) : info
    end

    def result_directory = driver == "codex" ? File.join(results, "codex") : results

    def trials(catalog)
      catalog.fixtures(fixtures).product(conditions, (1..runs).to_a).map do |fixture, condition, attempt|
        Trial.new(fixture:, condition:, attempt:)
      end
    end
  end
end
