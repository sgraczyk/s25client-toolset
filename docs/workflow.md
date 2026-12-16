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
make autoplay      # only for simulation changes, needs build-rel/, see docs/verification.md
```

`make preflight` fails on: uncommitted changes in unrelated files, a branch that is behind `origin/master`, a build
error or compiler warning (the build tree must have `-DRTTR_ENABLE_WERROR=ON`), a failing test, a file that `clang-format` would change.

## Pull requests

- Fill the project template (`.github/pull_request_template.md`) completely, including the section about AI-assisted
  work: what was generated, what was reviewed by hand, what could not be tested.
- Describe what the change does, why, how it was tested, and what was **not** tested.
- Attach evidence for gameplay changes: `ai-battle` output, screenshots, a replay.
- Do not leave template comments (`<!--- ... -->`) or empty sections in the description.
- Watch CI with `gh pr checks <number> --watch`; do not push just to see what CI says.
- Answer every review comment: apply the suggestion or explain why not.

## Reporting results

A status report is only useful if it distinguishes facts from guesses:

- commands that were run, with their real output (test counts, scenario numbers, GF counts),
- what was *not* run (e.g. "no in-game GUI check", "no clang-tidy"),
- flaky or environment-specific failures, naming the branch/commit where the same failure reproduces.
