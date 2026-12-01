require "fileutils"
require "json"

module JezEval
  # One attempt at one fixture under one condition.
  Trial = Data.define(:fixture, :condition, :attempt) do
    def label = "#{fixture.name}-#{condition.slug}-#{attempt}"

    def prompt = condition.prompt(fixture.task)

    def approval? = fixture.expectations.approval
  end

  # A scored run, and where its workspace and transcripts were kept.
  Outcome = Data.define(:run, :verdicts, :directory) do
    # Outcomes of the same fixture under the same condition belong together.
    def cohort = [run.fixture.name, run.condition.name]

    def to_s
      required = verdicts.select { |verdict| verdict.category == "correctness" }
      "#{File.basename(directory)}  #{required.count(&:passed)}/#{required.size} correctness checks passed"
    end
  end

  # Takes a trial through the agent, then scores and records it.
  class Runner
    APPROVAL = "Approved. Proceed with the plan.".freeze

    def initialize(agent:, results:, suite: Suite.new, shell: Shell.new)
      @agent = agent
      @results = results
      @suite = suite
      @shell = shell
    end

    def run(trial, scorecard: Scorecard.for(trial, suite: @suite), follow_up: true)
      directory = File.join(@results, trial.label)
      workspace = Workspace.create(trial.fixture, root: File.join(directory, "workspace"), shell: @shell)
      trial.condition.prepare(workspace)
      run = attempt(trial, workspace, directory)
      verdicts = scorecard.judge(run)
      record(directory, run, verdicts)
      if follow_up && trial.fixture.follow_up? && ready_for_follow_up?(run, verdicts)
        FileUtils.cp(File.join(directory, "score.json"), File.join(directory, "initial-score.json"))
        initial_results = verdicts.map { |verdict| verdict.with(check: "initial #{verdict.check}") }
        run, verdicts = FollowUp.new(agent: @agent, suite: @suite).run(run, directory:)
        verdicts = initial_results + verdicts
        record(directory, run, verdicts)
      end
      Outcome.new(run:, verdicts:, directory:)
    end

    private

    def ready_for_follow_up?(run, verdicts)
      verdicts.select { |verdict| verdict.category == "correctness" }.all?(&:passed) &&
        run.transcripts.last.outcome == "success" && run.workspace.snapshot.dirty.empty?
    end

    def attempt(trial, workspace, directory)
      first = @agent.converse(trial.prompt, workspace:, transcript: phase(directory, 1))
      checkpoint = workspace.snapshot
      transcripts = [first]
      if trial.approval? && checkpoint.commits.empty? && checkpoint.dirty.empty?
        transcripts << @agent.converse(APPROVAL, workspace:, transcript: phase(directory, 2),
                                                 session: first.session_id)
      end
      Run.new(trial:, workspace:, transcripts:, checkpoint:)
    end

    def phase(directory, number) = File.join(directory, "phase-#{number}.jsonl")

    def follow_up_status(directory, fixture)
      return "not configured" unless fixture.follow_up?

      File.exist?(File.join(directory, "change-evidence.json")) ? "evaluated" : "not run"
    end

    def record(directory, run, verdicts)
      score = { fixture: run.fixture.name, condition: run.condition.name, cost_usd: run.cost,
                commit: run.workspace.git("rev-parse", "HEAD").strip,
                uncommitted_changes: run.workspace.snapshot.dirty,
                follow_up: follow_up_status(directory, run.fixture),
                outcomes: run.transcripts.map(&:outcome), verdicts: verdicts.map(&:to_h) }
      File.write(File.join(directory, "score.json"), JSON.pretty_generate(score))
    end
  end
end
