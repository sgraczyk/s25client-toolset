# Verification

What a change needs before it can be pushed, per kind of change. Everything here was run on macOS; the Linux CI uses
the same tools.

## Build (Debug, warnings are errors)

```bash
make build      # configures $S25CLIENT_DIR/build once (scripts/configure.sh), then builds
```

`scripts/configure.sh` sets `-DRTTR_ENABLE_WERROR=ON -DRTTR_BUNDLE=OFF` and, on macOS with MacPorts, the newest Boost
under `/opt/local/libexec/boost`; without those prefixes CMake does not find Boost. Set `RTTR_GAMEDIR` to the original
game data before the first configure. In a linked git worktree the project's revision detection fails, so the script
passes `-DRTTR_REVISION` itself (the revision then stays at the configure-time commit).

The linker warnings about `liblua52.a ... no platform load command` come from the prebuilt Lua library and are not
from the change.

## Tests

```bash
ctest --test-dir build --output-on-failure -j8
ctest --test-dir build -R Test_integration -V      # details for one suite
./build/bin/Test_integration --run_test="Production*" --report_level=short
```

- `Test_UI` builds the GUI of every addon; `Test_integration` contains the serialization tests.
- `Test_network` is timing sensitive and has been seen failing with `TestServer_Works: 2 != 1` on an otherwise
  unchanged tree. Re-run it; if it reproduces on the untouched branch, it is the environment, say so.

## Red before green

For a bugfix or a new option, confirm the new test fails without the implementation. `scripts/red-check.sh` puts the
given implementation files back to their `origin/master` version (the tests stay as committed), builds the test
target, expects the test to fail, then restores the files and rebuilds. A build that fails without the implementation
is not counted as red, because the test never ran:

```bash
./scripts/red-check.sh --target Test_integration --test "Production/<case>" libs/s25main/figures/nofMiner.cpp
```

It needs a clean working tree and never uses `git stash`, which is shared by all worktrees.

## Formatting

`clang-format` 10 only (the CI version; newer versions reflow differently):

```bash
~/.local/bin/clang-format -i <changed files>
git diff --stat   # must not change after formatting
```

## In-game evidence (simulation changes)

`extras/ai-battle` runs the normal game loop headless on a real map. Fixed seeds make it reproducible:

```bash
cd "$S25CLIENT_DIR/build"
./bin/ai-battle -m "<RTTR_RTTR>/MAPS/OTHER/Eis.swd" --ai aijh --ai aijh \
    --wares alot --maxGF 200000 --random_init 42 --random_ai_init 42 \
    --settings <preset.ini> --lua <scenario.lua>
```

Both seeds must be set: `--random_ai_init` defaults to the wall clock even when `--random_init` is given, so without
it the AI plays differently on every run.

Determinism check for a change that touches the simulation: record a replay with the *old* and the *new* build using
the same seeds and compare them. `make replay-diff` does this. It builds the base ref (default `origin/master`) once in
a separate worktree next to the checkout, and reuses that build on later runs:

```bash
make replay-diff                                    # origin/master vs. the current build, Eis.swd, 20000 GF
./scripts/replay-diff.sh --old-ref <ref> --gf 50000 --map MAPS/OTHER/Suempfe.swd
```

The replay header holds the build's git revision (bytes 9–16) and the save time (bytes 17–24). Two different builds
always differ there, so the script compares the files without those 16 bytes. Both runs read the RTTR data of the
current build, so only the code differs. A difference anywhere else means the
change alters the simulation: either that is intended and the PR says so, or it is a bug.

## GUI screenshots

Start `"$S25CLIENT_DIR/build-rel/bin/s25client"` (built by `make autoplay`). The addon settings open
without a game from Options → Addons; capture the window with Cmd+Shift+4, then Space.

## Observing something the game does not expose

When a scenario or a log line needs an internal value (e.g. how much of a deposit a mine consumed), add a temporary
`LOG.write(...)` in the game code, run `ai-battle`, read `~/Library/Application Support/Return To The Roots/LOGS/`
(macOS) or `~/.s25rttr/LOGS/` (Linux), then **revert the patch and rebuild** before committing. Grep the log for a
unique marker so the lines are easy to extract. Keep the patch out of the branch; the observation belongs in the PR
description, not in the diff.

## Replay test (simulation changes only)

Requires an optimized build; the test is registered for `Release`/`RelWithDebInfo` only:

```bash
make autoplay      # configures $S25CLIENT_DIR/build-rel once, builds it, runs ctest -C RelWithDebInfo -R autoplay
```

`-C RelWithDebInfo` is required: without a configuration `ctest` filters the test out and reports "No tests were
found". The test replays `tests/testData/200kGFs.rpl` and `SeaMap300kGfs.rpl` and fails on a desync.

## Static analysis (not part of every change)

```bash
tools/runClangTidy.sh            # with a configured build tree
reuse lint                       # SPDX headers for new files
```
