#!/usr/bin/env bash
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Creates a topic branch from the current upstream master in the s25client checkout.

set -euo pipefail

s25client_dir=${S25CLIENT_DIR:-"${HOME}/Projects/open-source/s25client"}
name=${1:-}

if [[ -z "${name}" ]]; then
    echo "usage: $(basename "$0") <short-name>   e.g. mine-resource-multiplier" >&2
    exit 1
fi
if [[ ! "${name}" =~ ^[a-z0-9][a-z0-9._-]*$ ]]; then
    echo "error: use lower case letters, digits, dots, dashes and underscores" >&2
    exit 1
fi

cd "${s25client_dir}"
git fetch origin --quiet
git switch -c "feature/${name}" origin/master

cat <<EOF

created feature/${name} from origin/master in ${s25client_dir}

next steps
  1. write the test first, confirm it fails without the change
  2. implement, then: make -C "\${TOOLSET_DIR:-$HOME/Projects/sgraczyk/s25client-toolset}" preflight
  3. simulation changes only: make -C "\${TOOLSET_DIR:-$HOME/Projects/sgraczyk/s25client-toolset}" autoplay
  4. push: git push -u fork feature/${name}
  5. draft PR: gh pr create --repo Return-To-The-Roots/s25client --draft --head sgraczyk:feature/${name}
EOF
