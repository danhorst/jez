module JezEval
  # Count executions by role. Committed trees can overlap proposals.
  class TestSummary
    def initialize(rows)
      @rows = rows
    end

    def self.stages(stages)
      attempts = stages.map { |item| item.fetch(:proposals, []) }
      { first: new(attempts.filter_map(&:first)).counts,
        repairs: new(attempts.flat_map { |rows| rows.drop(1) }).counts,
        committed: new(stages.map { |item| item.fetch(:committed, {}) }).counts }
    end

    def counts
      { sample: @rows.size, unchanged: @rows.count { |row| unchanged?(row[:changes]) },
        project: totals(:project), reference: totals(:reference), conflicts: @rows.count { |row| conflict?(row) } }
    end

    def to_s
      project = totals(:project)
      statuses = totals(:reference)[:statuses].map { |key, count| "#{count} #{key}" }
      "#{project[:runs]} runs, #{project[:assertions]} assertions on project, #{statuses.join(", ")} on reference"
    end

    def self.aggregate(results)
      statuses = results.map { |result| result.fetch(:status, "unavailable") }.tally
      sums = TestEvidence::FIELDS.to_h { |key| [key, results.sum { |entry| entry.fetch(key, 0) }] }
      sums.merge(statuses:, measured: results.count { |entry| entry.key?(:runs) })
    end

    private

    def conflict?(row)
      row.dig(:project, :status) == "passed" && row.dig(:reference, :status) == "failed"
    end

    def unchanged?(changes)
      changes&.values_at(:added, :modified, :removed)&.all? { |paths| paths == [] }
    end

    def totals(side)
      results = @rows.map { |row| row.fetch(side, {}) }
      self.class.aggregate(results)
    end
  end
end
