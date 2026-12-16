# Workflow

## Remotes

The checkout uses two remotes:

```bash
git remote -v
# origin  https://github.com/Return-To-The-Roots/s25client   (upstream, read)
# fork    git@github.com:sgraczyk/s25client.git              (personal, write)
```

Branch from upstream, push to the fork:

```bash
git fetch origin
git switch -c feature/<name> origin/master
# ... change, test, format ...
git push -u fork feature/<name>
gh pr create --repo Return-To-The-Roots/s25client --head sgraczyk:feature/<name> --draft
```

`scripts/new-change.sh <name>` does the first two steps.

## Commits

- English, imperative, one logical change per commit; a feature may be a single commit that includes its test.
- Explain *why* in the body when the code does not; keep the summary under ~72 characters.
- Rebase onto `origin/master` instead of merging master into the branch.

## Before pushing

```bash
make preflight     # build, ctest, clang-format on changed files, branch sanity checks
make autoplay      # only for simulation changes, configures build-rel/ once, see docs/verification.md
```

`make preflight` fails on: any uncommitted change in the checkout, a branch that is behind `origin/master`, a build
error or compiler warning (the build tree must have `-DRTTR_ENABLE_WERROR=ON`), a failing test, a file that
`clang-format` would change, or a missing `clang-format` (`ALLOW_NO_FORMAT=1` skips that check).

It writes what it ran to `$TMPDIR/s25client-preflight-<commit>.md`: branch, base, changed files, compiler and CMake
versions, the test summary, the clang-format result and what preflight does not cover. Use it for the "how it was
tested" part of the PR, and add what you ran on top (`make autoplay`, `make replay-diff`, scenarios, in-game checks).

CI does not run these, but the maintainers expect them to pass before a review request:

```bash
tools/runClangTidy.sh    # clang-tidy 18, with a configured build tree
reuse lint               # SPDX headers in new files
```

Changes to `doc/` also need to pass the project's markdown lint.

## Ready for a PR

- [ ] The diff solves one problem; nothing "while at it".
- [ ] Every new constant is named and justified; no dead code.
- [ ] A test exists and fails without the change; `ctest` is green.
- [ ] `make preflight` passes with clang-format 10 (it only warns on another version) and a `WERROR=ON` build.
- [ ] clang-tidy and `reuse lint` are clean.
- [ ] Behaviour or visuals changed: checked in the game (screenshot, replay or `ai-battle` output).
- [ ] Simulation changed: `make autoplay` passes.
- [ ] PR body: what, why, how tested, what was not tested, AI section filled in truthfully.
- [ ] Branch rebased on `origin/master`; commits in English and meaningful.
- [ ] The owner of this repository asked for the push and the PR.

## Pull requests

- Before writing the description, find the upstream issue (`gh issue list --repo Return-To-The-Roots/s25client
  --state all --search "<keywords>"`) and link it. Note whether maintainers agreed (label `Contributions welcome`, a
  comment); list any design point no maintainer settled as an open question.
- Fill the project template (`.github/pull_request_template.md`) completely, including the section about AI-assisted
  work: what was generated, what was reviewed by hand, what could not be tested.
- Describe what the change does, why, how it was tested, and what was **not** tested.
- Attach evidence for gameplay changes: `ai-battle` output, screenshots (see `docs/verification.md`, GUI
  screenshots), a replay. Uploading images from `gh` needs write access upstream, so drag them into the description in
  the GitHub web editor.
- Do not leave template comments (`<!--- ... -->`) or empty sections in the description.
- Watch CI with `gh pr checks <number> --watch`; do not push just to see what CI says.
- Answer every review comment: apply the suggestion or explain why not. When a reviewer proposes a simplification,
  take it unless there is a technical argument against it.
- Review takes weeks. Ping a stalled PR at most once every 7 days, and ask about blockers rather than for a merge.

## Reporting results

A status report is only useful if it distinguishes facts from guesses:

- commands that were run, with their real output (test counts, scenario numbers, GF counts),
- what was *not* run (e.g. "no in-game GUI check", "no clang-tidy"),
- flaky or environment-specific failures, naming the branch/commit where the same failure reproduces.
