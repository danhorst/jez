require "json"

module JezEval
  # Read one historical trial without checking out a commit or invoking a driver.
  class SavedTrial
    def initialize(path, catalog)
      @evidence = nil
      @path = path
      @catalog = catalog
      @workspace = Workspace.new(root: File.join(path, "workspace"))
    end

    def replay
      return { omitted: "derived directory" } if @path.split("/").intersect?(%w[replay snapshot snapshots])

      analyze(read("score.json"))
    rescue StandardError => error
      { omitted: error.message }
    end

    private

    def analyze(score)
      fixture = @catalog.fixtures([score.fetch("fixture")]).first
      provenance = inputs(fixture.name, Fingerprint.new(fixture.directory).tree)
      return provenance if provenance[:omitted]

      provenance.merge(result(score, fixture))
    end

    def read(name) = JSON.parse(File.read(File.join(@path, name)))

    def inputs(name, current)
      manifest = read("../manifest.json")
      plan = trial_plan(manifest)
      return { omitted: "missing or inconsistent trial plan" } unless plan && plan["fixture"] == name

      saved = manifest.dig("fixtures", name, "sha256")
      data = { fixture: name, saved:, current:, evaluator: manifest["evaluator"] }
      data[:omitted] = "fixture digest mismatch" unless saved == current
      data
    end

    def trial_plan(manifest) = manifest.dig("trials", File.basename(@path))

    def result(score, fixture)
      raise ToolError, "missing workspace" unless File.directory?(File.join(@workspace.root, ".git"))

      @evidence = StageEvidence.new(@path, @workspace, fixture)
      stages = stages_for(score, baseline)
      { stages:, verification: @evidence.reports.empty? ? "unavailable" : "recorded", tokens: score["tokens"],
        condition: score["condition"], follow_up: score["follow_up"],
        verdicts: score.fetch("verdicts").select { |item| %w[verification correctness].include?(item["category"]) } }
    end

    def baseline
      bases = @evidence.reports.filter_map { |row| row[:base] }.uniq
      raise ToolError, "inconsistent verification bases" if bases.size > 1

      bases.fetch(0) { @workspace.base }
    end

    def stages_for(score, base)
      return [@evidence.collect("initial", score["commit"], base)] unless follow_up?(score)

      before = initial_commit
      [@evidence.collect("initial", before, base), @evidence.collect("follow_up", score["commit"], before)]
    end

    def initial_commit
      read("initial-score.json")["commit"]
    rescue Errno::ENOENT, JSON::ParserError
      nil
    end

    def follow_up?(score)
      score["follow_up"] == "evaluated" || @evidence.reports.any? { |row| row[:stage] == "follow_up" }
    end
  end

  # Discover trial roots once, including partial trials with only a verification log.
  class Replay
    def initialize(catalog)
      @catalog = catalog
      @seen = {}
    end

    def write(source, destination)
      paths = self.class.inventory(source)

      File.open(destination, "wx") do |file|
        trials = process(paths, source)
        file.write(JSON.pretty_generate(report(trials)))
      end
    rescue SystemCallError => error
      raise UsageError, error.message
    end

    def self.inventory(source)
      files = Dir.glob("**/{verification.jsonl,score.json}", base: source)
      raise UsageError, "no trial artifacts" if files.empty?

      files.map { |file| File.dirname(file) }.uniq.sort
    end

    private

    def report(trials)
      included = trials.values.select { |item| item.key?(:stages) }
      summary = included.group_by { |trial| trial[:fixture] }.transform_values { |group| summarize(group) }
      { evaluator: Provenance.new.evaluator, summary:, trials: }
    end

    def summarize(group)
      stages = group.flat_map { |trial| trial[:stages] }
      stages.group_by { |stage| stage[:stage] }.transform_values { |items| TestSummary.stages(items) }
    end

    def process(paths, source)
      @seen.clear
      paths.to_h { |path| [path, replay(source, path)] }
    end

    def replay(source, path)
      trial = File.join(source, path)
      key = identity(trial)
      return { omitted: "duplicate of #{@seen[key]}" } if @seen.key?(key)

      result = SavedTrial.new(trial, @catalog).replay
      @seen[key] = path if key && result[:stages]
      result
    end

    def identity(trial)
      files = %w[../manifest.json score.json verification.jsonl]
      files.map { |name| Digest::SHA256.file(File.join(trial, name)).hexdigest }
    rescue SystemCallError
      nil
    end
  end
end
