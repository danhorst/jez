# Harness design argument

The next likely change is a second-stage task for another fixture.
It should add a task, hidden tests, and reference patch without changing agent drivers or inventing another scoring pipeline.
`Fixture` discovers optional follow-up files; `FollowUp` reuses committed-tree checks and records the transition.
Single-stage fixtures remain useful controls.
`Runner` owns ordering so the initial score exists before the second prompt is sent.

Correctness and original public behavior remain required.
Metrics, historical commit discipline, and mode selection remain visible but cannot inflate the correctness tally.
Design quality is explicitly pending review.
Installing a skill for evaluation excludes its evaluation data to prevent revealing the answer or follow-up.

The shipping insurance walkthrough is exercised by scripted agents: an initial reference, a successful extension, an omitted extension, and a failed initial implementation.
The caller files remain unchanged in the reference extension.
This demonstrates harness behavior, not superiority of the reference design or effectiveness of Jez with real agents.

## Diagnostic decisions

`Runner#run_initial` records the initial score and gives scripted tests a way to exercise the first stage alone.
`Runner#run` uses that same entry point and calls `FollowUp` when the initial result qualifies.
`FollowUp` owns the second prompt, checks, and evidence files.
A third stage or a second continuation policy would justify revisiting these responsibilities.

The quality gate uses an isolated snapshot of the committed tree and the original workspace's base.
This lets analysis measure the submitted code even when the agent has uncommitted edits.

The fixture repositories and references are benchmark inputs.
See the [development instructions](../README.md#development-and-release) for the strict check that covers Jez's implementation and tests.
