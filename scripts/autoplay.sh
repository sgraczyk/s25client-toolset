#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Configures (once), builds and runs the replay test (tests/s25Main/autoplay) on a RelWithDebInfo tree.

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
s25client_dir=${S25CLIENT_DIR:-"${HOME}/Projects/open-source/s25client"}
build_dir=${BUILD_REL:-"${s25client_dir}/build-rel"}

cd "${s25client_dir}"
"${script_dir}/configure.sh" "${build_dir}" RelWithDebInfo
grep -qx 'CMAKE_BUILD_TYPE:STRING=RelWithDebInfo' "${build_dir}/CMakeCache.txt" \
    || { echo "autoplay: ${build_dir} is not a RelWithDebInfo tree, the autoplay test would not exist" >&2; exit 1; }
grep -qx 'RTTR_ENABLE_WERROR:BOOL=ON' "${build_dir}/CMakeCache.txt" \
    || { echo "autoplay: ${build_dir} is not configured with -DRTTR_ENABLE_WERROR=ON" >&2; exit 1; }

echo "== building"
cmake --build "${build_dir}" -j"${JOBS:-8}"

echo "== autoplay (the test only exists for optimized configurations, hence -C)"
ctest --test-dir "${build_dir}" -C RelWithDebInfo -R autoplay --output-on-failure "$@"
