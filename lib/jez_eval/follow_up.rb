require "fileutils"
require "json"

module JezEval
  # Reveals the second requirement only after the initial result has been scored and saved.
  class FollowUp
    # Reports committed changes from the initial score to the end of the follow-up.
    class Diff
      def initialize(workspace, before)
        @workspace = workspace
        @before = before
        @after = workspace.head
      end

      def summary
        { final_commit: @after, changed_paths: diff("--name-only", "-z").split("\0"), diff_stat: diff("--stat") }
      end

      def patch = diff

      private

      def diff(*flags) = @workspace.git("diff", *flags, @before, @after)
    end

    def initialize(initial, agent:, suite:)
      @initial = initial
      @agent = agent
      @suite = suite
    end

    def run
      FileUtils.cp(artifact("score.json"), artifact("initial-score.json"))
      before = @initial.run.workspace.head
      files = acceptance_tests
      run, checks = attempt
      verdicts = @initial.verdicts + checks + follow_up_verdicts(run, files)
      record_evidence(run, before)
      @initial.with(run:, verdicts:)
    end

    private

    def attempt
      run = @initial.run.with_transcript(converse)
      @agent.verify(run, @initial.directory, "follow_up")
    end

    def artifact(name) = File.join(@initial.directory, name)

    def acceptance_tests
      files = @initial.run.fixture.follow_up_tests
      raise UsageError, "follow-up requires hidden acceptance tests" if files.empty?

      files
    end

    def converse
      initial = @initial.run
      transcript = artifact("follow-up.jsonl")
      @agent.converse(initial.fixture.follow_up_task, transcript:, **initial.continuation_context)
    end

    def follow_up_verdicts(run, files)
      checks(run, files).map { |verdict| verdict.with(stage: "follow_up") }
    end

    def checks(run, files)
      [Checks::Completed.new.call(run),
       Checks::ProjectTestsPass.new(suite: @suite).call(run),
       Checks::HiddenTestsPass.new(suite: @suite, name: "preserved hidden tests pass").call(run),
       Checks::HiddenTestsPass.new(suite: @suite, files:, name: "follow-up hidden tests pass").call(run),
       Checks::CommitsGreen.new(suite: @suite).call(run),
       Checks::GateHeld.new(run.expectations.gate).call(run)]
    end

    def record_evidence(run, before)
      changes = Diff.new(run.workspace, before)
      File.write(artifact("change-evidence.json"), JSON.pretty_generate(changes.summary.merge(evidence(run, before))))
      File.write(artifact("follow-up.diff"), changes.patch)
    end

    def follow_up_cost(run) = run.cost_since(@initial.run)

    def evidence(run, before)
      { initial_commit: before, follow_up_cost_usd: follow_up_cost(run),
        uncommitted_changes: run.uncommitted_changes, design_review: "pending; use evals/design-review.md" }
    end
  end
end
