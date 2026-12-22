---
name: jez
description: Use when fixing, restructuring, or designing Ruby code. Choose the scope of the change, identify contracts that callers rely on, and weigh the cost of a new abstraction.
---

# Choose a design that fits the Ruby change

Keep the change focused on the request and preserve required behavior.
Treat metrics and structural preferences as evidence.
Accept a spec path, mode, or paths in scope.
For installation or project defaults, see [Setup](references/setup.md).

## Derive test expectations

Before writing an assertion, work out the expected result independently from the public contract and existing caller behavior.
Assert only promised details, including return values and formatting when specified.

Before writing a stateful test, sketch one line per scenario.
Use `starting state → action → expected changes → what stays unchanged`.
Walk through the setup to confirm the required states and eligible choices exist just before the action.
Name the public call that will verify each prediction.

Before running a stateful test, record each call in scratch notes using `state before → call → predicted result → state after`.
Trace who owns each resource after every call.
Carry the predicted changes, remaining order and unchanged state into the next call.
On failure, find the first disagreement with the contract and recompute later predictions before changing an assertion.
Use separate tests with fresh setup for mutually exclusive outcomes.
For example, test completion and expiry separately.
A completed request cannot later expire.
Check who is still eligible immediately before advancing the clock.

For each behavior change, including a follow-up, add or extend a caller test that distinguishes the new rule from the previous behavior.
For a new API, identify a plausible wrong result and the assertion that would catch it.
A missing method can stop the test before it checks any behavior.
Run the focused test and confirm the new assertion ran.

Choose test data that exposes mistakes in selection and scope.

- When order matters, give the operation at least two eligible candidates for the same resource.
  For FIFO, enqueue B before A so alphabetical order would give the wrong result.
  After the first allocation, check that B received the item and A is still waiting.
  Allocate a second item and verify A receives it next.
- For a bulk change, include multiple matching records and an unrelated record with existing state.
  Use public queries or subsequent calls to verify which records changed and what stayed unchanged.
  Check any specified count as well.
  The right total can hide a change to the wrong record.

For calculations, work through one concrete input in the caller's units.
Apply rates, minimums, rounding and adjustments in contract order, then include only the components this caller returns.
Use an independently calculated expected value.
Never call the method under test to compute it.

## First pass for pragmatic work

For a small new capability, implement the full requested public interface and its caller tests together in the first edit.
Run the suite in this turn before staging or committing.
Confirm the caller tests actually ran.
A successful Rake task can run zero tests.
If a test cannot load the implementation, create it now and rerun the suite.

For a shared resource, route arrivals, returns and releases through one operation when they follow the same rule.
In Ruby, an assignment returns the assigned value.
If the contract says `nil`, update the state and explicitly return `nil` on that branch.
Keep the recipient as the result on the transfer branch when required.

Test the **same operation** with and without a recipient.
When a return value is specified, assert both the return value and the result of the next public call.
For an operation that promises only a state change, verify it through a public query and leave its return value unconstrained.

- With an empty FIFO queue, return one resource, check the specified result with an assertion such as `assert_nil`, then prove the first request gets it immediately and the second waits.
- With a nonempty FIFO queue, return one resource, check the oldest waiter receives it and verify the caller gets the promised result.

For “older than N days”, test that day N is still valid and day N + 1 expires.
Count from the event that starts the window and restart it on reassignment when required.

## Before every commit

**Run checks first, read their results, then commit in a separate tool call.**
Never combine a commit with edits, tests or diagnostics.
Save the starting Git SHA before editing and reuse it through follow-ups.

**Failing tests block a commit.**
Continue fixing failures within scope until the tests pass or a concrete blocker prevents progress.
Run the project suite, independently derive the expected result from the contract, fix the cause and rerun the suite.
Do not guess a new expectation or weaken an assertion.
If setup contradicts the scenario, split the cases and retain coverage of both outcomes.
If required checks remain blocked, leave the changes uncommitted unless an intentionally failing checkpoint was requested.

**When the project enforces [verification](references/verification.md), stage the intended changes and run `jez verify --staged --base START_SHA`.**
Use the project’s verifier and add `--strict` for strict boundaries.
This runs the suite and diagnostics together.
If the repository installed a Jez pre-commit hook, run it before committing to check the same policy.
On failure, finish the repair in this turn.
Check the original requirements for unfinished behavior before fixing diagnostics.
Add a caller-level test for each gap and rerun it after structural edits.
Treat overlapping length, complexity and duplication findings on one method as a single edit.
In a long test, extract a named setup helper and leave the action and assertions visible.
In production code, extract one branch or loop body with its return value and side effects intact.
When moving state, update all readers and writers together.
Rerun examples and tests after each edit, then restage and repeat verification until exit 0.
Work from the current files, including staged additions absent from HEAD.
For ratchet findings, compare the reported lines with your diff.
An earlier occurrence may predate your change.
An empty shell command can exit successfully without editing anything.
Use the edit tool directly for a small patch and confirm the intended lines changed with `git diff HEAD` or by reading back a new file.
If nothing changed, reread the target and retry with a smaller patch in this turn.
Never bypass a hook or grant yourself an exception.

**Jez findings start a repair pass.**
Use the executable beside this SKILL.md even if another `jez` is on PATH.
Without enforced verification, run these checks separately from the project root, substituting the starting SHA and actual paths.
These examples use a project-local Codex install.

- `.agents/skills/jez/exe/jez check --base START_SHA` for regressions.
- `.agents/skills/jez/exe/jez check --strict --base START_SHA PATH` for new Ruby files and strict boundaries, even if the first check found issues.

On exit 1, keep working.
Read the findings, edit the affected code and tests, then rerun the suite and both applicable checks.
Document each new class or module with its responsibility.
Reuse repeated reads through a local variable and simplify awkward multiline calls with named intermediate values.
Preserve state changes and public signatures.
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
- **Pragmatic** — Build a new capability through the requested public interface.
  Cover every requested operation unless the user asks for a narrower prototype.
  Test interleaved operations where creation order differs from completion order.
  Check which event starts each deadline, its exact boundary, return values and errors.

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
