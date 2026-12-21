module JezEval
  # One trial's result: the workspace the agent left, what it said in each phase, and what it had done
  # when the first phase ended.
  Run = Data.define(:trial, :workspace, :transcripts, :checkpoint) do
    def fixture = trial.fixture

    def condition = trial.condition

    def expectations = fixture.expectations

    def text = transcripts.map(&:text).join("\n")

    def cost
      transcripts.sum(&:cost) if transcripts.all?(&:cost)
    end

    def cost_since(previous)
      with(transcripts: transcripts.drop(previous.transcripts.size)).cost
    end

    def skills_reported? = transcripts.all?(&:skills)

    def skills = transcripts.flat_map(&:skills).compact

    # Whether a skill loaded under its own name or namespaced by a plugin.
    def loaded?(skill) = skills.any? { |loaded| loaded.to_s.split(":").last == skill }

    def completed? = transcripts.last.outcome == "success" && uncommitted_changes.empty?

    def uncommitted_changes = workspace.snapshot.dirty

    def with_transcript(transcript) = with(transcripts: [*transcripts, transcript])

    def continuation_context = { workspace:, session: transcripts.last.session_id }

    def tokens
      TokenCounts.from(usage) if transcripts.all? { |phase| TokenCounts.reported?(phase) }
    end

    def summary
      { fixture: fixture.name, condition: condition.name, cost_usd: cost, usage:, tokens: tokens&.to_h,
        commit: workspace.head, uncommitted_changes: }
    end

    private

    def usage = transcripts.reduce({}) { |total, phase| phase.accumulate_usage(total) }
  end
end
