module JezEval
  # Count executions by role. Committed trees can overlap proposals.
  class TestSummary
    def initialize(rows, stage)
      @stage = stage
      @rows = rows
    end

    def self.stages(stages)
      groups(stages).transform_values { |rows| new(rows, stages.first.fetch(:stage)).counts }
    end

    def self.groups(stages)
      attempts = stages.map { |item| item.fetch(:proposals, []) }
      { first: attempts.filter_map(&:first),
        repairs: attempts.flat_map { |rows| rows.drop(1) },
        committed: stages.map { |item| item.fetch(:committed, {}) } }
    end

    def counts
      conflicts = @rows.count { |row| conflict?(row) }
      results = { sample: @rows.size, unchanged: @rows.count { |row| unchanged?(row[:changes]) },
                  project: totals(:project), reference: totals(:reference), conflicts: }
      return results unless @stage == "follow_up"

      follow_up_counts(results)
    end

    def to_s
      project = totals(:project)
      statuses = totals(:reference)[:statuses].map { |key, count| "#{count} #{key}" }
      text = "#{project[:runs]} runs, #{project[:assertions]} assertions on project, " \
             "#{statuses.join(", ")} on reference"
      return text unless @stage == "follow_up"

      "#{text}, #{sensitivity.fetch("sensitive", 0)}/#{@rows.size} sensitive#{HoldsFaults.summary(@rows)}"
    end

    def self.aggregate(results)
      statuses = results.map { |result| result.fetch(:status, "unavailable") }.tally
      sums = TestEvidence::FIELDS.to_h { |key| [key, results.sum { |entry| entry.fetch(key, 0) }] }
      sums.merge(statuses:, measured: results.count { |entry| entry.key?(:runs) })
    end

    private

    def follow_up_counts(results)
      counts = results.merge(initial_reference: totals(:initial_reference), sensitivity:)
      faults = HoldsFaults.tally(@rows)
      faults.empty? ? counts : counts.merge(faults:)
    end

    def sensitivity = @rows.map { |row| row.fetch(:sensitivity, "unavailable") }.tally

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
