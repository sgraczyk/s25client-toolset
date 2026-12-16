# Agent instructions

This repository is the personal toolset for working on s25client. The game code itself lives in the s25client
checkout (`S25CLIENT_DIR`, default `~/Projects/open-source/s25client`); changes for upstream are made there, never
here.

## What belongs where

- **s25client checkout**: game code, tests, docs that belong to the project, feature branches and PRs.
- **this repository**: scenarios, presets, verification recipes, scripts, notes about the process.
- Never duplicate game code here. If a scenario needs a new game-side capability, that is a change in the checkout
  (and a separate PR), see `docs/scenarios.md`.

Sessions start in this repository and edit the checkout as an outside directory. The upstream project accepts no
agent files: never add `AGENTS.md`, `CLAUDE.md` or similar files to the checkout or to a PR.

## Rules that matter for this project

- A large feature or a mechanics change starts as an issue, not a PR. A scope agreed in an issue is binding.
- One change = one PR. Do not mix formatting, renames or unrelated fixes into a feature branch.
- Branch from a freshly fetched `origin/master`; rebase, do not merge master into the branch.
- Commits in English, imperative mood (`Add ...`, `Fix ...`, `Adapt ...`).
- Every bugfix and feature gets a test. For bugfixes the test must fail without the fix.
- Build without warnings (`-DRTTR_ENABLE_WERROR=ON`), format C++ with `clang-format` 10 only.
- A change to the simulation needs in-game evidence and the replay test, see `docs/verification.md`.
- No new dependencies without agreement in an issue.
- Do not push to the fork, open a PR or comment in an issue without the maintainer of this repository (the human
  owner) asking for it.

## Where to look

- Starting a change: `make change NAME=<name>`, then `docs/workflow.md`.
- Testing a change, red before green, determinism: `docs/verification.md` (`scripts/red-check.sh`,
  `make replay-diff`, `make autoplay`).
- Touching an addon or a preset: `docs/addons.md`, then `make check-presets`.
- Observing a change in a real game: `docs/scenarios.md`.
- Before a PR: `make preflight` and the checklist in `docs/workflow.md`.
- Changing this repository: `make lint`.

## Working style

- Read the code before proposing a change; prefer the existing idioms (`helpers::OptionalEnum`, `maxEnumValue`,
  `EnumArray`, `RTTR_Assert`, `std::optional`) over new patterns.
- Names: classes `UpperCamelCase`, methods and variables `lowerCamelCase`, members with a trailing `_`. New code
  follows this even where the surrounding file does not.
- No magic numbers, no dead code, no "just in case" validation, no comments that restate the code.
- The maintainers review in their spare time and have warned that they may ban AI-assisted PRs
  ([Return-To-The-Roots/s25client#1931](https://github.com/Return-To-The-Roots/s25client/pull/1931)). Treat model
  output as a draft: every line must be one you can explain without the prompt. Never paste model output into a PR
  thread or an issue.
- If a scenario has to instrument the game to observe something, the instrumentation stays local and is reverted
  before the change is pushed.
- Report what was actually run. Things not run are listed as not run.
