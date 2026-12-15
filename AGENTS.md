# Agent instructions

This repository is the personal toolset for working on s25client. The game code itself lives in the s25client
checkout (`S25CLIENT_DIR`, default `~/Projects/open-source/s25client`); changes for upstream are made there, never
here.

## What belongs where

- **s25client checkout**: game code, tests, docs that belong to the project, feature branches and PRs.
- **this repository**: scenarios, presets, verification recipes, scripts, notes about the process.
- Never duplicate game code here. If a scenario needs a new game-side capability, that is a change in the checkout
  (and a separate PR), see `docs/scenarios.md`.

## Rules that matter for this project

- One change = one PR. Do not mix formatting, renames or unrelated fixes into a feature branch.
- Branch from a freshly fetched `origin/master`; rebase, do not merge master into the branch.
- Commits in English, imperative mood (`Add ...`, `Fix ...`, `Adapt ...`).
- Every bugfix and feature gets a test. For bugfixes the test must fail without the fix.
- Build without warnings (`-DRTTR_ENABLE_WERROR=ON`), format C++ with `clang-format` 10 only.
- A change to the simulation needs in-game evidence and the replay test, see `docs/verification.md`.
- Do not push to the fork, open a PR or comment in an issue without the maintainer of this repository (the human
  owner) asking for it.

## Working style

- Read the code before proposing a change; prefer the existing idioms (`helpers::OptionalEnum`, `maxEnumValue`,
  `EnumArray`, `RTTR_Assert`, `std::optional`) over new patterns.
- No magic numbers, no dead code, no "just in case" validation, no comments that restate the code.
- If a scenario has to instrument the game to observe something, the instrumentation stays local and is reverted
  before the change is pushed.
- Report what was actually run. Things not run are listed as not run.
