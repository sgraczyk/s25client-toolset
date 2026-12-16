#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Determinism check: records a replay with the base build and with the current build (same map, seeds and length) and
# compares them. The base ref is built once in a separate worktree next to the checkout and reused on later runs.
# Both runs read the RTTR data (maps, game data tables) of the current build, so only the code differs.
# Exit 0: identical apart from the build revision and save time in the header. Exit 1: the simulation differs.

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
s25client_dir=${S25CLIENT_DIR:-"${HOME}/Projects/open-source/s25client"}
new_build=${BUILD:-"${s25client_dir}/build"}
base_dir=${BASE_DIR:-"${s25client_dir}-base"}
old_ref=origin/master
old_build=
map_path="MAPS/OTHER/Eis.swd"
gf=20000
seed=42
settings=

usage() {
    cat <<EOF
usage: $(basename "$0") [options]

  --old-ref REF     base to compare against (default: ${old_ref}), built in ${base_dir}
  --old-build DIR   use an existing build tree as the base instead of building --old-ref
  --map PATH        map inside the RTTR data dir (default: ${map_path})
  --gf N            game frames (default: ${gf})
  --seed N          random_init and random_ai_init (default: ${seed})
  --settings INI    addon preset for both runs (both builds must know its addons)
  -h, --help        show this help

Environment: S25CLIENT_DIR, BUILD (current build tree), BASE_DIR (worktree for the base ref), JOBS.
EOF
}

fail() { echo "replay-diff: $*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --old-ref) old_ref=$2; shift 2 ;;
        --old-build) old_build=$2; shift 2 ;;
        --map) map_path=$2; shift 2 ;;
        --gf) gf=$2; shift 2 ;;
        --seed) seed=$2; shift 2 ;;
        --settings)
            [[ -f "$2" ]] || fail "no settings file at $2"
            settings=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

[[ -f "${new_build}/CMakeCache.txt" ]] || fail "no configured build tree at ${new_build}; run make build first"
game_dir=$(sed -n 's/^RTTR_GAMEDIR:[A-Z]*=//p' "${new_build}/CMakeCache.txt")
build_type=$(sed -n 's/^CMAKE_BUILD_TYPE:[A-Z]*=//p' "${new_build}/CMakeCache.txt")

build_ai_battle() {
    cmake --build "$1" -j"${JOBS:-8}" --target ai-battle > "$1/replay-diff-build.log" 2>&1 \
        || { tail -30 "$1/replay-diff-build.log" >&2; fail "building ai-battle in $1 failed"; }
}

echo "== current build ${new_build}"
build_ai_battle "${new_build}"

if [[ -z "${old_build}" ]]; then
    git -C "${s25client_dir}" fetch origin --quiet
    old_commit=$(git -C "${s25client_dir}" rev-parse --verify "${old_ref}^{commit}")
    if [[ ! -d "${base_dir}" ]]; then
        echo "== creating worktree ${base_dir}"
        git -C "${s25client_dir}" worktree add --detach "${base_dir}" "${old_commit}"
    fi
    git -C "${base_dir}" checkout --quiet --detach "${old_commit}"
    git -C "${base_dir}" submodule update --init --recursive --quiet
    old_build="${base_dir}/build-${build_type:-Debug}"
    echo "== base ${old_ref} ($(git -C "${base_dir}" log -1 --format='%h %s')), building ${old_build}"
    S25CLIENT_DIR="${base_dir}" RTTR_GAMEDIR="${game_dir}" \
        "${script_dir}/configure.sh" "${old_build}" "${build_type:-Debug}"
    build_ai_battle "${old_build}"
fi
[[ -x "${old_build}/bin/ai-battle" ]] || fail "no ai-battle in ${old_build}/bin"
rttr_data="${new_build}/share/s25rttr/RTTR"
[[ -d "${rttr_data}" ]] || fail "no RTTR data dir at ${rttr_data}"

work_dir=$(mktemp -d "${TMPDIR:-/tmp}/s25client-replay-diff-XXXXXX")
# A recording job is a subshell running ai-battle; stop both so nothing keeps writing into the removed work dir.
stop_recordings() {
    local pid
    for pid in $(jobs -p); do
        pkill -P "${pid}" 2> /dev/null || true
        kill "${pid}" 2> /dev/null || true
    done
}
trap 'stop_recordings; rm -rf "${work_dir}"' EXIT

record() {
    local name=$1 build=$2
    local args=(--map "<RTTR_RTTR>/${map_path}" --ai aijh --ai aijh --maxGF "${gf}"
                --random_init "${seed}" --random_ai_init "${seed}" --replay "${work_dir}/${name}.rpl")
    [[ -z "${settings}" ]] || args+=(--settings "${settings}")
    mkdir -p "${work_dir}/userdata-${name}"
    echo "== recording ${name}: ${map_path}, ${gf} GF, seed ${seed}"
    RTTR_USERDATA_DIR="${work_dir}/userdata-${name}" RTTR_RTTR_DIR="${rttr_data}" "${build}/bin/ai-battle" "${args[@]}" \
        > "${work_dir}/${name}.log" 2>&1 || { tail -20 "${work_dir}/${name}.log" >&2; fail "ai-battle failed (${name})"; }
    [[ -s "${work_dir}/${name}.rpl" ]] || fail "no replay written (${name})"
}
# The two runs are independent; record them in parallel. fail() in a background job only ends that job.
record old "${old_build}" & old_pid=$!
record new "${new_build}" & new_pid=$!
wait "${old_pid}" || fail "recording with the base build failed"
wait "${new_pid}" || fail "recording with the current build failed"

# Replay header: signature "RTTRRP2" (7 bytes), format version (2), build revision (8), save time (8).
python3 - "${work_dir}/old.rpl" "${work_dir}/new.rpl" <<'PY'
import sys

REVISION_AND_TIME = slice(9, 25)
old, new = (bytearray(open(path, "rb").read()) for path in sys.argv[1:3])
if old[:7] != b"RTTRRP2" or new[:7] != b"RTTRRP2":
    sys.exit("replay-diff: not a replay file")
for data in (old, new):
    data[REVISION_AND_TIME] = bytes(REVISION_AND_TIME.stop - REVISION_AND_TIME.start)
if old == new:
    print(f"== identical ({len(old)} bytes, header revision and save time ignored)")
    sys.exit(0)
first = next((i for i, (a, b) in enumerate(zip(old, new)) if a != b), min(len(old), len(new)))
print(f"== DIFFERENT: sizes {len(old)} / {len(new)} bytes, first difference at offset {first}")
sys.exit(1)
PY
