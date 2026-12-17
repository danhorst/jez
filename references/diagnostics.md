# Ruby diagnostics

Run the commands from the target project.
Capture the base before editing and retain it across commits and follow-ups.
Use the executable in the directory containing the loaded SKILL.md.
A global installation can have different analyzers and dependencies.
For a project-local Codex install, set `JEZ_DIR=.agents/skills/jez`.
For Claude Code use `.claude/skills/jez`, or set `JEZ_DIR` to the actual skill directory.

```sh
git rev-parse HEAD
```

Save that value as `BASE_SHA` and restore it in each new shell.
Run each check separately after editing.

```sh
"$JEZ_DIR/exe/jez" check --base "$BASE_SHA"
```

For a new Ruby file or strict boundary, set `SCOPE_PATH` and run the strict check too.

```sh
"$JEZ_DIR/exe/jez" check --strict --base "$BASE_SHA" "$SCOPE_PATH"
```

The default check reports regressions relative to the base, which defaults to `HEAD`.
Use `--strict` to check findings across the selected scope against their thresholds, including duplication.
Suppression counts still use the base.
With no paths, both modes select Ruby files changed since the base.
Explicit paths selecting no Ruby files are an error.

See [setup](setup.md#enable-the-optional-diagnostics) to provision the analyzers.

Read each result before staging or committing.
A successful final command can mask an earlier failure in a shell list.
Run the project suite separately and check its exit status, including after changing a test.
On a mismatch, work out the expected value independently and compare it with the actual value.
Prefer an assertion that displays both values over a boolean assertion.
Never commit a failing suite unless an intentionally failing checkpoint was requested.

- Exit 0 means the selected scope passed.
- Exit 1 means findings need review.
  Fix regressions in the proposed change, including tests, and rerun.
  Follow mandatory project gates.
- Exit 2 means a usage or tool error.
  Check the path, base, dependencies and project configuration before retrying.
  Report any unresolved gap as unmeasured.

For each material finding, fix it or record the finding, affected code, why keeping it is simpler or safer, and what future change would justify revisiting it.
Do not disable checks merely to get a green report.
A cohesive method can be preferable to several forwarding objects; justified duplication can be preferable to premature generalization.
Lower scores do not establish better design.

RuboCop uses the repository's bundle (`gems.rb` or `Gemfile`) and mise-selected Ruby, so the project must include RuboCop and its configured plugins in that bundle.
Projects without a bundle use jez's pinned RuboCop.
Multi-file checks load RuboCop once per revision and send each snapshot through its own stdin check with its original path.
The edit hook groups consecutive files in the same repository, sharing a report header and retaining per-file findings.
On a group error it retries the files separately so a broken configuration cannot hide unrelated findings.
Other analyzers use jez's pinned bundle and honor the nearest Reek configuration.
Missing dependencies or plugins are tool errors; there is no fallback after a project bundle fails.
RuboCop uses defaults without project configuration.
Counts can miss replacement offenses or equal-sized suppression moves; inspect the diff.
The edit hook returns findings as advisory context and does not require restructuring after every edit.
