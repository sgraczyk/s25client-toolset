# Scenarios

Scripted headless games on top of `extras/ai-battle` and the Lua map API. They run the normal game loop (real map,
real AI, real economy) instead of the small unit test fixtures, so they show how a change behaves in an actual game
and allow comparing addon settings against each other.

```bash
make scenario-mines                                   # default, 2x, 4x; 250k GF each
./scenarios/mine-deposit/run.sh --presets default,1.5x,2x,3x,4x --gf 400000
./scenarios/mine-deposit/run.sh --map "MAPS/OTHER/Eis.swd" --gf 150000
./scenarios/mine-deposit/run.sh --expect-increasing --csv /tmp/mines.csv   # exit 1 if coal drops along the presets
```

Requirements: a built checkout with `bin/ai-battle` and the RTTR data dir (default
`$S25CLIENT_DIR/build/share/s25rttr/RTTR`), the original S2 game data, `python3`.

## `mine-deposit`

`run.sh` finds the coal deposit closest to the observed AI's headquarter (`tools/swd_info.py`, because Lua cannot read
the map), injects that list into the scenario, orders exactly one coal mine there and samples the player's coal stock
every 2000 game frames. Coal consumers (ironsmelter, mint, armory) and the second coal source (charburner) are
disabled, so the coal stock only grows and stops growing once the reachable deposits are exhausted.

Result on `MAPS/OTHER/Suempfe.swd` (the map with the least coal in the data set), seeds 7/7, 250k GF:

| preset | coal start | coal end | produced | production stops |
|---|---|---|---|---|
| default | 32 | 129 | 97 | GF 70,000 |
| 2x | 32 | 378 | 346 | GF 208,000 |
| 4x | 32 | 573 | 541 | not reached (still growing at 250k GF) |

The ordering is clear, the ratio is **not** the addon multiplier: the AI expands differently in each run and builds a
different number of mines. The summary therefore also shows the most coal mines the player had at once and the coal produced per mine;
"last growth GF" is `none` when nothing was produced and `still growing` when the stock grew in the last sample.
`--expect-increasing` turns the ordering into a pass/fail result (non-decreasing along the preset order). This is a
qualitative check; the quantitative check is `tests/s25Main/integration/testProduction.cpp`.

## `tools/swd_info.py`

```bash
python3 scenarios/tools/swd_info.py <map> --resource coal --near 8
python3 scenarios/tools/swd_info.py <map> --resource coal --near 8 --lua-table COAL_DEPOSITS
```

Prints size, start positions and the deposits of one resource; `--lua-table` emits a Lua table, which is how `run.sh`
passes the positions to the scenario. It decodes the S2 map layer encoding of `libs/s25main/world/MapLoader.cpp`
(`0x41..0x47` coal, `0x49..0x4F` iron, `0x51..0x57` gold, `0x59..0x5F` granite), not the runtime `Resource` packing.

## Limitations

The Lua API (`doc/lua/functions.md`) exposes player level information only:

- **no map resource access** — a script cannot read or set the amount in a node, so a deposit can only be found
  offline and observed indirectly through player wares;
- **no per-building state** — no position, productivity or worker of a single building, only counts per type;
- **commands only for AI players** — `AIConstructionOrder` is refused for human players, so the observed player is an
  AI that makes its own decisions in between;
- **no machine readable output** — `rttr:Log` writes to the game log, which has to be parsed.

Adding `GetResource`/`SetResource` to `LuaWorld` (a small change in the checkout, its own PR) would allow strict
assertions. A generic runner with checkpoints would be a new tool next to `extras/ai-battle`.

## Gotchas found while writing these

- A game with a single player is finished at GF 0; a scenario needs at least two players, `--ai dummy` keeps the game
  running without a second economy.
- `getRequiredLuaVersion()` must return `1` (the script version), not the feature level (`rttr:GetFeatureLevel()`).
- Lua constants are upper case: `GD_COAL`, `BLD_COALMINE`, `JOB_HELPER`.
- `GetHQPos()` returns two values: `local x, y = player:GetHQPos()`.
- `DisableAllBuildings()` stops the AI from building anything at all; disable only the unwanted building types.
- `AI mode`: `--random_ai_init` has to be passed explicitly for reproducible AI decisions.

## Adding a scenario

1. Put `scenarios/<name>/scenario.lua` (the game logic) and `scenarios/<name>/run.sh` (runs the presets, collects the
   `SCENARIO` log lines, prints a table) together.
2. Use `S25CLIENT_DIR` for the checkout and pass preset files via `--settings`, see `docs/addons.md`.
3. Log one line per sample with a stable, greppable prefix and `key=value` pairs so the runner can parse it.
4. State in the scenario comment what the numbers mean and what they cannot show.
