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
The machine-readable run was saved under `evals/results/reference-baseline-20261221.json` in the ignored results directory.
The replay used Ruby 4.0.5 and working changes on `cd1a8f9` with evaluator SHA-256 `73cd49f6d686101520a3fbc8606e7ad8b8417e38567c3875ec032a85b589c527`.
Of 75 trial directories with a score or verification log, six were under replay directories and 32 others had different fixture digests.
All 37 included trials had verification logs and earlier evaluator digests.
Their conditions, prompts, models, repair policies and public checks varied.
Follow-up results are conditional on initial success.
These small pooled samples cannot estimate a model or policy effect.

The final scores total 1,389,329 uncached input, 33,839,468 cached input and 216,733 output tokens.
Each trial contributes once, including failed trials.
Codex dollar costs were unavailable.
Replay made no model calls.
Counts measure test activity and compatibility with one reference implementation.
They cannot establish behavioral completeness or prove an implementation wrong.
