# Harness design argument

Billing and holds now use the same second-stage flow as shipping.
Each extension added a task, hidden tests, and a reference patch without changing agent drivers or the scoring pipeline.
`Fixture` discovers optional follow-up files; `FollowUp` reuses committed-tree checks and records the transition.
`Runner` owns ordering so the initial score exists before the second prompt is sent.

Correctness and original public behavior remain required.
Metrics, historical commit discipline, and mode selection remain visible but cannot inflate the correctness tally.
Design quality is explicitly pending review.
Installing a skill for evaluation excludes its evaluation data to prevent revealing the answer or follow-up.

In the billing reference, the rate change stays in `Billing::LateFee` and its tests.
The holds reference adds withdrawal from each waiting line and shares the desk’s removal logic between expiry and cancellation.
It routes released copies through the existing arrival policy.
The scripted tests run each new acceptance suite against the initial commit to establish that the second requirement changes observable behavior.
Both suites must pass on the extended commit.

The shipping insurance walkthrough is exercised by scripted agents: an initial reference, a successful extension, an omitted extension, and a failed initial implementation.
The caller files remain unchanged in the reference extension.
This demonstrates harness behavior, not superiority of the reference design or effectiveness of Jez with real agents.

## Agent setup

The condition prepares the fixture first so the agent can add its own settings alongside the skill.
Each agent implements `prepare(workspace)` and returns the settings it applied for the score.
Both drivers probe for their own RTK hook once per batch unless `--no-rtk` is set.
Claude installs project settings and allows the rewritten commands on each invocation.
Codex uses a fresh home outside the Git tree for the trial's hooks and resumable session.
The repository skill lives in `.agents/skills/jez` so the no-skill condition can run without personal skills.
Claude reports usage per phase and Codex reports cumulative thread totals, so each transcript owns how its usage combines with earlier phases.
The score records whether the hook was installed, without assuming any particular command was rewritten.

## Batch evidence

The CLI records one plan per driver before starting work and updates it atomically after each scored trial.
Trial labels connect the manifest to the existing score and transcript files.
The skill condition resolves the requested revision once and uses that same commit for every archive in the batch.
The evaluator and fixture digests capture working files independently of the committed skill.
Only the transcript adapters interpret driver-specific model evidence.
The Codex adapter reads the thread context before the next phase can append a different model.
The manifest stores model names and input digests without copying prompts, session contents, or environment variables.

## Diagnostic decisions

`Runner#run_initial` records the initial score and gives scripted tests a way to exercise the first stage alone.
`Runner#run` uses that same entry point and calls `FollowUp` when the initial result qualifies.
`FollowUp` owns the second prompt, checks, and evidence files.
A third stage or a second continuation policy would justify revisiting these responsibilities.

The quality gate uses an isolated snapshot of the committed tree and the original workspace's base.
This lets analysis measure the submitted code even when the agent has uncommitted edits.

The fixture repositories and references are benchmark inputs.
See the [development instructions](../README.md#development) for the strict check that covers Jez's implementation and tests.
