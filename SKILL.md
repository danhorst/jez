---
name: jez
description: Use when fixing, restructuring, or designing Ruby code. Choose the scope of the change, identify contracts that callers rely on, and weigh the cost of a new abstraction.
---

# Choose a design that fits the Ruby change

Choose the smallest design that satisfies the request.
Correct behavior and preserved contracts are requirements.
Structural preferences and metric thresholds are evidence to interpret.

Optional arguments: a spec path, a mode (`precise`, `progressive`, `pragmatic`), or paths in scope.
Respect a named mode; explain a mismatch once if it threatens the requested outcome.

For team installation or a request to initialize Jez in a project, see [Setup and project defaults](references/setup.md).

## Assess and choose

Read the request and applicable project instructions.
When existing behavior is in question, trace it to callers, tests, and documented contracts.
If the evidence is inconclusive during restructuring, capture the observed behavior in a characterization test at the caller boundary and preserve it.
If the requested outcome depends on which behavior is intended, explain the observable difference and ask which result the caller should receive.

| Mode        | Use when                                                                                                        | Where to stop                                                                                                                                |
| ----------- | --------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| Precise     | An existing interface or extension point can express the requested behavior cleanly.                            | The affected caller gets the right result, including any required compatibility.                                                             |
| Progressive | Restructuring is the requested outcome, or a specific obstacle blocks the change and restructuring is in scope. | The named obstacle is removed inside the agreed boundary and the preserved contracts still hold.                                             |
| Pragmatic   | The task leaves a new capability's interface and responsibilities open to design.                               | A working slice serves its intended caller and satisfies the agreed requirements. For a prototype, stop once it answers the stated question. |

Respect a requested mode and the project's scope rules.
Otherwise apply the most specific project default, then use the table where the project leaves the choice open.
Choose at the boundary being changed.
A new Ruby class that fills an existing extension point can still be precise.
A new capability with its own interface can be pragmatic inside a mature application.

If a precise edit exposes an obstacle, identify what the caller needs and why the existing boundary gets in the way before proposing a progressive change.
A diagnostic finding alone is insufficient reason to broaden the work.

## State the design argument

For a precise fix, the change summary can explain why the existing boundary fits and how the fix was verified.

Before substantial work, identify the boundary, the callers or contracts to preserve, and the checks that will verify them.
Explain why the chosen design fits the request and what any new abstraction costs.
A short sketch of responsibilities and messages can help when several objects must change together.

If an anticipated requirement tips the choice between two designs, name it, identify the evidence or assumption behind it, and say where the future edit would land.
Keep implementation within the current request.
Record the argument beside the spec when it will help someone resume the work.

Proceed within existing authorization.
Ask only about unresolved choices that materially affect scope or behavior.
A mode change does not itself require renewed permission; an expansion beyond authorized work does.

## Implement proportionately

Preserve required behavior and public contracts, and test the change at a meaningful boundary.
Work in small verifiable steps; separate structural changes from behavior changes when it improves reviewability.
Commit only as authorized by the task or repository workflow.

Use names that express the responsibility from the caller's perspective.
Check compatibility before renaming a public method.
For a choice about seams, sequencing, object responsibilities, or abstraction, consult [Ruby design decisions](references/design-decisions.md).

## Verify the change

Run the project's required tests and checks.
Cover the new behavior and any contracts the change puts at risk.
When a check is unavailable, say which claim remains unverified.

For a Git project using the bundled analyzers, capture the base commit before editing.
Use `jez check` for regressions in touched files and `jez check --strict` for a declared design boundary.
Review significant findings against the design argument.
Record why a remaining finding is acceptable and what would justify revisiting it.
See [Running the diagnostics](references/diagnostics.md) for commands, dependencies, and exit codes.

## Revisit the argument

If an anticipated requirement influenced the design, walk through that change against the finished code.
Name the files and responsibilities it would touch, callers that remain stable, and assumptions that proved wrong.
Remove speculative machinery that did not earn its cost.
Distinguish the walkthrough from an implemented and tested follow-up.
If the design rested entirely on the current request, finish with verification of that change.

When the user authorizes a real follow-up, compare its actual scope with any earlier prediction.
Verify both new behavior and original contracts.
Review responsibility cohesion, dependency direction, names in use, review effort, and unnecessary abstractions.
File/line counts are evidence of spread, not targets to minimize.

Done means required behavior and checks hold, significant diagnostic findings have a disposition, and the design argument reflects the actual result.
Do not claim proven changeability from a metric score or hypothetical walkthrough alone.
