#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Configures (once), builds and runs the replay test (tests/s25Main/autoplay) on a RelWithDebInfo tree.

set -euo pipefail

s25client_dir=${S25CLIENT_DIR:-"${HOME}/Projects/open-source/s25client"}
build_dir=${BUILD_REL:-"${s25client_dir}/build-rel"}

cd "${s25client_dir}"

if [[ ! -f "${build_dir}/CMakeCache.txt" ]]; then
    echo "== configuring ${build_dir}"
    cmake_args=(
        -S . -B "${build_dir}"
        -DCMAKE_BUILD_TYPE=RelWithDebInfo
        -DRTTR_ENABLE_WERROR=ON
        -DRTTR_BUNDLE=OFF
    )
    if [[ -d /opt/local/libexec/boost ]]; then
        boost_dir=$(find /opt/local/libexec/boost -maxdepth 1 -type d -name '1.*' | sort -V | tail -1)
        cmake_args+=(-DCMAKE_PREFIX_PATH="/opt/local;${boost_dir}" -DBOOST_ROOT="${boost_dir}")
    fi
    cmake "${cmake_args[@]}"
fi

echo "== building"
cmake --build "${build_dir}" -j"${JOBS:-8}"

echo "== autoplay (the test only exists for optimized configurations, hence -C)"
ctest --test-dir "${build_dir}" -C RelWithDebInfo -R autoplay --output-on-failure "$@"
