# Jez

Jez is a skill that helps coding agents produce adequate Ruby code.
It helps guide design decisions based on the kind of change you need to make.
There is an accompanying CLI.

## Try it

```
gem install jez
jez decide
```

> [!NOTE]
> From a Git checkout, you can also run `ruby exe/jez decide` with Ruby 3.2 or later (3.x or 4.x).

Jez frames work in three ways:

- **Precise** — Preserve the caller’s interface and isolate a new rule when it can change independently.
- **Progressive** — Realign or refactor a small area of the codebase by bringing it up to standards while keeping the changes within that boundary.
- **Pragmatic** — Apply appropriate design principles to greenfield work.

The guide uses the example of a waiting list for a book at a library to illustrate these three kinds of work.

- **Precise** — Correct the position returned by the existing reservation method and cover the second reader's case with a test.
- **Progressive** — Move the sorting rule shared by two operations (adding a reservation and expiring one) into one place and check that readers keep their order.
- **Pragmatic** — Design the waiting list itself, starting with two readers reserving the same book and getting positions 1 and 2.

## Install

Build and install the gem from the checkout to use `jez` in other projects.

```sh
bundle install
bundle exec rake build
gem install --local pkg/jez-0.2.0.gem
```

Run `jez --help` for the command list.

### Use with a coding agent

Run `jez install` to install the bundled skill for any supported agents Jez finds on your machine.
To choose agents yourself, pass one or more of `--claude`, `--codex`, and `--antigravity`.
For example, preview a Codex install with `jez install --codex --dry-run`.
The same options work with `ruby exe/jez install` from a checkout.

You can read the instructions with `jez skill` and find the installed gem's skill files with `jez path`.

## Check a change

To require tests and diagnostics before committing, see [Staged verification](references/verification.md).
Use `jez verify --staged` for a one-time check and `jez install --git-hook` to run it on commit.

Once you've [set up the optional analyzers](references/setup.md#enable-the-optional-diagnostics), run `jez check` in the project you're changing.
By default, it looks for regressions in Ruby files that have changed since `HEAD`.
If you've agreed to bring a whole directory up to the project's quality thresholds, give it that scope explicitly.

```sh
jez check --strict lib/shipping
```

I use a finding to decide what deserves a closer look.
Whether it's worth extracting a method depends on what the next person will have to understand to change it.
See [Ruby diagnostics](references/diagnostics.md) for baselines, path selection, and exit codes.

## Development

Run `bundle install` in the checkout, then `bundle exec rake test`.
The [evaluation harness](evals/README.md) uses the checkout's Git history and fixtures to evaluate agent changes.

Use `./exe/jez check` to check your diff for regressions.
Use `bundle exec rake check` to apply strict thresholds to Jez's own code and tests.
The latter skips the legacy code in the benchmark fixtures under `evals/fixtures`.

Run `bundle exec ruby scripts/benchmark_analyzers.rb` to compare both gates on one and five tracked files.
See [analyzer performance](evals/benchmarks/README.md) for the workload and measured results.

For Markdown, install `md-tools` 1.2.1 or later with `brew install danhorst/tap/md-tools`.
Run `bundle exec rake lint:markdown` to check for one sentence per source line and aligned tables.
To reformat specific files, run `./bin/md-lint --fix PATH...` and review the diff.

## Release

1. Set the version in `lib/jez/version.rb`, run `bundle lock`, and add a matching entry to the [changelog](CHANGELOG.md).
2. Run `bundle exec rake release:check` to validate the changelog, lint Markdown, check Ruby, run the tests, and build the gem.
3. Inspect the gem in `pkg/` and install it locally to try the executable.
4. From a clean, committed checkout, run `bundle exec rake release` to run the checks, tag the version, push the commit and tag, and publish to RubyGems.

## License

[MIT](LICENSE.txt)
