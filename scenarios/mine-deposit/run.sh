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

usage() {
    cat <<EOF
usage: $(basename "$0") [options]

  --map PATH        map inside the RTTR data dir (default: ${map_path})
  --gf N            game frames per run (default: ${gf})
  --seed N          random_init and random_ai_init (default: ${seed})
  --presets LIST    comma separated, from: default,1.5x,2x,3x,4x,inexhaustible (default: ${presets})
  --players N       number of AI players, the first one is observed (default: ${players})
  --keep-logs       keep the run directories with the full game logs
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
        -h|--help) usage; exit 0 ;;
        *) echo "unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

[[ -x "${ai_battle}" ]] || { echo "error: ai-battle not found at ${ai_battle}" >&2; exit 1; }
[[ -d "${data_dir}" ]] || { echo "error: RTTR data dir not found at ${data_dir}" >&2; exit 1; }
map_file="${data_dir}/${map_path}"
[[ -f "${map_file}" ]] || { echo "error: map not found at ${map_file}" >&2; exit 1; }

# Addon ids of the per-mine resource behavior list addons (see libs/s25main/addons/const_addons.h).
addon_ids=(8388608 8388609 8388610 8388611) # granite, coal, iron, gold
# Option index inside that list addon.
case_index() {
    case "$1" in
        default) echo "" ;;   # no settings file at all
        inexhaustible) echo 1 ;;
        s4like) echo 2 ;;
        workeverywhere) echo 3 ;;
        1.5x) echo 4 ;;
        2x) echo 5 ;;
        3x) echo 6 ;;
        4x) echo 7 ;;
        *) echo "error: unknown preset '$1'" >&2; exit 1 ;;
    esac
}

work_dir=$(mktemp -d)
trap '[[ ${keep_logs} == 1 ]] || rm -rf "${work_dir}"' EXIT

# The Lua script cannot read map files, so the deposit list is generated and prepended.
python3 "${script_dir}/../tools/swd_info.py" "${map_file}" --resource coal --near 8 --lua-table COAL_DEPOSITS \
    > "${work_dir}/deposits.lua"
cat "${work_dir}/deposits.lua" "${script_dir}/scenario.lua" > "${work_dir}/scenario.lua"

ai_args=()
for ((i = 0; i < players; ++i)); do
    # The observed player has to be a real AI, the others only keep the game running.
    if [[ ${i} == 0 ]]; then ai_args+=(--ai aijh); else ai_args+=(--ai dummy); fi
done

summary=""
IFS=',' read -r -a preset_list <<< "${presets}"
for preset in "${preset_list[@]}"; do
    index=$(case_index "${preset}")
    settings_args=()
    if [[ -n "${index}" ]]; then
        settings="${work_dir}/addons-${preset}.ini"
        {
            echo "[addons]"
            for id in "${addon_ids[@]}"; do echo "${id}=${index}"; done
        } > "${settings}"
        settings_args=(--settings "${settings}")
    fi

    userdata="${work_dir}/userdata-${preset}"
    mkdir -p "${userdata}"
    echo "=== preset ${preset} (option index ${index:-none}), ${gf} GF "
    RTTR_USERDATA_DIR="${userdata}" "${ai_battle}" \
        --map "<RTTR_RTTR>/${map_path}" \
        "${ai_args[@]}" \
        --wares alot \
        --maxGF "${gf}" \
        --random_init "${seed}" --random_ai_init "${seed}" \
        --lua "${work_dir}/scenario.lua" \
        "${settings_args[@]}" > "${work_dir}/battle-${preset}.log" 2>&1 || {
            echo "error: ai-battle failed for preset ${preset}" >&2
            tail -20 "${work_dir}/battle-${preset}.log" >&2
            exit 1
        }

    scenario_log=$(find "${userdata}" -name "*.log" -type f -print -quit)
    [[ -n "${scenario_log}" ]] || { echo "error: no game log for preset ${preset} (was anything logged?)" >&2; exit 1; }
    grep -a "SCENARIO " "${scenario_log}" | sed 's/.*SCENARIO //' | tee "${work_dir}/scenario-${preset}.txt"
    summary+="${preset} ${work_dir}/scenario-${preset}.txt"$'\n'
done

echo
echo "=== summary (coal stock of the observed player; production stops when the deposit is dry)"
python3 - "${work_dir}" "${presets}" <<'PY'
import re
import sys

work_dir, presets = sys.argv[1], sys.argv[2].split(",")
print(f"{'preset':<14}{'coal start':>11}{'coal end':>10}{'produced':>10}{'last growth GF':>16}")
for preset in presets:
    samples = []
    with open(f"{work_dir}/scenario-{preset}.txt", errors="replace") as file:
        for line in file:
            gf = re.search(r"gf=(\d+)", line)
            coal = re.search(r"coal=(\d+) ", line + " ")
            if gf and coal:
                samples.append((int(gf.group(1)), int(coal.group(1))))
    if not samples:
        print(f"{preset:<14}{'no samples':>11}")
        continue
    last_growth = samples[0][0]
    for (gf_prev, coal_prev), (gf, coal) in zip(samples, samples[1:]):
        if coal != coal_prev:
            last_growth = gf
    start, end = samples[0][1], samples[-1][1]
    print(f"{preset:<14}{start:>11}{end:>10}{end - start:>10}{last_growth:>16}")
PY

if [[ ${keep_logs} == 1 ]]; then
    echo "kept run directory: ${work_dir}"
fi
