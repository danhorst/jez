require "json"

module RubyQuality
  # Each measure plays one role: #observe(sources) returns Observations, and
  # #baselined? says whether even a strict gate compares it to the base revision.
  module Measures
    FILE_CONTEXT = "(file)".freeze

    # RuboCop offenses counted per cop and file; counts survive the line shifts that offsets would not.
    # RuboCop finds the nearest .rubocop.yml from the path it is given, so nested configs apply.
    class Rubocop
      FLAGS = %w[--format json --force-exclusion --stdin].freeze

      def initialize(toolchain:)
        @toolchain = toolchain
      end

      def baselined? = false

      def observe(sources)
        return [] if sources.empty?

        reports = reports_for(sources)

        sources.zip(reports).flat_map do |source, report|
          offenses = report.fetch("files").flat_map { |file| file.fetch("offenses") }
          observations_for(source.path, offenses)
        end
      rescue JSON::ParserError, KeyError, TypeError
        raise ToolError, "invalid RuboCop report"
      end

      private

      def reports_for(sources)
        return [single_report(sources.first)] if sources.one?

        entries = sources.map { |source| [source.path, [source.content].pack("m0")] }
        output = @toolchain.run("rubocop_batch", *FLAGS, stdin: JSON.generate(entries))
        reports = JSON.parse(output)
        raise ToolError, "incomplete RuboCop batch" unless reports.is_a?(Array) && reports.size == sources.size

        reports
      end

      def single_report(source)
        JSON.parse(@toolchain.run("rubocop", *FLAGS, source.path, stdin: source.content, accept: [0, 1]))
      end

      def observations_for(path, offenses)
        offenses.group_by { |offense| offense.fetch("cop_name") }.map do |cop, group|
          Observation.new(path:, context: FILE_CONTEXT, measure: "rubocop #{cop}", value: group.size,
                          details: group.map { |offense| describe(offense) })
        end
      end

      def describe(offense)
        "line #{offense.dig("location", "start_line")}: #{offense.fetch("message")}"
      end
    end
  end
end
