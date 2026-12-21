require "fileutils"
require "json"
require "tempfile"
require "time"

module JezEval
  # One immutable batch plan plus observations from each finished trial.
  class Manifest
    def initialize(directory, provenance: Provenance.new)
      @document = {}
      @directory = directory
      @provenance = provenance
      @path = File.join(directory, "manifest.json")
    end

    def start(options, trials)
      validate(trials.map(&:label))
      @document = { schema_version: 2, started_at: Time.now.utc.iso8601, evaluator: @provenance.evaluator,
                    agent: options.agent_settings(@provenance), runs: options.runs,
                    fixtures: fixtures(trials), trials: trials.to_h { |trial| [trial.label, plan(trial)] } }
      publish { |file| File.link(file, @path) }
    end

    def record(outcome)
      label = outcome.run.trial.label
      @document.fetch(:trials).fetch(label)[:phases] = phases(outcome.run)
      publish { |file| File.rename(file, @path) }
    end

    private

    def validate(labels)
      raise UsageError, "no trials selected" if labels.empty?
      raise UsageError, "duplicate trial directories" unless labels.uniq == labels

      paths = [@path, *labels.map { |label| File.join(@directory, label) }]
      existing = paths.find { |path| File.exist?(path) || File.symlink?(path) }
      raise UsageError, "results already exist at #{existing}; choose a fresh directory" if existing
    end

    def fixtures(trials)
      trials.map(&:fixture).uniq.to_h do |fixture|
        [fixture.name, { sha256: Fingerprint.new(fixture.directory).tree }]
      end
    end

    def plan(trial)
      condition = trial.condition
      { fixture: trial.fixture.name, condition: condition.name, attempt: trial.attempt,
        skill_commit: condition.commit, invoked: condition.skill? && !condition.triggers?,
        prompt_sha256: Digest::SHA256.hexdigest(trial.prompt) }
    end

    def phases(run)
      run.transcripts.map do |phase|
        info = phase_info(phase)
        info[:requested_model] = phase.requested_model if @document.dig(:agent, :structural_model)
        info
      end
    end

    def phase_info(phase)
      { transcript: File.basename(phase.path), models: phase.models, outcome: phase.outcome }
    end

    def publish
      FileUtils.mkdir_p(@directory)
      Tempfile.create("manifest", @directory) do |file|
        file.write(JSON.pretty_generate(@document))
        file.close
        yield file.path
      end
    rescue SystemCallError => error
      raise ToolError, "cannot write experiment manifest: #{error.message}"
    end
  end
end
