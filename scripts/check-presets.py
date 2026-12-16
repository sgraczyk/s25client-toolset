#!/usr/bin/env python3
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
"""Check presets/mines-*.ini against the s25client checkout.

The presets store raw addon ids and option indices. This reads the ids of the *_RESOURCE_BEHAVIOR addons from
libs/s25main/addons/const_addons.h and the option order from the MineResourceBehavior enum, and checks that every
preset sets all four addons to the option its file name names. It catches a renumbered enum or a changed addon id.
"""

import configparser
import os
import re
import sys
from pathlib import Path

ADDONS_HEADER = "libs/s25main/addons/const_addons.h"
ENUM_HEADER = "libs/s25main/gameTypes/MineResourceBehavior.h"
MINE_ADDONS = ["GRANITEMINE_RESOURCE_BEHAVIOR", "COALMINE_RESOURCE_BEHAVIOR", "IRONMINE_RESOURCE_BEHAVIOR",
               "GOLDMINE_RESOURCE_BEHAVIOR"]
PRESET_OPTIONS = {
    "inexhaustible": "Inexhaustible",
    "s4like": "S4LikeExhaustion",
    "workeverywhere": "WorkEverywhere",
    "1.5x": "SlowDepletion1_5x",
    "2x": "SlowDepletion2x",
    "3x": "SlowDepletion3x",
    "4x": "SlowDepletion4x",
}


def read_addon_ids(checkout):
    text = (checkout / ADDONS_HEADER).read_text()
    ids = {}
    for name in MINE_ADDONS:
        match = re.search(rf"\b{name}\s*=\s*(0x[0-9A-Fa-f]+)", text)
        if not match:
            sys.exit(f"error: {name} not found in {ADDONS_HEADER}")
        ids[name] = int(match.group(1), 16)
    return ids


def read_options(checkout):
    path = checkout / ENUM_HEADER
    if not path.exists():
        sys.exit(f"error: {ENUM_HEADER} not found; is the checkout on a branch with the mine resource behavior addons?")
    match = re.search(r"enum class MineResourceBehavior\s*\{([^}]*)\}", path.read_text())
    if not match:
        sys.exit(f"error: enum MineResourceBehavior not found in {ENUM_HEADER}")
    return [name.strip() for name in match.group(1).split(",") if name.strip()]


def main():
    checkout = Path(os.environ.get("S25CLIENT_DIR", Path.home() / "Projects/open-source/s25client"))
    presets_dir = Path(__file__).resolve().parent.parent / "presets"
    ids = read_addon_ids(checkout)
    options = read_options(checkout)
    errors = []
    presets = sorted(presets_dir.glob("mines-*.ini"))
    for preset in presets:
        name = preset.stem.removeprefix("mines-")
        option = PRESET_OPTIONS.get(name)
        if option is None:
            errors.append(f"{preset.name}: no expected option for '{name}', add it to PRESET_OPTIONS")
            continue
        if option not in options:
            errors.append(f"{preset.name}: option {option} is not in the MineResourceBehavior enum")
            continue
        parser = configparser.ConfigParser()
        parser.read(preset)
        values = dict(parser["addons"]) if parser.has_section("addons") else {}
        expected = {str(addon_id): str(options.index(option)) for addon_id in ids.values()}
        if values != expected:
            errors.append(f"{preset.name}: expected {expected} ({option}), found {values}")
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    if errors:
        sys.exit(1)
    print(f"ok: {len(presets)} presets match {ADDONS_HEADER} and {ENUM_HEADER} in {checkout}")


if __name__ == "__main__":
    main()
