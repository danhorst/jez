# Share and initialize Jez

## Install the skill

Run `jez install` after installing the gem, or `ruby exe/jez install` from a checkout.
Jez discovers Claude Code, Codex, and Antigravity from their executables and user configuration directories.
Pass one or more agent flags to select targets explicitly.
Add `--dry-run` to preview the install.

| Flag            | Default skill destination     |
| --------------- | ----------------------------- |
| `--claude`      | `~/.claude/skills/jez`        |
| `--codex`       | `~/.agents/skills/jez`        |
| `--antigravity` | `~/.gemini/config/skills/jez` |

When Vercel's `skills` executable is on `PATH`, Jez uses it to install the bundled skill for the selected agents and lets Vercel choose the installation layout.
Otherwise Jez links the directory printed by `jez path` directly into the destinations above.
Keep that directory available while using a linked install.

For shell output filtering during interactive work, use [RTK's integration](https://github.com/rtk-ai/rtk/blob/develop/docs/guide/getting-started/supported-agents.md) for Claude Code, Codex, or Antigravity alongside Jez.

## Enable the optional diagnostics

From the installed skill directory, run `./bin/install` to provision Ruby and the locked gems with mise and Bundler.
The shell entry points require a Unix-like environment with `realpath`.
The quality command runs inside a target Git repository with a base commit.

To also register an edit hook, run `./bin/install --claude` or `./bin/install --codex`.
Both flags take an optional settings file path.
Use an explicit path for a custom configuration location.
The hook requires `jq` on the agent's PATH.
For Codex, trust the hook with `/hooks`.
Repeat installation after moving a standalone checkout.

## Initialize a target project

When asked to initialize Jez, inspect the target's agent instructions, Ruby setup, test commands, and CI configuration.
Identify the commands a contributor should run and any existing mode defaults or directories where restructuring is authorized.

If the team needs durable guidance, add the missing decisions to its existing repository instructions.
If no instructions exist, use a short `AGENTS.md`.
Use repository-relative paths for scoped rules.
Preserve existing instructions and reuse an existing setup section on subsequent runs.
Leave mode selection to the skill when the team has no stated preference.

Verify documented commands from their intended directory and report unavailable checks.
If existing instructions already cover the project, summarize what Jez will use.
Ordinary Ruby changes require no initialization or generated configuration.
