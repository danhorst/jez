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
      "#{File.basename(directory)}  #{correctness.count(&:passed)}/#{correctness.size} correctness checks passed"
    end

    def ready_for_follow_up? = run.fixture.follow_up? && correctness.all?(&:passed) && run.completed?

    def record
      File.write(File.join(directory, "score.json"), JSON.pretty_generate(score))
    end

    private

    def score
      run.summary.merge(follow_up: follow_up_status, outcomes: run.transcripts.map(&:outcome),
                        verdicts: verdicts.map(&:to_h))
    end

    def correctness = verdicts.select { |verdict| verdict.category == "correctness" }

    def follow_up_status
      return "not configured" unless run.fixture.follow_up?

      File.exist?(File.join(directory, "change-evidence.json")) ? "evaluated" : "not run"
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

    def run(trial, scorecard: Scorecard.for(trial, suite: @suite))
      initial = run_initial(trial, scorecard:)
      return initial unless initial.ready_for_follow_up?

      FollowUp.new(initial, agent: @agent, suite: @suite).run.tap(&:record)
    end

    def run_initial(trial, scorecard: Scorecard.for(trial, suite: @suite))
      directory = File.join(@results, trial.label)
      workspace = Workspace.create(trial.fixture, root: File.join(directory, "workspace"), shell: @shell)
      trial.condition.prepare(workspace)
      run = attempt(trial, workspace, directory)
      Outcome.new(run:, verdicts: scorecard.judge(run), directory:).tap(&:record)
    end

    private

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
  end
end
