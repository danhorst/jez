# Jez

Jez helps you choose the scope of a Ruby change and decide how to verify it.
Use the interactive decision aid when planning a change, or load the design workflow as an agent skill.
Run `jez` or `jez --help` to see the available commands.

## Choose a design mode

From a checkout, run `ruby exe/jez decide`. To install the gem from a checkout:

```sh
bundle install
bundle exec rake build
gem install --local pkg/jez-0.1.0.gem
jez decide
```

The guide opens with “What kind of change do you need?” Choose **Precise** to fix behavior within an existing interface, **Progressive** to refactor existing code, or **Pragmatic** to build a new feature.

Enter `?` to see how each choice would apply to a library waiting list. After choosing a mode, press Enter to finish, `c` to compare the examples, or `p` to sketch a plan you can paste into an issue or prompt.

Run `jez skill` to read the full skill or `jez path` to locate its files. Jez requires Ruby 3.2 or newer in the 3.x or 4.x series.

## Agent setup and diagnostics

Install the bundled skill for the agents Jez detects on this machine:

```sh
jez install
```

Jez supports Claude Code, Codex, and Antigravity. Combine `--claude`, `--codex`, and `--antigravity` to select agents explicitly, or add `--dry-run` to preview the install. From a checkout, use `ruby exe/jez install` with the same options.

## Check a Ruby change

After [setting up the optional analyzer toolchain](references/setup.md#enable-the-optional-diagnostics), run `jez check` from your project to see quality regressions in changed Ruby files. Use `jez check --strict lib/shipping` to check a specific boundary against the quality thresholds. See [diagnostics](references/diagnostics.md) for baselines, explicit paths, and exit codes.

## Development and release

Run `bundle install` and `bundle exec rake test` in the checkout. The [evaluation harness](evals/README.md) uses the checkout's Git history and fixtures.

Set the version in `lib/jez/version.rb`, refresh the lockfile with `bundle lock`, and run `bundle exec rake build`. Inspect the package in `pkg/` and install it locally to try the executable. From a clean, committed release checkout, `bundle exec rake release` tags the version, pushes Git changes, and publishes to RubyGems using the maintainer's credentials.

Distributed under the [MIT License](LICENSE.txt).
