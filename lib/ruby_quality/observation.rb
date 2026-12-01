module RubyQuality
  # A measured value for one context in one file, and the limit it may not exceed.
  # Counts of smells and offenses have a limit of zero; scores carry their own threshold.
  Observation = Data.define(:path, :context, :measure, :value, :limit, :details) do
    def initialize(path:, context:, measure:, value:, limit: 0, details: [])
      super
    end

    def key = [path, context, measure]

    def over_limit? = value > limit

    def regressed_from?(previous) = over_limit? && value > previous

    def heading = "#{context}  #{measure}"

    # Shows any value of this measure the way the measure is scored: counts as
    # integers, scores to one decimal place.
    def display(number = value) = limit.is_a?(Float) ? format("%.1f", number) : number.to_s

    def against_limit = "#{display} (limit #{display(limit)})"
  end
end
