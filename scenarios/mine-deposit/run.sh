#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Runs the mine-deposit scenario for several presets of the mine resource behavior addons and prints the sampled coal
# stock of each run, so the points where the deposit runs dry can be compared.
#
# The scenario is a real game (ai-battle runs the normal game loop on a normal map), not the unit test fixture.

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
s25client_dir=${S25CLIENT_DIR:-"${HOME}/Projects/open-source/s25client"}

data_dir=${RTTR_DATA_DIR:-"${s25client_dir}/build/share/s25rttr/RTTR"}
ai_battle=${AI_BATTLE:-"${s25client_dir}/build/bin/ai-battle"}
map_path="MAPS/OTHER/Suempfe.swd"
gf=250000
seed=7
players=2
presets="default,2x,4x"
keep_logs=${KEEP_LOGS:-0}
expect_increasing=0
csv_file=

usage() {
    cat <<EOF
usage: $(basename "$0") [options]

  --map PATH        map inside the RTTR data dir (default: ${map_path})
  --gf N            game frames per run (default: ${gf})
  --seed N          random_init and random_ai_init (default: ${seed})
  --presets LIST    comma separated: default or a presets/mines-<name>.ini, e.g. 1.5x,2x,3x,4x,inexhaustible
                    (default: ${presets})
  --players N       number of AI players, the first one is observed (default: ${players})
  --keep-logs       keep the run directories with the full game logs
  --expect-increasing
                    exit 1 unless every preset produced coal and the amount grows along the
                    preset order (e.g. default,2x,4x), from the first to the last
  --csv FILE        also write the summary as CSV
  -h, --help        show this help

Environment: S25CLIENT_DIR (checkout, default ~/Projects/open-source/s25client), RTTR_DATA_DIR
            (RTTR data dir), AI_BATTLE (path to the binary).
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --map) map_path=$2; shift 2 ;;
        --gf) gf=$2; shift 2 ;;
        --seed) seed=$2; shift 2 ;;
        --presets) presets=$2; shift 2 ;;
        --players) players=$2; shift 2 ;;
        --keep-logs) keep_logs=1; shift ;;
        --expect-increasing) expect_increasing=1; shift ;;
        --csv) csv_file=$2; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

[[ -x "${ai_battle}" ]] || { echo "error: ai-battle not found at ${ai_battle}" >&2; exit 1; }
[[ -d "${data_dir}" ]] || { echo "error: RTTR data dir not found at ${data_dir}" >&2; exit 1; }
map_file="${data_dir}/${map_path}"
[[ -f "${map_file}" ]] || { echo "error: map not found at ${map_file}" >&2; exit 1; }

preset_dir="${script_dir}/../../presets"
IFS=',' read -r -a preset_list <<< "${presets}"
for preset in "${preset_list[@]}"; do
    [[ ${preset} == default || -f "${preset_dir}/mines-${preset}.ini" ]] \
        || { echo "error: unknown preset '${preset}' (no ${preset_dir}/mines-${preset}.ini)" >&2; exit 1; }
done

work_dir=$(mktemp -d "${TMPDIR:-/tmp}/s25client-scenario-XXXXXX")
trap 'if [[ ${keep_logs} == 1 ]]; then echo "kept run directory: ${work_dir}"; else rm -rf "${work_dir}"; fi' EXIT

# The Lua script cannot read map files, so the deposit list is generated and prepended.
{
    python3 "${script_dir}/../tools/swd_info.py" "${map_file}" --resource coal --near 8 --lua-table COAL_DEPOSITS
    cat "${script_dir}/scenario.lua"
} > "${work_dir}/scenario.lua"

# The observed player has to be a real AI, the others only keep the game running.
ai_args=(--ai aijh)
for ((i = 1; i < players; ++i)); do ai_args+=(--ai dummy); done

for preset in "${preset_list[@]}"; do
    settings_args=()
    [[ ${preset} == default ]] || settings_args=(--settings "${preset_dir}/mines-${preset}.ini")

    userdata="${work_dir}/userdata-${preset}"
    mkdir -p "${userdata}"
    echo "=== preset ${preset}, ${gf} GF"
    RTTR_USERDATA_DIR="${userdata}" "${ai_battle}" \
        --map "<RTTR_RTTR>/${map_path}" \
        "${ai_args[@]}" \
        --wares alot \
        --maxGF "${gf}" \
        --random_init "${seed}" --random_ai_init "${seed}" \
        --lua "${work_dir}/scenario.lua" \
        ${settings_args[@]+"${settings_args[@]}"} > "${work_dir}/battle-${preset}.log" 2>&1 || {
            echo "error: ai-battle failed for preset ${preset}" >&2
            tail -20 "${work_dir}/battle-${preset}.log" >&2
            exit 1
        }

    scenario_log=$(find "${userdata}" -name "*.log" -type f -print -quit)
    [[ -n "${scenario_log}" ]] || { echo "error: no game log for preset ${preset} (was anything logged?)" >&2; exit 1; }
    grep -a "SCENARIO " "${scenario_log}" | sed 's/.*SCENARIO //' | tee "${work_dir}/scenario-${preset}.txt"
done

echo
echo "=== summary (coal stock of the observed player; production stops when the deposit is dry)"
python3 - "${work_dir}" "${presets}" "${expect_increasing}" "${csv_file}" <<'PY'
import csv
import re
import sys

work_dir, presets = sys.argv[1], sys.argv[2].split(",")
expect_increasing, csv_file = sys.argv[3] == "1", sys.argv[4]
# (CSV column, table header, table width)
COLUMNS = [("preset", "preset", 14), ("coal_start", "coal start", 11), ("coal_end", "coal end", 10),
           ("produced", "produced", 10), ("coal_mines_max", "max mines", 11), ("produced_per_mine", "per mine", 10),
           ("last_growth_gf", "last growth GF", 16)]


def last_growth(samples):
    growth = [gf for (_, prev, _), (gf, coal, _) in zip(samples, samples[1:]) if coal != prev]
    if not growth:
        return "none"
    return "still growing" if growth[-1] == samples[-1][0] else str(growth[-1])


rows = []
for preset in presets:
    samples = []
    with open(f"{work_dir}/scenario-{preset}.txt", errors="replace") as file:
        for line in file:
            values = dict(re.findall(r"(gf|coal|coalMines)=(\d+)\b", line))
            if len(values) == 3:
                samples.append((int(values["gf"]), int(values["coal"]), int(values["coalMines"])))
    if not samples:
        rows.append({"preset": preset, "coal_start": "no samples"})
        continue
    start, end, mines = samples[0][1], samples[-1][1], max(sample[2] for sample in samples)
    rows.append({"preset": preset, "coal_start": start, "coal_end": end, "produced": end - start,
                 "coal_mines_max": mines, "produced_per_mine": f"{(end - start) / mines:.1f}" if mines else "-",
                 "last_growth_gf": last_growth(samples)})


def line(cells):
    return "".join(f"{cell:<{w}}" if i == 0 else f"{cell:>{w}}"
                   for i, (cell, (_, _, w)) in enumerate(zip(cells, COLUMNS)))


print(line([header for _, header, _ in COLUMNS]))
for row in rows:
    print(line([str(row.get(key, "")) for key, _, _ in COLUMNS]))
if csv_file:
    with open(csv_file, "w", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=[key for key, _, _ in COLUMNS])
        writer.writeheader()
        writer.writerows(rows)

if expect_increasing:
    produced = [row.get("produced") for row in rows]
    if (None in produced or min(produced) <= 0 or produced[-1] <= produced[0]
            or any(a > b for a, b in zip(produced, produced[1:]))):
        print(f"FAIL: coal produced does not grow along {','.join(presets)}: {produced}")
        sys.exit(1)
    print(f"ok: coal produced grows along {','.join(presets)}: {produced}")
PY
