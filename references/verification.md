# Staged verification

Set up the [optional analyzers](setup.md#enable-the-optional-diagnostics) and the project's test dependencies first.
Run verification only on trusted code.
Jez runs the project's mise configuration, tests and analyzer configuration with your permissions.
Temporary checkouts isolate files and Git state but provide no security sandbox.

## Check a proposed commit

Stage the files or hunks you intend to commit, then run `jez verify --staged`.
Jez checks the active index against HEAD.
It runs `mise exec -- rake test` on a disposable checkout and evaluates Ruby diagnostics on a fresh copy of the same tree.
Untracked files and unstaged edits stay out of both checks.
Recheck after any change to the index.
Use `--base START_SHA` to keep the comparison fixed across several commits.
Use `--strict` for strict checks on all changed Ruby files.

Exit 0 means required checks passed.
Exit 1 means tests failed or required findings remain.
Exit 2 indicates invalid input, a tool failure or an unmeasured required check.
Use `--json` to inspect the tree, base, tests, gate results and finding IDs.

## Enable the hook

Preview with `jez install --git-hook --dry-run` and install with `jez install --git-hook`.
The wrapper runs an existing executable pre-commit hook first and honors its exit status.
It preserves the original at `pre-commit.before-jez`.
To uninstall, remove the Jez wrapper and restore the backup to its original name if present.
For custom hook managers, add `jez verify --staged` after any steps that change the index.
The edit-time ratchet remains advisory.

## Verify in CI

Run a trusted installation of Jez in a disposable job without secrets.
Fetch the trusted base revision and run `jez verify --commit HEAD --base "$BASE_SHA" --json`.
Require that job to pass before merging.
This checks the submitted tree independently of local hooks and caches.
Without an explicit base, commit mode uses the first parent.
For a root commit Jez uses defaults and treats every Ruby file as new.

## Project policy

Jez reads `.jez.yml` from the base revision.
A proposed change to this file takes effect only once included in the selected base.
The defaults are shown below.

```yaml
tests: [rake, test]
added: strict
modified: ratchet
diagnostics: required
exceptions: []
cache: false
```

Use an argument list such as `[bundle, exec, rake, test]` for a different test command.
Choose `strict` or `ratchet` for each scope.
Setting `diagnostics: advisory` keeps findings visible while requiring only the tests to pass.

Only a project maintainer should authorize an exception.
Copy the exact finding ID from the JSON report and record the decision in a separately reviewed policy change.
The ID binds the gate, path, file contents and observation, so an edit invalidates it.

```yaml
exceptions:
  - id: "replace-with-finding-id"
    reason: "The exported method name is required by the client."
    revisit: "Remove after the v1 client retires."
```

For deterministic projects with pinned tools, `cache: true` enables reuse of one clean staged result under Git's metadata directory.
The key includes tree, base, policy, environment, verifier sources, tool paths and timestamps.
Use `--no-cache` or change `JEZ_CACHE_CONTEXT` when external inputs change.
Keep caching disabled when results depend on mutable services or other untracked state.
