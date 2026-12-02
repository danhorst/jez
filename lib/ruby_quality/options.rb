require "optparse"

module RubyQuality
  # The parsed command line: which gate, against which base, with which limits, over which paths.
  Options = Data.define(:gate, :base, :flog_limit, :flay_mass, :paths)

  # Parsing and the measures the options configure.
  class Options
    BANNER = "Usage: jez check [--strict] [--base REVISION] [--flog-limit SCORE] " \
             "[--flay-mass MASS] [PATH...]".freeze
    DEFAULTS = { base: "HEAD", flog_limit: 20.0, flay_mass: 16 }.freeze

    def self.parse(argv)
      settings = DEFAULTS.dup
      paths = parser(settings).parse(argv)
      gate = Gate.named(settings.delete(:strict) ? "strict" : "ratchet")
      new(gate:, paths:, **settings)
    rescue OptionParser::ParseError, UsageError => error
      raise UsageError.with_banner(error, BANNER)
    end

    def self.parser(settings)
      OptionParser.new(BANNER) do |parser|
        parser.on("--strict", "Check the scope against the quality thresholds") { settings[:strict] = true }
        parser.on("--base REVISION", "Compare against REVISION (default HEAD)") { |value| settings[:base] = value }
        add_thresholds(parser, settings)
      end
    end

    def self.add_thresholds(parser, settings)
      parser.on("--flog-limit SCORE", Float, "Highest Flog score a method may have (default 20)") do |value|
        settings[:flog_limit] = value
      end
      parser.on("--flay-mass MASS", Integer, "Smallest duplicated mass Flay reports (default 16)") do |value|
        settings[:flay_mass] = value
      end
    end
    private_class_method :parser, :add_thresholds

    def measures(toolchain)
      gate.measures(
        per_file: [
          Measures::Rubocop.new(toolchain:),
          Measures::Reek.new(toolchain:),
          Measures::Flog.new(toolchain:, limit: flog_limit),
          Measures::Disables.new
        ],
        across_files: [Measures::Flay.new(toolchain:, mass: flay_mass)]
      )
    end
  end
end
