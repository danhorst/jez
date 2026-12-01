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

## Diagnostic dispositions

The ratchet review identified orchestration complexity in `Runner#run`, `FollowUp#run`, score serialization, and gate-scope grouping.
These methods describe sequential stages and their artifacts.
Keep that flow together for now; a third stage or a second continuation policy would justify extracting a stage model.
No metric suppression was added.

The suppression scanner's statement count and control parameters reflect state transitions across directives and covered lines.
Its behavioral tests currently cover the supported cases.
Revisit a dedicated directive/state representation when extending syntax support; reducing its score alone does not justify spreading that state across objects.

Integration tests have high method/Flog scores because they set up repositories and assert complete observable outcomes.
Keep setup and expectations readable together.
Extract shared setup when another scenario needs the same arrangement, rather than splitting assertions to satisfy a threshold.
Test fakes' control parameters express the external roles they simulate.

Read-only access to run/workspace data attracts FeatureEnvy findings in adapters; ownership remains with the workspace while checks consume snapshots.
Revisit if checks begin mutating repository state.
The optional follow-up flag supports testing the first stage in isolation; a second execution option would justify a named execution policy.

Formatting and missing-documentation findings were corrected.
The explicit `set` require in the suppression scanner remains for the supported Ruby 3.2+ range even though Ruby 4 reports it as redundant.
Review future diagnostics against these reasons, not as blanket exemptions.
