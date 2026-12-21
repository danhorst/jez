require "fileutils"
require "optparse"
require "ruby_quality"
require_relative "verification/snapshot"
require_relative "verification/policy"
require_relative "verification/diagnostics"
require_relative "verification/result"
require_relative "verification/cache"

module Jez
  # Verify a staged tree or a committed revision without modifying the caller's files.
  module Verification
    # CLI boundary for humans, local Git hooks and continuous integration.
    class Cli
      def initialize
        @options = {}
      end

      BANNER = Jez::Check::VERIFY_HELP

      def run(argv)
        return help if argv.include?("--help")

        data = execute(argv)
        puts(argv.include?("--json") ? JSON.generate(data) : Report.new(data))
        data.fetch(:exit_code)
      end

      private

      def help
        puts BANNER
        0
      end

      def execute(argv)
        @options = parse(argv)
        snapshot = Snapshot.new(revision: @options[:commit], base: @options[:base])
        report = verify(snapshot)
        snapshot.verify_index if @options[:staged]
        report
      rescue RubyQuality::Error, OptionParser::ParseError, Psych::Exception, SystemCallError => error
        { exit_code: 2, error: error.message }
      end

      def verify(snapshot)
        policy = Policy.new(snapshot.policy_text, overrides: gates)
        result = Result.new(snapshot, policy)
        return result.run unless policy.cache? && @options[:staged] && !@options.key?(:"no-cache")

        Cache.new(snapshot, @options[:strict]).fetch { result.run }
      end

      def gates = @options[:strict] ? { "added" => "strict", "modified" => "strict" } : {}

      def parser
        OptionParser.new(BANNER) do |command|
          %w[--staged --strict --json --no-cache].each { |flag| command.on(flag) }
          command.on("--commit REV")
          command.on("--base REV")
        end
      end

      def parse(argv)
        settings = {}
        rest = parser.parse(argv, into: settings)
        raise RubyQuality::UsageError, BANNER unless rest.empty? && settings.values_at(:commit, :staged).compact.one?

        settings
      end
    end
  end
end
