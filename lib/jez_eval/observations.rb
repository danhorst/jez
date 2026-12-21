require_relative "test_evidence"

module JezEval
  # Measurements are local to one stage. Repeated trees reuse both executions.
  class Observations
    def initialize(workspace, fixture, stage)
      @workspace = workspace
      @before = nil
      @reference = ReferenceSuite.new(fixture, stage)
      @cache = {}
    end

    def collect(reports, commit, baseline)
      @before = previous(baseline)
      rows = reports.select { |row| row[:stage] == @reference.stage }
      attempts = rows.map.with_index { |row, index| proposal(row, index) }
      { stage: @reference.stage, baseline:, proposals: attempts, committed: committed(commit) }
    end

    def self.metadata(row)
      row.slice(:dirty, :commit, :exit_code).merge(saved_tests: row.dig(:tests, :status),
                                                   examples: row.dig(:examples, :status))
    end

    private

    def previous(commit)
      TestInventory.new(@workspace).files(resolve(commit)) if commit
    rescue ToolError
      nil
    end

    def resolve(commit)
      raise ToolError, "missing commit" unless valid?(commit)

      @workspace.git("rev-parse", "--verify", "#{commit}^{tree}").strip
    end

    def valid?(id) = /\A(?:\h{40}|\h{64})\z/.match?(id.to_s)

    def committed(commit)
      observe(resolve(commit)).merge(commit:)
    rescue ToolError => error
      { commit:, unavailable: error.message }
    end

    def proposal(row, index)
      saved = self.class.metadata(row)
      observe(row[:tree]).merge(saved, attempt: index)
    end

    def observe(tree)
      raise ToolError, "missing tree" unless valid?(tree)

      @cache[tree] ||= measure(tree).merge(tree:)
    rescue ToolError, SystemCallError => error
      { tree:, unavailable: error.message }
    end

    def measure(tree)
      files = TestInventory.new(@workspace).files(tree)
      changes = TestInventory.changes(@before, files)
      tests = files.keys.grep(Checks::CharacterizationFirst::TEST_FILE)
      return { changes:, project: { status: "empty" }, reference: { status: "empty" } } if tests.empty?

      @workspace.export(tree) do |source|
        { changes:, reference: @reference.measure(source), project: TestEvidence.measure(source) }
      end
    end
  end

  # Read the public log only after grading. No observations enter repair requests.
  class StageEvidence
    def initialize(directory, workspace, fixture)
      @directory = directory
      @workspace = workspace
      @fixture = fixture
    end

    def collect(stage, commit, baseline)
      Observations.new(@workspace, @fixture, stage).collect(reports, commit, baseline)
    rescue StandardError => error
      { stage:, unavailable: error.message }
    end

    def scored(outcome)
      head = @workspace.head
      return [collect("initial", head, @workspace.base)] unless outcome.follow_up_evaluated?

      initial = JSON.parse(File.read(File.join(@directory, "initial-score.json")), symbolize_names: true)
      [*initial[:observations], collect("follow_up", head, initial[:commit])]
    rescue StandardError => error
      [{ unavailable: error.message }]
    end

    def reports
      path = File.join(@directory, "verification.jsonl")
      return [] unless File.file?(path)

      File.readlines(path).map { |line| JSON.parse(line, symbolize_names: true) }
    end
  end
end
