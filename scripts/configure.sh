#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Configures a build tree of the s25client checkout once: configure.sh <build-dir> <build-type>.
# Does nothing if the tree already has a CMakeCache.txt. Picks up the MacPorts Boost prefix when present.

set -euo pipefail

build_dir=$1
build_type=$2
s25client_dir=${S25CLIENT_DIR:-"${HOME}/Projects/open-source/s25client"}

[[ -f "${build_dir}/CMakeCache.txt" ]] && exit 0

echo "== configuring ${build_dir} (${build_type})"
cmake_args=(
    -S "${s25client_dir}" -B "${build_dir}"
    -DCMAKE_BUILD_TYPE="${build_type}"
    -DRTTR_ENABLE_WERROR=ON
    -DRTTR_BUNDLE=OFF
)
if [[ -d /opt/local/libexec/boost ]]; then
    boost_dir=$(find /opt/local/libexec/boost -maxdepth 1 -type d -name '1.*' | sort -V | tail -1)
    cmake_args+=(-DCMAKE_PREFIX_PATH="/opt/local;${boost_dir}" -DBOOST_ROOT="${boost_dir}")
fi
cmake "${cmake_args[@]}"
