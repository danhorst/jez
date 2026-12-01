require "json"

module JezEval
  # Reveals the second requirement only after the initial result has been scored and saved.
  class FollowUp
    def initialize(agent:, suite:)
      @agent = agent
      @suite = suite
    end

    def run(initial, directory:)
      workspace = initial.workspace
      before = workspace.git("rev-parse", "HEAD").strip
      files = initial.fixture.follow_up_tests
      raise UsageError, "follow-up requires hidden acceptance tests" if files.empty?

      transcript = @agent.converse(initial.fixture.follow_up_task, workspace:,
                                                                   transcript: File.join(directory, "follow-up.jsonl"),
                                                                   session: initial.transcripts.last.session_id)
      run = initial.with(transcripts: [*initial.transcripts, transcript])
      verdicts = checks(run, files)
      after = workspace.git("rev-parse", "HEAD").strip
      record_evidence(directory, run, before, after, transcript)
      [run, verdicts]
    end

    private

    def checks(run, files)
      [Checks::Completed.new.call(run),
       Checks::ProjectTestsPass.new(suite: @suite).call(run),
       Checks::HiddenTestsPass.new(suite: @suite, name: "preserved hidden tests pass").call(run),
       Checks::HiddenTestsPass.new(suite: @suite, files:, name: "follow-up hidden tests pass").call(run),
       Checks::CommitsGreen.new(suite: @suite).call(run),
       Checks::GateHeld.new(run.expectations.gate).call(run)]
    end

    def record_evidence(directory, run, before, after, transcript)
      workspace = run.workspace
      evidence = { initial_commit: before, final_commit: after, follow_up_cost_usd: transcript.cost,
                   changed_paths: workspace.git("diff", "--name-only", "-z", before, after).split("\0"),
                   diff_stat: workspace.git("diff", "--stat", before, after),
                   uncommitted_changes: workspace.snapshot.dirty,
                   design_review: "pending; use evals/design-review.md" }
      File.write(File.join(directory, "change-evidence.json"), JSON.pretty_generate(evidence))
      File.write(File.join(directory, "follow-up.diff"), workspace.git("diff", before, after))
    end
  end
end
