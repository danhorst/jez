# Changelog

## [Unreleased]

## [0.2.0]

### Added

- Run tests and Ruby diagnostics on the exact staged tree with `jez verify --staged` or on a committed revision with `jez verify --commit REV`.
- Install a pre-commit check with `jez install --git-hook` or use `--json` with `jez verify` for automated checks.
- Evaluate two-stage changes with Codex or Claude Code from the source checkout, with optional public verification and bounded repairs.
- Replay saved evaluations offline to compare submitted tests with reference implementations and measure which behavior changes and faults they detect.

### Changed

- The bundled skill now guides agents through independent state tracing, caller-level assertions and diagnostic repairs before committing.
- `jez decide` prompts users to identify the caller interface to preserve and where an independently changing rule belongs.
- The advisory edit hook groups changed Ruby files by repository, and Jez batches RuboCop checks across files.

## [0.1.0]

### Added

- Interactive `jez decide` for choosing a Precise, Progressive, or Pragmatic approach and drafting a plan.
- A bundled design skill with installation support for Claude Code, Codex, and Antigravity.
- `jez check` for detecting Ruby quality regressions or applying strict thresholds to an explicit scope.
- Optional advisory edit hooks for Claude Code and Codex.
