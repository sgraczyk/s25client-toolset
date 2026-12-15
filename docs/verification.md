# Verification

What a change needs before it can be pushed, per kind of change. Everything here was run on macOS; the Linux CI uses
the same tools.

## Build (Debug, warnings are errors)

```bash
cd "$S25CLIENT_DIR"
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug -DRTTR_ENABLE_WERROR=ON -DRTTR_BUNDLE=OFF
cmake --build build -j8
```

macOS with MacPorts needs the prefixes, otherwise CMake does not find Boost:

```bash
-DCMAKE_PREFIX_PATH="/opt/local;/opt/local/libexec/boost/1.88" -DBOOST_ROOT=/opt/local/libexec/boost/1.88
```

The linker warnings about `liblua52.a ... no platform load command` come from the prebuilt Lua library and are not
from the change.

## Tests

```bash
ctest --test-dir build --output-on-failure -j8     # 20 tests, ~10 s
ctest --test-dir build -R Test_integration -V      # details for one suite
./build/bin/Test_integration --run_test="Production*" --report_level=short
```

- `Test_UI` builds the GUI of every addon; `Test_integration` contains the serialization tests.
- `Test_network` is timing sensitive and has been seen failing with `TestServer_Works: 2 != 1` on an otherwise
  unchanged tree. Re-run it; if it reproduces on the untouched branch, it is the environment, say so.

## Red before green

For a bugfix or a new option, break the implementation on purpose (or stash it) and confirm the new test fails,
then restore:

```bash
git stash push -- libs/s25main/figures/nofMiner.cpp   # or edit the check away
cmake --build build -j8 --target Test_integration
./build/bin/Test_integration --run_test="Production/<case>" --report_level=short   # must fail
git stash pop && cmake --build build -j8
```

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
the same seeds and compare them. The replay header stores a save timestamp, so mask the first 25 bytes:

```bash
./bin/ai-battle -m "<RTTR_RTTR>/MAPS/OTHER/Eis.swd" --ai aijh --ai aijh --maxGF 20000 \
    --random_init 42 --random_ai_init 42 --replay /tmp/new.rpl
python3 -c "a=open('/tmp/old.rpl','rb').read(); b=open('/tmp/new.rpl','rb').read(); \
print('identical apart from timestamp:', a[:17]+a[25:]==b[:17]+b[25:])"
```

## Observing something the game does not expose

When a scenario or a log line needs an internal value (e.g. how much of a deposit a mine consumed), add a temporary
`LOG.write(...)` in the game code, run `ai-battle`, read `~/Library/Application Support/Return To The Roots/LOGS/`
(macOS) or `~/.s25rttr/LOGS/` (Linux), then **revert the patch and rebuild** before committing. Grep the log for a
unique marker so the lines are easy to extract. Keep the patch out of the branch; the observation belongs in the PR
description, not in the diff.

## Replay test (simulation changes only)

Requires an optimized build; the test is registered for `Release`/`RelWithDebInfo` only:

```bash
cmake -S . -B build-rel -DCMAKE_BUILD_TYPE=RelWithDebInfo -DRTTR_ENABLE_WERROR=ON -DRTTR_BUNDLE=OFF \
      -DCMAKE_PREFIX_PATH="/opt/local;/opt/local/libexec/boost/1.88" -DBOOST_ROOT=/opt/local/libexec/boost/1.88
cmake --build build-rel -j8
ctest --test-dir build-rel -C RelWithDebInfo -R autoplay --output-on-failure
```

`-C RelWithDebInfo` is required: without a configuration `ctest` filters the test out and reports "No tests were
found". The test replays `tests/testData/200kGFs.rpl` and `SeaMap300kGfs.rpl` (~30 s) and fails on a desync.

## Static analysis (not part of every change)

```bash
tools/runClangTidy.sh            # with a configured build tree
reuse lint                       # SPDX headers for new files
```
