module RubyQuality
  # Decides which observations fail. Both gates fail only what is over its limit.
  # Ratchet also lets anything stand that is no worse than the base revision;
  # strict extends that allowance only to baselined measures.
  class Gate
    # An observation over its limit, judged without a base.
    Breach = Data.define(:observation) do
      def to_s = "#{observation.heading}  #{observation.against_limit}"
    end

    # An observation over its limit and worse than it was at the base.
    Regression = Data.define(:observation, :before) do
      def to_s = "#{observation.heading}  #{observation.display(before)} -> #{observation.against_limit}"
    end

    def self.named(name)
      case name
      when "ratchet" then new(name:, ratchets_everything: true)
      when "strict" then new(name:, ratchets_everything: false)
      else raise UsageError, "unknown gate #{name.inspect}"
      end
    end

    attr_reader :name

    def initialize(name:, ratchets_everything:)
      @name = name
      @ratchets_everything = ratchets_everything
    end

    # Measures across files, such as duplication, have no per-file base to ratchet
    # against, so only strict runs them.
    def measures(per_file:, across_files:) = @ratchets_everything ? per_file : per_file + across_files

    def findings(measure, current:, base:)
      observed = measure.observe(current)
      return breaches(observed) unless compares_to_base?(measure)

      regressions(observed, measure.observe(base).to_h { |observation| [observation.key, observation.value] })
    end

    private

    def compares_to_base?(measure) = @ratchets_everything || measure.baselined?

    def breaches(observed)
      observed.select(&:over_limit?).map { |observation| Breach.new(observation:) }
    end

    def regressions(observed, before)
      observed.filter_map do |observation|
        previous = before.fetch(observation.key, 0)
        Regression.new(observation:, before: previous) if observation.regressed_from?(previous)
      end
    end
  end
end
