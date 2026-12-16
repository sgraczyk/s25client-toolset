#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Lints this repository: ShellCheck for shell scripts, ruff and a compile check for Python, luac for Lua. A missing
# tool is skipped with a note; LINT_STRICT=1 (used by CI) makes a missing tool an error.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
luac=${LUAC:-luac}
status=0
missing=()

have() {
    command -v "$1" > /dev/null && return 0
    missing+=("$1")
    echo "== $1: not installed, skipped"
    return 1
}

shell_files=()
while IFS= read -r file; do shell_files+=("${file}"); done < <(git ls-files '*.sh')
python_files=()
while IFS= read -r file; do python_files+=("${file}"); done < <(git ls-files '*.py')
lua_files=()
while IFS= read -r file; do lua_files+=("${file}"); done < <(git ls-files '*.lua')

if have shellcheck; then
    echo "== shellcheck: ${#shell_files[@]} files"
    shellcheck "${shell_files[@]}" || status=1
fi

echo "== python compile: ${#python_files[@]} files"
python3 -m py_compile "${python_files[@]}" || status=1
if have ruff; then
    echo "== ruff"
    ruff check --quiet "${python_files[@]}" || status=1
fi

if have "${luac}"; then
    echo "== ${luac} -p: ${#lua_files[@]} files"
    "${luac}" -p "${lua_files[@]}" || status=1
    rm -f luac.out
fi

if [[ ${#missing[@]} -gt 0 && ${LINT_STRICT:-0} == 1 ]]; then
    echo "lint: missing tools with LINT_STRICT=1: ${missing[*]}" >&2
    status=1
fi
[[ ${status} == 0 ]] && echo "== lint ok" || echo "lint: failed" >&2
exit "${status}"
