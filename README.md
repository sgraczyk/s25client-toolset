# s25client-toolset

Agent tooling, scenarios and workflow helpers for working on
[Return To The Roots / s25client](https://github.com/Return-To-The-Roots/s25client).

The game code lives in the s25client checkout. This repository holds everything that is *about* working on it: the
scenario harness, the verification recipes, the addon id tables and the scripts that keep a change shippable.
Nothing here is needed to build or run the game.

## Layout

| Path | What it is |
|---|---|
| `scenarios/` | Headless scenarios on top of `extras/ai-battle` + Lua, plus a map inspection tool |
| `presets/` | Addon preset INIs for `ai-battle --settings` |
| `scripts/new-change.sh` | Creates a topic branch from `origin/master` in the checkout |
| `scripts/preflight.sh` | Build, tests, formatting and branch hygiene before pushing |
| `scripts/configure.sh` | Configures a build tree once (warnings as errors, MacPorts Boost detection) |
| `scripts/red-check.sh` | Confirms a new test fails without the implementation |
| `scripts/replay-diff.sh` | Determinism: compares replays of the base and the current build |
| `scripts/check-presets.py` | Checks the preset INIs against the addon ids and options in the checkout |
| `scripts/lint.sh` | ShellCheck, ruff and luac for this repository (`make lint`, also in CI) |
| `docs/workflow.md` | Fork/branch/commit/PR flow for this project |
| `docs/verification.md` | What evidence a change needs, with the commands and the gotchas |
| `docs/addons.md` | Addon ids, option indices and the preset file format |
| `docs/scenarios.md` | How the scenario harness works and what it cannot check |
| `docs/audits/` | Technical audits of this toolset, with open findings |
| `.claude/` | Claude Code project settings: asks before any push, PR or issue action |

## Quickstart (new machine)

```bash
git clone --recurse-submodules https://github.com/Return-To-The-Roots/s25client ~/Projects/open-source/s25client
git -C ~/Projects/open-source/s25client remote add fork git@github.com:sgraczyk/s25client.git
git clone git@github.com:sgraczyk/s25client-toolset.git ~/Projects/sgraczyk/s25client-toolset
```

`origin` is upstream (read), `fork` is yours (push); the scripts rely on that, see `docs/workflow.md`. Then build and use
the toolset:

```bash
cd ~/Projects/sgraczyk/s25client-toolset
make test                    # configures and builds the Debug tree, runs the unit tests
make scenario-mines          # runs the mine-deposit scenario, see docs/scenarios.md
make preflight               # build + tests + clang-format for the current branch
```

Sessions start in this repository. For Claude Code, add the checkout as a working directory in
`.claude/settings.local.json` (`permissions.additionalDirectories`).

`S25CLIENT_DIR` overrides the checkout path (default `~/Projects/open-source/s25client`).

## Requirements

- macOS or Linux with the s25client build dependencies (see the s25client README),
- the original Settlers II Gold game data, used by the scenarios (graphics are not needed, map data is),
- `clang-format` 10 (the version used by CI), `python3`, and for the release-only replay test a
  `RelWithDebInfo` build tree.

## License

GPL-2.0-or-later, like the project these tools are used with.
