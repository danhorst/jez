module RubyQuality
  module Measures
    # Flog complexity per method, held to a threshold rather than to zero.
    # Flog omits methods that score near zero, so a missing base entry reads as zero.
    class Flog
      METHOD_SCORE = /^\s*(?<score>\d+\.\d+): (?<context>\S+)\s+-:(?<lines>\d+(?:-\d+)?)$/

      def initialize(toolchain:, limit:)
        @toolchain = toolchain
        @limit = limit
      end

      def baselined? = false

      def observe(sources)
        sources.flat_map { |source| observations_for(source) }
      end

      private

      def observations_for(source)
        @toolchain.run("flog", "--all", "-", stdin: source.content).each_line.filter_map do |line|
          METHOD_SCORE.match(line)&.then { |score| observation(source.path, score) }
        end
      end

      def observation(path, score)
        Observation.new(path:, context: score[:context], measure: "flog", value: score[:score].to_f,
                        limit: @limit, details: ["lines #{score[:lines]}"])
      end
    end
  end
end
