# Analyzer performance

Run `bundle exec ruby scripts/benchmark_analyzers.rb` from the checkout.
The script prints JSON with per-run wall times in seconds, subprocess counts, time spent in each tool, the baseline Git tree, selected files, and evaluator metadata.
Use `bundle exec ruby scripts/benchmark_analyzers.rb --per-file` to repeat the workload through the single-source RuboCop path for each file.
Run each command separately from the test suite to limit contention.
A failed check stops the benchmark.

## Workload

The script creates a temporary Git repository from the shipping fixture and commits its initial reference implementation.
It adds a comment to each of five tracked files, then checks the calculator alone and all five files under each gate.
The fixture has no Gemfile, so the tools use Jez's pinned bundle.
After a single unreported strict check on the calculator, each case runs three times with a new CLI instance.

Wall time starts at `RubyQuality::Cli#run` and includes Git, reading both revisions, analyzer processes, suppression checks, and report generation.
The script uses a monotonic clock.
The subprocess timings include Bundler and Ruby startup as well as analysis.
The outer `jez` launcher, mise startup for that launcher, repository setup, and agent work are excluded.

## Batching comparison

The [per-file rerun](per-file-2026-12-16.json) and [batched run](batched-2026-12-16.json) used the same source tree, evaluator fingerprint and locked analyzer versions.
The [original baseline](analyzers-2026-12-16.json) is retained below.
Times are medians in seconds over three samples.
The reduction compares the two consecutive runs.

| Files | Gate    | Original | Per-file rerun | Batched | Reduction | RuboCop processes | All analyzer processes |
| ----- | ------- | -------- | -------------- | ------- | --------- | ----------------- | ---------------------- |
| 1     | Ratchet | 1.946    | 2.613          | 2.556   | 2%        | 2 → 2             | 6 → 6                  |
| 1     | Strict  | 1.133    | 1.394          | 1.378   | 1%        | 1 → 1             | 4 → 4                  |
| 5     | Ratchet | 10.017   | 10.197         | 6.995   | 31%       | 10 → 2            | 30 → 22                |
| 5     | Strict  | 5.230    | 5.884          | 3.575   | 39%       | 5 → 1             | 16 → 12                |

One-file checks take the same code path in both runs.
Their variation illustrates why timing alone makes a poor regression assertion.
For five files, RuboCop time fell from 5.458 to 1.433 seconds in ratchet and from 2.967 to 0.733 seconds in strict.
Reek and Flog still run per file.
The tests check process counts, diagnostic equality, path and configuration handling, and tool errors.
The benchmark measures local compute only.
The edit hook can also save context by reporting one header for a multi-file patch, with the same per-file advice.
Actual model token savings depend on the session.

## Original baseline

[Raw samples from December 16, 2026](analyzers-2026-12-16.json) were collected on arm64 macOS with Ruby 4.0.5, RuboCop 1.92.2, Reek 6.5.0, Flog 4.9.4, and Flay 2.14.5.
Times are medians in seconds over three samples.
Each column is summarized independently, so the tool medians need not sum to the wall-time median.
Analyzer counts exclude Git.

| Files | Gate    | Analyzer processes | Wall time | RuboCop | Reek  | Flog  | Flay  | Git   |
| ----- | ------- | ------------------ | --------- | ------- | ----- | ----- | ----- | ----- |
| 1     | Ratchet | 6                  | 1.946     | 1.007   | 0.553 | 0.361 | —     | 0.023 |
| 1     | Strict  | 4                  | 1.133     | 0.502   | 0.280 | 0.180 | 0.139 | 0.024 |
| 5     | Ratchet | 30                 | 10.017    | 5.074   | 2.963 | 1.783 | —     | 0.046 |
| 5     | Strict  | 16                 | 5.230     | 2.732   | 1.399 | 0.894 | 0.143 | 0.048 |

Ratchet ran RuboCop, Reek, and Flog once per file on each revision.
Strict ran each once per current file and Flay once for the whole scope.
Both gates compared suppression coverage in process.
RuboCop accounted for about half of the elapsed time in each five-file case.
These measurements combine process startup and useful work and cannot isolate the savings from batching.
Other hardware, larger files, new files without baselines, and project-specific bundles can change the results.
