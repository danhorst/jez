module RubyQuality
  # Measures the scope now, and at the base revision wherever the gate needs it,
  # and collects the findings the gate reports.
  class Check
    # The gate's findings for a scope of paths, compared against a base revision.
    Result = Data.define(:gate, :base, :paths, :findings) do
      def passed? = findings.empty?
    end

    def initialize(repository:, gate:, measures:)
      @repository = repository
      @gate = gate
      @measures = measures
    end

    def run(base:, paths:)
      current = paths.map { |path| @repository.current(path) }
      previous = paths.filter_map { |path| @repository.at(base, path) }
      findings = @measures.flat_map { |measure| @gate.findings(measure, current:, base: previous) }
      Result.new(gate: @gate.name, base:, paths:, findings:)
    end
  end
end
