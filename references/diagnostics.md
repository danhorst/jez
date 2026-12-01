# Ruby diagnostics

Run the commands from the target project.
Capture the base before editing and retain it across commits.

```sh
BASE_SHA=$(git rev-parse HEAD)
jez check --base "$BASE_SHA"
jez check --strict --base "$BASE_SHA" "$SCOPE_PATH"
```

Set `SCOPE_PATH` to the boundary under review.
The default check reports regressions relative to the base, which defaults to `HEAD`.
Use `--strict` to check findings across the selected scope against their thresholds, including duplication. Suppression counts still use the base.
With no paths, both modes select Ruby files changed since the base.
Explicit paths selecting no Ruby files are an error.

If you use the skill from a checkout or an agent skills directory, run `"$JEZ_DIR/exe/jez" check` with the same options, where `JEZ_DIR` is the skill directory. See [setup](setup.md#enable-the-optional-diagnostics) to provision the analyzers.

Exit codes are 0 for no findings, 1 for findings, and 2 for a usage or tool error.
Their findings are advisory design evidence unless the project explicitly makes that check mandatory.
A tool error means “not measured,” never “clean.” Tests are run separately.

For each material finding, fix it or record the finding, affected code, why keeping it is simpler or safer, and what future change would justify revisiting it.
Do not disable checks merely to get a green report.
A cohesive method can be preferable to several forwarding objects; justified duplication can be preferable to premature generalization.
Lower scores do not establish better design.

RuboCop uses the repository's bundle (`gems.rb` or `Gemfile`) and mise-selected Ruby, so the project must include RuboCop and its configured plugins in that bundle.
Projects without a bundle use jez's pinned RuboCop.
Other analyzers use jez's pinned bundle and honor the nearest Reek configuration.
Missing dependencies or plugins are tool errors; there is no fallback after a project bundle fails.
RuboCop uses defaults without project configuration.
Counts can miss replacement offenses or equal-sized suppression moves; inspect the diff.
The edit hook returns findings as advisory context and does not require restructuring after every edit.
