# Offline test baseline, 21 December 2026

Of 37 historical trials with matching fixture inputs, 22 reached follow-up and 18 passed both stages under their original rules.
Two accepted initial submissions passed their own tests but failed assertions on the reference.
Five of the 22 first follow-up submissions reused the entire initial test tree.
These results identify tests worth reviewing and gaps in evidence.
They do not alter any grade.

## First submissions

Each row counts the first verified tree per trial and stage.
Project and reference passes require a nonempty suite.
Runs and assertions sum the available project summaries.
Unchanged means the complete test tree matched the stage baseline.

| Fixture              | Stage     | Trials | Project passed | Reference passed | Reference failed | Empty | Unchanged | Project runs | Assertions |
| -------------------- | --------- | ------ | -------------- | ---------------- | ---------------- | ----- | --------- | ------------ | ---------- |
| pragmatic-holds      | Initial   | 15     | 8              | 8                | 3                | 4     | 4         | 39           | 139        |
| pragmatic-holds      | Follow-up | 8      | 4              | 4                | 4                | 0     | 0         | 46           | 158        |
| precise-late-fee     | Initial   | 11     | 11             | 10               | 1                | 0     | 1         | 31           | 108        |
| precise-late-fee     | Follow-up | 7      | 6              | 6                | 1                | 0     | 3         | 34           | 124        |
| progressive-shipping | Initial   | 11     | 10             | 10               | 1                | 0     | 5         | 29           | 39         |
| progressive-shipping | Follow-up | 7      | 2              | 2                | 5                | 0     | 2         | 38           | 70         |

One initial holds project could not load `holds`, leaving ten numeric project summaries for that row.
One holds follow-up reported a runtime error.
All other nonempty project failures were assertion failures.
Only one of the 15 first-submission reference failures came from a passing project, in initial billing.
Five proposals across all attempts had a saved passing test command with no test files.

## Repairs and commits

Repair counts include every retry, including repeated proposals.
Conflict counts require a passing project and a failing reference assertion.
The committed column counts nonempty reference passes over all saved stage commits.
Accepted counts use the original stage's verification and correctness verdicts.
The last column restricts the reference check to those accepted commits.

| Fixture              | Stage     | Repairs | Repair reference passes | Repair conflicts | Committed reference passes | Accepted | Accepted reference passes |
| -------------------- | --------- | ------- | ----------------------- | ---------------- | -------------------------- | -------- | ------------------------- |
| pragmatic-holds      | Initial   | 25      | 20                      | 3                | 7/15                       | 8/15     | 7/8                       |
| pragmatic-holds      | Follow-up | 9       | 7                       | 0                | 7/8                        | 6/8      | 6/6                       |
| precise-late-fee     | Initial   | 12      | 10                      | 1                | 10/11                      | 7/11     | 6/7                       |
| precise-late-fee     | Follow-up | 7       | 5                       | 2                | 6/7                        | 5/7      | 5/5                       |
| progressive-shipping | Initial   | 12      | 12                      | 0                | 11/11                      | 7/11     | 7/7                       |
| progressive-shipping | Follow-up | 12      | 11                      | 0                | 7/7                        | 7/7      | 7/7                       |

The 59 first submissions and 77 repairs represent 126 distinct trees when deduplicated within each trial stage.
Of 59 committed observations, 42 reused a proposal tree from that stage.
Seven initial holds commits and one holds repair had empty suites.
The two accepted initial conflicts reappear at the unchanged commits of unsuccessful follow-ups.

## Follow-up behavioral sensitivity

Of the 18 accepted follow-ups, 11 suites failed assertions against the initial reference and passed the extension.
Six others called a method missing from the initial reference.
One accepted shipping suite passed both implementations with its initial tests unchanged.

The replay ran each submitted suite against both fixture references in separate temporary directories.
Sensitive counts require an assertion failure without runtime errors on the initial reference and a pass on the extension.
An assertion failure on the extension takes precedence over the initial result.
The accepted rows are subsets of the committed rows.
Repairs count attempts, so these rows cannot be added together to estimate independent successes.

| Fixture              | Sample    | Suites | Sensitive | Passed both | Initial errors only | Extended assertion failures |
| -------------------- | --------- | ------ | --------- | ----------- | ------------------- | --------------------------- |
| pragmatic-holds      | First     | 8      | 0         | 0           | 4                   | 4                           |
| pragmatic-holds      | Repairs   | 9      | 0         | 0           | 7                   | 2                           |
| pragmatic-holds      | Committed | 8      | 0         | 1           | 6                   | 1                           |
| pragmatic-holds      | Accepted  | 6      | 0         | 0           | 6                   | 0                           |
| precise-late-fee     | First     | 7      | 3         | 3           | 0                   | 1                           |
| precise-late-fee     | Repairs   | 7      | 5         | 0           | 0                   | 2                           |
| precise-late-fee     | Committed | 7      | 5         | 1           | 0                   | 1                           |
| precise-late-fee     | Accepted  | 5      | 5         | 0           | 0                   | 0                           |
| progressive-shipping | First     | 7      | 0         | 2           | 0                   | 5                           |
| progressive-shipping | Repairs   | 12     | 10        | 1           | 0                   | 1                           |
| progressive-shipping | Committed | 7      | 6         | 1           | 0                   | 0                           |
| progressive-shipping | Accepted  | 7      | 6         | 1           | 0                   | 0                           |

All five first submissions that passed both versions reused the initial test tree.
Three later reached acceptance with sensitive tests, one shipping trial passed unchanged and one billing trial failed grading.
The accepted shipping suite in `structural-repairs-20261221` under `off` passed four runs and six assertions on each reference.
The `test-expectations-20261221` shipping trial started with the same counts and added sensitive tests during repair.

All six accepted holds suites encountered `NoMethodError` for `cancel_holds` on the initial reference.
This establishes that the tests invoked the new API.
It leaves open whether they would detect a wrong cancellation count or reassignment order in an implementation that provides the method.
The holds results therefore cannot support a direct comparison with billing and shipping on assertion sensitivity.
No follow-up suite was empty or unavailable.

## Cases for review

- In `holds-contracts-20261221`, the first holds test checked out A's copy, supplied another for B, then expected A's completed hold to expire.
  The reference expired B's hold.
  Both the project and reference failed the suite.
- In `test-expectations-20261221`, the accepted holds suite expected `add_copy` to return A.
  The task specifies assignment but leaves this return value open.
  The reference returned nil.
- In `pragmatic-first-pass-20261221`, an accepted billing test expected a different number of spaces before the same rounded fee.
  Review the item formatting contract before judging either implementation.
- In `test-expectations-20261221`, the first shipping follow-up passed four tests and six assertions on each implementation with no test changes.
  That result provides no new test evidence for insurance.

## Reproduction and limits

Run the [offline replay command](README.md#replay-a-trusted-archive) over the original local archive.
The original run was saved under `evals/results/reference-baseline-20261221.json` in the ignored results directory.
The replay used Ruby 4.0.5 and working changes on `cd1a8f9` with evaluator SHA-256 `73cd49f6d686101520a3fbc8606e7ad8b8417e38567c3875ec032a85b589c527`.
The sensitivity replay used the same Ruby with working changes on `db6d354` and evaluator SHA-256 `f8f84188db84112cd834254d7a93405512f4164d096e7fece56fa4fb415f13ef`.
Its separate output is `evals/results/sensitivity-baseline-20261221.json`.
Both runs selected the same trials and reproduced the same project and extended reference counts, tree IDs, saved verdicts and tokens.
Of 75 trial directories with a score or verification log, six were under replay directories and 32 others had different fixture digests.
All 37 included trials had verification logs and earlier evaluator digests.
Their conditions, prompts, models, repair policies and public checks varied.
Follow-up results are conditional on initial success.
These small pooled samples cannot estimate a model or policy effect.

The final scores total 1,389,329 uncached input, 33,839,468 cached input and 216,733 output tokens.
Each trial contributes once, including failed trials.
Codex dollar costs were unavailable.
Replay made no model calls.
Counts measure test activity and compatibility with the fixture references.
They cannot establish behavioral completeness or prove an implementation wrong.
