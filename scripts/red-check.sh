#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Red before green: confirms that a new test fails without the implementation. Puts the given implementation files back
# to their version on the base ref (the tests stay as committed), builds the test target and expects the test to fail.
# The files are restored from HEAD and the target is rebuilt afterwards, also when the script is interrupted.
# Uses no git stash: the stash is shared by all worktrees of the checkout.

set -euo pipefail

s25client_dir=${S25CLIENT_DIR:-"${HOME}/Projects/open-source/s25client"}
build_dir=${BUILD:-"${s25client_dir}/build"}
base_ref=${BASE_REF:-origin/master}
target=
test_filter=
files=()

usage() {
    cat <<EOF
usage: $(basename "$0") --target <test binary> --test <boost test filter> <implementation file>...

  e.g. $(basename "$0") --target Test_integration --test "Production/MineDepletes*" libs/s25main/figures/nofMiner.cpp

Files are paths in the checkout. A file that does not exist on ${base_ref} is removed for the check.
Environment: S25CLIENT_DIR, BUILD (build tree), BASE_REF (default origin/master), JOBS.
EOF
}

fail() { echo "red-check: $*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --target) target=$2; shift 2 ;;
        --test) test_filter=$2; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "unknown option: $1" >&2; usage >&2; exit 1 ;;
        *) files+=("$1"); shift ;;
    esac
done
[[ -n "${target}" && -n "${test_filter}" && ${#files[@]} -gt 0 ]] || { usage >&2; exit 1; }

cd "${s25client_dir}"
[[ -z "$(git status --porcelain)" ]] || fail "uncommitted changes; commit first, the files are restored from HEAD"
for file in "${files[@]}"; do
    git cat-file -e "HEAD:${file}" 2> /dev/null || fail "${file} is not committed on HEAD"
done
git rev-parse --verify --quiet "${base_ref}" > /dev/null || fail "unknown base ref ${base_ref}"

run_test() { "${build_dir}/bin/${target}" --run_test="${test_filter}" --report_level=short; }

build_log="${build_dir}/red-check-build.log"
build_target() { cmake --build "${build_dir}" -j"${JOBS:-8}" --target "${target}" > "${build_log}" 2>&1; }

echo "== green: ${target} --run_test=${test_filter} on HEAD"
build_target || fail "building ${target} on HEAD failed, see ${build_log}"
run_test || fail "the test does not pass on HEAD (or the filter matches no test), nothing to check"

restore() {
    git checkout HEAD -- "${files[@]}"
    echo "== restored ${files[*]}, rebuilding ${target}"
    build_target || echo "red-check: rebuild after restore failed, run: cmake --build ${build_dir} --target ${target}" >&2
}
trap restore EXIT

for file in "${files[@]}"; do
    if git cat-file -e "${base_ref}:${file}" 2> /dev/null; then
        git show "${base_ref}:${file}" > "${file}"
    else
        rm "${file}"
    fi
done
echo "== ${files[*]} set to ${base_ref}"

build_target || fail "${target} does not compile without the implementation, so the test did not run; see ${build_log}.
   Keep the declarations (or a stub) the test needs in the base version, or list every file the build depends on."

echo "== red: ${target} --run_test=${test_filter} without the implementation"
if run_test; then
    fail "the test passes without the implementation, so it does not test the change"
fi
echo "== red confirmed: the test fails without the implementation"
