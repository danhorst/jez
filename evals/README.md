# Jez evaluations

Evaluate whether Jez helps an agent deliver correct Ruby code that accommodates a second concrete requirement.
Keep correctness, process observations, metric diagnostics, and design judgment separate.

## Run

```sh
bin/jez-eval --fixture progressive-shipping --runs 3
bin/jez-eval --condition none --condition skill@HEAD
bin/jez-eval --condition skill@REVISION --invoke --model sonnet --budget 3
```

Paid agent runs take minutes.
The budget caps each phase, not the whole trial: a trial can use an initial phase, a continuation, and a follow-up.
Local `bundle exec rake test` runs scripted agents and real analyzers without paid model calls.

`none` gets no skill or hook.
`skill@REVISION` gets the committed skill and its hook; `--invoke` explicitly names it.
`skill@HEAD` excludes uncommitted edits.
Each run uses project settings only.
The shell allowlist prevents stalls, not arbitrary code execution; Ruby is permitted.
Keep model, budget, and tasks consistent across conditions.

## Stages and artifacts

The initial prompt contains only the first requirement.
For fixtures with `approval: true`, a clean first phase with no commits may receive one continuation approving its plan.
This accommodates older skill revisions; waiting for approval is not a scored requirement.
An agent that already committed its work proceeds directly to scoring.

The harness scores and saves the initial implementation before revealing `follow-up/task.md`.
Only a successful, clean initial run with passing correctness checks proceeds.
Failed initial runs remain in the results and must count when comparing conditions.
Follow-up tests and reference code are outside the agent workspace.
Installed skill conditions omit `evals/` and `tests/` so their own bundled fixtures cannot reveal held-back requirements.

Results under `evals/results/<timestamp>/` include:

- `score.json`: current results, categories, phase outcomes, total cost, leftover changes, and follow-up status.
- `initial-score.json`: first-stage results, preserved before the follow-up.
- Phase transcripts and `follow-up.jsonl` when run.
- `change-evidence.json`: before/after commits, changed paths, diff statistics, follow-up cost, and pending review status.
- `follow-up.diff`: committed changes for the second requirement.

The final score retains initial correctness results and checks both original hidden tests and follow-up hidden tests.
Project tests run at the final commit.
Quality diagnostics use an isolated committed tree with history and combine paths sharing a gate.
A clean working tree and successful phase are required; uncommitted repairs cannot rescue committed code.

## Interpretation

| Category      | Meaning                                                                                                                                                          |
| ------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Correctness   | Completed run, project tests, hidden initial behavior, and hidden follow-up behavior. These must hold.                                                           |
| Process       | Skill discovery, mode declaration, historical commit tests, and characterization sequencing where configured. Observations, not proof of design quality.         |
| Diagnostic    | RuboCop, Reek, Flog, Flay, and suppression findings. Review the tradeoffs; a tool error means measurement failed.                                                |
| Design review | A human or separately authorized reviewer follows [design-review.md](design-review.md) using actual code and the second-change evidence. Pending until reviewed. |

The console summarizes correctness separately and labels each check's category.
Compare individual outcomes across all trials; do not compare undifferentiated pass totals or treat lower metrics, fewer lines, or citation counts as better design.

## Fixtures

| Fixture              | Initial task                             | Follow-up                                                        |
| -------------------- | ---------------------------------------- | ---------------------------------------------------------------- |
| precise-late-fee     | Extend untested legacy billing           | None; single-stage control                                       |
| progressive-shipping | Restructure carriers and add FastFreight | Add optional carrier-specific insurance through existing callers |
| pragmatic-holds      | Build a library holds queue              | None; single-stage control                                       |

A fixture contains `task.md`, `repo/`, `hidden/`, `expectations.yml`, and `reference/`.
Optional `follow-up/` holds a task, hidden tests, and a reference patch.
Expectations select diagnostic gates and legacy observations; mode names do not require a fixed architecture.
References validate the harness, not the uniquely correct design.

To add a second-stage fixture, write requirements whose new behavior fails against the first-stage reference while original behavior remains testable.
Verify the reference patch passes both sets.
Test that failed initial results never receive the follow-up and that initial scores survive.
Review change spread and unnecessary abstractions using the rubric; the harness does not automate that judgment.

The current harness rationale and retained diagnostic tradeoffs are recorded in [harness-design.md](harness-design.md).
