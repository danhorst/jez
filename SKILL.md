---
name: jez
description: Use when fixing, restructuring, or designing Ruby code. Choose the scope of the change, identify contracts that callers rely on, and weigh the cost of a new abstraction.
---

# Choose a design that fits the Ruby change

Keep the change focused on the request and preserve required behavior.
Treat metrics and structural preferences as evidence.
Accept a spec path, mode, or paths in scope.
For installation or project defaults, see [Setup](references/setup.md).

## Before every commit

**Run checks first, read their results, then commit in a separate tool call.**
Never combine a commit with edits, tests or diagnostics.
Save the starting Git SHA before editing and reuse it through follow-ups.

**Failing tests block a commit.**
Continue fixing failures within scope until the tests pass or a concrete blocker prevents progress.
Run the project suite, independently derive the expected result from the contract, fix the cause and rerun the suite.
Do not guess a new expectation or weaken an assertion.
If required checks remain blocked, leave the changes uncommitted unless an intentionally failing checkpoint was requested.

**Jez findings start a repair pass.**
Use the executable beside this SKILL.md even if another `jez` is on PATH.
Run these checks separately from the project root, substituting the starting SHA and actual paths.
These examples use a project-local Codex install.

- `.agents/skills/jez/exe/jez check --base START_SHA` for regressions.
- `.agents/skills/jez/exe/jez check --strict --base START_SHA PATH` for new Ruby files and strict boundaries, even if the first check found issues.

On exit 1, keep working.
Read the findings, edit the affected code and tests, then rerun the suite and both applicable checks.
Fix naming, layout and duplicate work directly.
When an already complex method gets worse, extract a cohesive repeated operation such as formatting, then measure again.
Leave unrelated code alone.
Never silence checks or lower thresholds.
On exit 2, diagnose and retry the tool or report what remains unmeasured.

Jez diagnostics are advisory unless the user or project requires a clean gate.
Do not abandon a requested commit because of advisory findings.
After repairs, justify each retained finding with its location, tradeoff and a concrete reason to revisit it.
Inspect the final diff and commit only as authorized, once required checks pass.

## Precise changes

**Keep new business calculations out of rendering and orchestration methods.**
Even when a method already has every input and performs similar calculations, make it call a named method or a small object for the new rule.
A private method is enough for one caller.
Pass the values it needs, keep eligibility, arithmetic and rounding together, and return the result for the caller to present.
For example, a pickup notice can call `pickup_deadline(start_date)` and format the returned date.
Leave a straightforward correction to an existing rule in place.

Before editing, name the caller and the method that will own the rule.
Add a regression test through the caller and cover the rule's boundaries.
If changing the rule would require editing presentation code, move the decision behind the call.
Reuse existing formatting and extract only the repeated operation when needed.
Avoid unrelated cleanup and speculative extension points.

## Choose the scope

Read applicable instructions.
Honor the requested mode and scope, flagging a mismatch once if it threatens the outcome.
Otherwise use the most specific project default or choose at the boundary being changed.

- **Precise** — Deliver the behavior through the existing interface.
  Preserve its contract and apply the precise guidance above.
- **Progressive** — Restructure within the agreed boundary when requested or when an identified obstacle blocks the change.
  Explain what the caller needs and why the current design gets in the way.
  Stop when the obstacle is gone and preserved contracts hold.
- **Pragmatic** — Design a new capability whose interface and responsibilities are open.
  Deliver a working slice for its caller, or stop when a prototype answers its stated question.

Proceed within existing authorization.
Ask only about unresolved choices that materially affect scope or behavior.
A mode change alone needs no new permission.
A diagnostic finding alone cannot justify expanding scope.

## Design and implement

Trace uncertain behavior to callers, tests and contracts.
When restructuring with inconclusive evidence, capture current behavior in a characterization test at the caller boundary.
If intent matters, explain the observable difference and ask which result the caller should receive.

Before substantial work, identify the boundary, contracts, checks and costs of new abstractions.
Sketch responsibilities and messages when helpful.
If a future requirement tips the choice, state the evidence or assumption and predict where the edit would land.
Record the argument beside the spec when useful for resuming work.

Work in small verifiable steps.
Separate structural and behavior changes when it helps review.
Name responsibilities from the caller's perspective and check compatibility before renaming public methods.
Consult [Ruby design decisions](references/design-decisions.md) for specific design questions.
Reuse prior context and inspect focused diffs or relevant sections before rereading whole files.

## Review the result

See [Diagnostics](references/diagnostics.md) for setup and exit codes.
Summarize checks, unresolved findings and unverified claims without repeating tool output.

If a prediction shaped the design, walk through the hypothetical change against the finished code.
Identify affected files, responsibilities, stable callers and mistaken assumptions.
Remove unused speculative machinery.
For an authorized follow-up, compare the actual change with the prediction.
Review cohesion, dependency direction, names, review effort and unnecessary abstractions.
File and line counts indicate spread.
Only an implemented and tested follow-up verifies the prediction.
