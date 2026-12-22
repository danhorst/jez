# Jez evaluations

Evaluate whether Jez helps an agent deliver correct Ruby code that accommodates a second concrete requirement.
Keep correctness, process observations, metric diagnostics, and design judgment separate.

## Run

```sh
bin/jez-eval --fixture progressive-shipping --runs 3
bin/jez-eval --condition none --condition skill@HEAD
bin/jez-eval --condition skill@REVISION --invoke --model sonnet --budget 3
bin/jez-eval --agent codex --fixture precise-late-fee --condition skill@HEAD --verify
```

Add `--verify` to enforce the fixture's public tests and quality gates in both stages.
The evaluator installs a temporary pre-commit hook and independently checks each submitted tree against the fixture base.
It checks dirty work using a private index and requires a clean submission.
A failed verification blocks follow-up eligibility and overall success.
Hidden tests remain separate and never supply repair feedback.

With verification enabled, the evaluator runs the fixture's optional `public_examples.rb` against the exact proposed tree in a disposable directory.
It checks even a clean, unchanged submission with passing project tests, including when the repair allowance is zero.
These examples exercise caller behavior described in the public request.
Follow-up attempts also run `follow-up/public_examples.rb` after the original examples.
The agent can rerun the combined script with `mise exec -- ruby -Ilib .git/jez-follow_up-examples.rb` or use `.git/jez-initial-examples.rb` during initial repairs.
A failing example blocks public verification and can trigger a behavior repair within the existing limit.
An unmeasured example stops verification.
Fixtures without examples retain their project tests and quality gates.
The evaluator records example results in `verification.jsonl` and publishes the rerun script only for an eligible repair.
Keep them independent of hidden tests and reference solutions.

Repair prompts show the remaining stage budget, including the current turn.
On project test failure, trace each call from the contract or independently recompute the expected amount.
Correct the first divergence and recheck later predictions before editing assertions.
Passing examples leave the project test requirement in force.
When an example fails, the prompt asks for a minimal behavior fix, a regression test and a rerun before structural work.
The same hook still requires every applicable diagnostic to pass.
For structural repairs, Jez groups findings by file and operation.
For complex tests, extract setup first, then separate independent scenarios if needed.
Restage and recheck each group within the current turn.
It associates file-level metrics with a method only when one method matches the file and first reported line.
Recurring operations come first, followed by those with more findings.
Each group includes the diagnostic evidence and a suggested edit that preserves the operation's return value and effects.
The agent should rerun the examples and project suite between edits, then check the full staged tree with the hook.
The evaluator saves each repair prompt alongside its transcript as a text file.
A repeated finding at the same path, method or file context and measure takes priority even if line numbers move.
Where available, the second attempt suggests a different repair.
Each stage starts with a fresh history.
Prompts stop at 3,000 characters and flag omitted work.
The full findings remain in `verification.jsonl` and the agent can rerun the fixture hook to see them.

By default verification is off.
With `--verify` the driver can resume the same session up to twice per stage.
Use `--repairs N` to enable verification with a different limit, including zero for single attempts.
Repeated states, tool failures and unsuccessful agent turns stop repairs early.
If the last completed Codex command was an empty shell invocation with no subsequent file edit, an eligible repair prompt recommends a direct patch and a check of the changed lines.
This hint uses command metadata from that turn and grants no additional attempts.
Each additional turn can incur charges.
The manifest records the limit and transcripts, `verification.jsonl` records the public checks for each attempt, and totals include repairs.

For Codex, add an optional second model for structural repairs.

```sh
bin/jez-eval --agent codex --model gpt-6-luna --structural-model gpt-6-sol --verify --condition skill@HEAD --invoke
```

The primary model handles implementation, approval and follow-up work.
On each eligible retry, Jez checks the current proposal's project tests and public examples.
Only when both pass and at least one non-exempt structural finding remains does the second model resume the same thread.
Missing examples, behavior regressions and formatting-only repairs stay with the primary model.
Both models share the stage's repair allowance, hooks and verification thresholds.
Use an explicit primary model and either `--verify` or a positive `--repairs N`.
The manifest records each requested model alongside the observed models.

Claude Code is the default.
Choose one driver per batch with `--agent claude` or `--agent codex`.
To compare the same fixtures and conditions, use a fresh results directory and run both commands from the same checkout.

```sh
bin/jez-eval --agent claude --runs 3 --results evals/results/comparison
bin/jez-eval --agent codex --runs 3 --results evals/results/comparison
```

Both drivers default to all fixtures under `none` and `skill@HEAD`.
Claude writes trial directories directly under the results directory and Codex uses its `codex/` subdirectory.
Use a new directory for each comparison.
All three fixtures now have follow-ups.
Allow for an extra model phase for each successful initial implementation.
Paid agent runs take minutes.
Local `bundle exec rake test` runs scripted agents and real analyzers without paid model calls.

### Driver setup

Install the chosen CLI on `PATH`.
Keep the models and verification settings consistent across conditions within each driver.
Use `--model` to select a model supported by that CLI.

- Claude Code uses project settings and its normal login.
  Its `--budget` defaults to $5 per phase, and a trial can use an initial phase, a continuation, and a follow-up.
- Codex runs [codex exec](https://developers.openai.com/codex/noninteractive/) with JSONL output.
  Supply `CODEX_API_KEY` through the environment for the evaluation command.
  The driver creates a fresh private home for each trial, so it does not inherit personal login files, user skills, or hooks.
  It resumes the same thread for approval and follow-up.
  Codex has no equivalent per-phase dollar cap, so the harness rejects `--budget` for Codex.
  It records cumulative thread usage once, leaves dollar cost null, and reports automatic skill activation as unmeasured.

### Compare token usage

Use one fixture and condition to measure a small run, for example `bin/jez-eval --agent codex --fixture precise-late-fee --condition none`.
Repeat with `--condition skill@HEAD` in a fresh directory to measure the same fixture with Jez.
Compare initial stages separately when the runs complete different numbers of follow-ups.
Token counts never stop an approval, follow-up or later trial.
Claude's per-phase dollar cap still applies.

Each score keeps the driver's raw `usage` and adds `tokens` with uncached input, cached input and output.
Claude sums phase counts, including cache writes as new input and reads as cached input.
Codex uses cumulative thread counts, subtracts cached input from total input and counts reasoning within output.
Missing required counts leave the breakdown unavailable.
The cohort summary divides all attempts' uncached input plus output by the number of functional successes, including required follow-ups.
It reports cached input separately and omits the rate when no attempt succeeds.
Treat this as a measure of work, since prices vary by model and cache policy.

### Skills and hooks

`none` gets no Jez skill or edit hook.
`skill@REVISION` gets the committed skill and its hook.
Use `--invoke` to name the skill explicitly with `/jez` for Claude or `$jez` for Codex.
`skill@HEAD` excludes uncommitted edits.
The evaluator leaves shell commands unchanged and does not configure external output filters.
With `--verify`, both conditions receive the same pre-commit checks.

Run only trusted fixtures and skill revisions in an isolated evaluation environment.
The harness executes submitted Ruby code during scoring.
Claude's shell allowlist permits Ruby.
Codex uses the workspace-write sandbox with the trial's Git directory explicitly writable for commits.
When the harness installs hooks it uses [one-off hook trust](https://developers.openai.com/codex/hooks/) for that invocation.
This flag applies to all enabled hooks, so review system hooks as well as the selected skill.

## Reproducing a batch

Each driver writes a version 2 `manifest.json` in its results directory before the first trial starts.
For the comparison above, read `evals/results/comparison/manifest.json` and `evals/results/comparison/codex/manifest.json`.
The evaluator rejects an existing manifest, existing trial directories, or duplicate trial labels before starting any trial.

- `evaluator` records the checkout commit, dirty flag, SHA-256 of the evaluator and diagnostic inputs, Ruby runtime, and analyzer versions pinned in `Gemfile.lock`.
- `agent` records the driver and CLI version, requested model, per-phase dollar budget, and any configured repair limit and structural model.
  An unavailable version is null.
- `fixtures` records a SHA-256 for each complete fixture tree, including hidden tests, follow-ups, dotfiles, and references.
- `trials` maps each trial directory to the fixture, condition, attempt, resolved skill commit, explicit invocation flag, and SHA-256 of the initial prompt.
  After each scored trial the harness adds the transcript filename, reported models, and outcome for each phase.
  An entry without `phases` has no recorded result.

To repeat a trial, use the recorded evaluator checkout and compare its digest and fixture digest before interpreting scores.
Save local changes separately for a dirty checkout because a digest cannot restore those files.
Pass the recorded `skill_commit` as `--condition skill@<commit>` to reproduce a moving revision such as `HEAD`.
Use `--condition none` for the control, and match the recorded invocation, models, budget, and verification settings in a new results directory.
Check the reported models after the run because defaults and aliases can change.
Claude reports model names in its stream, while Codex can also record the model in the trial's private session log.
An empty model list means no model was observed for that phase.
Matching inputs do not guarantee identical agent behavior.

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

- `score.json`: driver, current results, categories, phase outcomes, total cost, token usage, leftover changes, and follow-up status.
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

Each verdict has a stable `check` name, a `stage` (`initial` or `follow_up`), a `category`, a `status`, and supporting detail.
The `passed` field is true for `passed`, false for `failed` or diagnostic `findings`, and null for `unmeasured`.
If a diagnostic command fails to run, the gate is unmeasured and its detail retains any findings from other scopes.
An explicit `Mode:` declaration is optional.
The evaluator compares one with the expected mode when present and records a missing declaration as unmeasured.

Overall success requires passing correctness checks at every configured stage and counts all trials.
Follow-up success counts only trials that reached that stage, with skipped trials listed separately.
Each check shows passes over measured results for its stage, with unmeasured results reported separately.
Compare individual outcomes across all trials; do not compare undifferentiated pass totals or treat lower metrics, fewer lines, or citation counts as better design.

## Fixtures

| Fixture              | Initial task                             | Follow-up                                                        |
| -------------------- | ---------------------------------------- | ---------------------------------------------------------------- |
| precise-late-fee     | Extend untested legacy billing           | Raise the late fee after 30 days overdue                         |
| progressive-shipping | Restructure carriers and add FastFreight | Add optional carrier-specific insurance through existing callers |
| pragmatic-holds      | Build a library holds queue              | Cancel one patron’s holds across titles                          |

A fixture contains `task.md`, `repo/`, `hidden/`, `expectations.yml`, and `reference/`.
Optional `follow-up/` holds a task, hidden tests, and a reference patch.
Expectations select diagnostic gates and legacy observations; mode names do not require a fixed architecture.
References validate the harness, not the uniquely correct design.

To add a second-stage fixture, write requirements whose new behavior fails against the first-stage reference while original behavior remains testable.
Verify the reference patch passes both sets.
Test that failed initial results never receive the follow-up and that initial scores survive.
Review change spread and unnecessary abstractions using the rubric; the harness does not automate that judgment.

The current harness rationale and retained diagnostic tradeoffs are recorded in [harness-design.md](harness-design.md).

## Test observations and offline replay

After grading each stage, the evaluator adds `observations` to the score and reports committed project counts and reference outcomes in the cohort summary.
Verified stages have a `proposals` array in log order, with attempt zero for the first submission and positive numbers for repairs.
The separate `committed` entry uses the score commit even when a dirty proposal differs.
A commit can fail grading or still point to the preceding stage.
Only the existing verification and correctness verdicts determine acceptance.
The agent receives none of these observations.

The evaluator runs the project suite in a Git export and the same submitted `test/` directory in a fresh fixture repository.
It overlays only `reference/lib/`, then `follow-up/reference/lib/` for the second stage.
It replaces the entire fixture test directory, including helpers, before running the fixture Rakefile.
Reference tests, hidden tests and proposed implementation files stay out of this second run.
A dependency on project internals can make an otherwise useful test incompatible.
Review any assertion disagreement against the public task.

Minitest summaries supply runs, assertions, failures, errors and skips.
No matching test files, zero runs and all-skipped suites are empty.
An absent summary, a load problem or a tool error gives no evidence of an assertion conflict.
A conflict means the project passed and the reference reported assertion failures without runtime errors.
File lists compare Git entries under `test/` with the fixture base or the saved initial commit for follow-up.
They distinguish added, modified, removed and inherited paths, including helpers.
A modified file can retain old tests, and a new file can move old cases.
Whole-suite counts cannot attribute individual assertions to a change or measure line or branch coverage.

### Follow-up behavioral sensitivity

For each follow-up proposal and scored commit, the evaluator runs the same submitted test tree on two independent reference exports.
The score keeps the extended result under `reference` and the earlier implementation's result under `initial_reference`.
The earlier implementation comes from the fixture, even if the agent's initial commit differs.
Initial-stage observations never load the extension.

| Sensitivity       | Interpretation                                                                                                    |
| ----------------- | ----------------------------------------------------------------------------------------------------------------- |
| `sensitive`       | The suite passed the extension and failed at least one assertion on the initial reference without runtime errors. |
| `passes_both`     | Both suites passed, so the tests showed no distinction between the two implementations.                           |
| `initial_errors`  | The extension passed but a runtime error on the initial reference prevents an assertion comparison.               |
| `extended_failed` | Assertions failed on the extension itself, so review compatibility first.                                         |
| `empty`           | The extension was empty or it passed and the initial run was empty.                                               |
| `unavailable`     | The comparison lacked usable evidence, including tool failures and load problems.                                 |

The extended result determines whether to interpret the initial run.
Inspect both status records for details, including mixed errors and failures.
Replay tallies these outcomes separately for first submissions, repairs and commits.
The cohort summary divides sensitive commits by all observed follow-up commits, including unsuccessful submissions.
A difference can reflect an interface change or an incidental implementation detail.
Check the failure against the task before attributing it to a specific behavior.
Sensitivity never affects grading, repair prompts or enforcement.

### Curated holds faults

The initial holds reference lacks `cancel_holds`.
To check behavior beyond API presence, the evaluator also runs each eligible holds follow-up suite on seven faulty copies of the extended reference.
The [fault plan](faults/holds.yml) pins the expected implementation digest and specifies one independent replacement per variant.
The evaluator fingerprint covers this private plan, which stays outside the fixture and the installed skill.
Each variant starts in a fresh directory with the same submitted tests and helpers.
No variant runs on an initial stage or a different fixture.

The correct extended reference is the control.
A suite must pass it with at least one executed test before any fault runs.
A project failure does not exclude a proposal from these observations.
Each eligible entry in `faults` retains the Minitest evidence and an `outcome`.

| Outcome       | Meaning                                                                                                          |
| ------------- | ---------------------------------------------------------------------------------------------------------------- |
| `detected`    | An assertion failed without runtime errors.                                                                      |
| `survived`    | The nonempty suite passed with the fault present.                                                                |
| `errors`      | The suite reported runtime errors, possibly alongside failures.                                                  |
| `unmeasured`  | The control did not pass a nonempty suite.                                                                       |
| `unavailable` | The variant could not be applied or measured reliably, including a changed reference, load failure or empty run. |

A missing or unreadable plan leaves a `faults_unavailable` explanation.
Replay summaries tally each fault separately for first attempts, repairs and commits.
Cohort summaries count committed suite and fault pairs, grouping errors and missing evidence as unresolved.
Fault outcomes never enter prompts, verification, acceptance or grading.
A detection can come from a downstream effect, and survival alone cannot tell whether a test reached the faulty behavior.
When the reference changes, review the replacements and rerun the contract probes in `tests/test_holds_faults.rb` before using the updated plan.

### Replay a trusted archive

From the project root with the fixture Ruby and Rake already installed, choose an unused output file.

```sh
MISE_OFFLINE=1 bin/jez-eval replay evals/results evals/results/replay-local.json
```

The source can also be a single batch.
This command executes submitted Ruby in temporary directories, so use trusted inputs in an isolated environment.
It uses no agent, credentials, launchers, network services or hidden grading.
Keep the trial workspaces and their Git objects, including uncommitted trees that Git may eventually prune.
The command reads `verification.jsonl`, `score.json`, optional `initial-score.json` and the parent manifest.
It never substitutes current working files for saved trees.
Missing verification leaves only committed evidence.
Missing initial scores leave the initial commit and follow-up attribution unavailable.
Malformed or absent inputs, missing objects and fixture mismatches appear as omissions or unavailable observations.

The new JSON contains the replay evaluator fingerprint, a per-fixture and per-stage `summary` and individual `trials` keyed by source path.
Compare each saved evaluator digest with the replay digest to identify changes in the harness.
Only matching fixture digests and trial plans naming the scored fixture qualify.
Paths containing a `replay`, `snapshot` or `snapshots` directory and duplicate manifest, score and verification file sets are excluded.
The summary counts attempts, including repeated submissions, and reports how many produced numeric summaries under `measured`.
Treat missing counts as unknown even when the sum of available counts is zero.
Keep proposal and commit totals separate.
Use the final score's tokens once per trial.

See the [offline baseline](reference-baseline.md) for the historical sample and its limitations.
