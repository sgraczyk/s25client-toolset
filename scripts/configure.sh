#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Configures a build tree of the s25client checkout once: configure.sh <build-dir> <build-type>.
# Does nothing if the tree already has a CMakeCache.txt. Picks up the MacPorts Boost prefix when present, and passes
# RTTR_GAMEDIR (the original game data) when it is set in the environment. In a linked git worktree the project's
# get_git_head_revision fails, so the revision is passed in (it then stays at the configure-time commit).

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
boost_dir=
if [[ -d /opt/local/libexec/boost ]]; then
    boost_dir=$(find /opt/local/libexec/boost -maxdepth 1 -type d -name '1.*' | sort -V | tail -1)
fi
if [[ -n "${boost_dir}" ]]; then
    cmake_args+=(-DCMAKE_PREFIX_PATH="/opt/local;${boost_dir}" -DBOOST_ROOT="${boost_dir}")
fi
if [[ -n "${RTTR_GAMEDIR:-}" ]]; then
    cmake_args+=(-DRTTR_GAMEDIR="${RTTR_GAMEDIR}")
fi
git_dir=$(git -C "${s25client_dir}" rev-parse --absolute-git-dir)
common_dir=$(cd "${s25client_dir}" && cd "$(git rev-parse --git-common-dir)" && pwd)
if [[ "${git_dir}" != "${common_dir}" ]]; then
    cmake_args+=(-DRTTR_REVISION="$(git -C "${s25client_dir}" rev-parse HEAD)")
fi
cmake "${cmake_args[@]}"
