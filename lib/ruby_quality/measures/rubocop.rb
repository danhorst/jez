require "json"

module RubyQuality
  # Each measure plays one role: #observe(sources) returns Observations, and
  # #baselined? says whether even a strict gate compares it to the base revision.
  module Measures
    FILE_CONTEXT = "(file)".freeze

    # RuboCop offenses counted per cop and file; counts survive the line shifts that offsets would not.
    # RuboCop finds the nearest .rubocop.yml from the path it is given, so nested configs apply.
    class Rubocop
      def initialize(toolchain:)
        @toolchain = toolchain
      end

      def baselined? = false

      def observe(sources)
        sources.flat_map { |source| observations_for(source.path, offenses(source)) }
      end

      private

      def offenses(source)
        report = @toolchain.run("rubocop", "--format", "json", "--force-exclusion", "--stdin", source.path,
                                stdin: source.content, accept: [0, 1])
        JSON.parse(report).fetch("files").flat_map { |file| file.fetch("offenses") }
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
