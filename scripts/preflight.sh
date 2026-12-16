#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Everything that has to be true before a branch of s25client is pushed: clean build, green tests, formatted files,
# branch based on current master, and no unrelated changes mixed in.

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
s25client_dir=${S25CLIENT_DIR:-"${HOME}/Projects/open-source/s25client"}
build_dir=${BUILD:-"${s25client_dir}/build"}
clang_format=${CLANG_FORMAT:-"${HOME}/.local/bin/clang-format"}
base_ref=${BASE_REF:-origin/master}

cd "${s25client_dir}"

fail() { echo "preflight: $*" >&2; exit 1; }

git rev-parse --is-inside-work-tree > /dev/null 2>&1 || fail "not a git checkout: ${s25client_dir}"
branch=$(git rev-parse --abbrev-ref HEAD)
[[ "${branch}" != "master" ]] || fail "on master; create a topic branch with make change NAME=<name>"

echo "== branch ${branch}"
git fetch origin --quiet
read -r behind ahead < <(git rev-list --left-right --count "${base_ref}...HEAD")
echo "   commits ahead of ${base_ref}: ${ahead}, behind: ${behind}"
[[ ${ahead} -gt 0 ]] || fail "no commits on this branch"
[[ ${behind} -eq 0 ]] || fail "branch is behind ${base_ref}; rebase before pushing (git rebase ${base_ref})"

dirty=$(git status --porcelain || true)
[[ -z "${dirty}" ]] || fail "uncommitted changes:
${dirty}"

changed=$(git diff --name-only --diff-filter=d "${base_ref}...HEAD")
echo "== changed files"
nl=$'\n'
echo "   ${changed//${nl}/${nl}   }"
unexpected=$(echo "${changed}" | grep -vE '^(libs/|tests/|extras/|doc/|data/|CMakeLists.txt|external/|\.github/)' || true)
[[ -z "${unexpected}" ]] || echo "   note: files outside the usual change areas:
${unexpected}"

echo "== build"
"${script_dir}/configure.sh" "${build_dir}" Debug
grep -qx 'RTTR_ENABLE_WERROR:BOOL=ON' "${build_dir}/CMakeCache.txt" \
    || fail "${build_dir} is not configured with -DRTTR_ENABLE_WERROR=ON, warnings would pass"
cmake --build "${build_dir}" -j"${JOBS:-8}" || fail "build failed (warnings are errors)"
echo "   ok"

echo "== tests"
test_log=$(mktemp "${TMPDIR:-/tmp}/s25client-preflight-ctest-XXXXXX")
ctest --test-dir "${build_dir}" --output-on-failure -j"${JOBS:-8}" > "${test_log}" 2>&1 \
    || fail "tests failed, full output in ${test_log}:
$(grep -A 50 'The following tests FAILED' "${test_log}" || tail -30 "${test_log}")"
grep -E 'tests passed|Total Test time' "${test_log}" | sed 's/^/   /' || true
rm -f "${test_log}"

echo "== clang-format"
if [[ ! -x "${clang_format}" ]]; then
    [[ ${ALLOW_NO_FORMAT:-0} == 1 ]] \
        || fail "${clang_format} not found; install clang-format 10 or set CLANG_FORMAT (ALLOW_NO_FORMAT=1 skips this check)"
    echo "   skipped: ${clang_format} not found and ALLOW_NO_FORMAT=1" >&2
else
    version=$("${clang_format}" --version | sed -E 's/.*version ([0-9.]+).*/\1/')
    [[ "${version}" == 10.* ]] || echo "   warning: clang-format ${version}, CI uses 10" >&2
    cpp_files=$(echo "${changed}" | grep -E '\.(cpp|h|hpp)$' || true)
    if [[ -n "${cpp_files}" ]]; then
        # shellcheck disable=SC2086
        "${clang_format}" --dry-run --Werror ${cpp_files} || fail "clang-format would change files; run it with -i"
        echo "   ok"
    else
        echo "   no C++ files changed"
    fi
fi

echo "== done: ${branch} is ready to push"
echo "   git push -u fork ${branch}"
echo "   for simulation changes also run: make autoplay"
