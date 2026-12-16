# Addons

## Addon id → setting

`GlobalGameSettings` stores one unsigned value per addon id. For the `AddonList` addons the value is the index of the
selected option, and the list order must match the `maxEnumValue`-bounded enum in the code. **Append new options at
the end** of both the enum and the option list; the value is part of savegames, replays and presets.

The per-mine resource behavior addons (`libs/s25main/addons/const_addons.h`,
`libs/s25main/gameTypes/MineResourceBehavior.h`):

| Addon | id (hex) | id (decimal) | Options (index) |
|---|---|---|---|
| `GRANITEMINE_RESOURCE_BEHAVIOR` | 0x00800000 | 8388608 | 0 Default, 1 Inexhaustible, 2 S4-like exhaustion, 3 Work everywhere, 4 depletes 1.5x slower, 5 2x, 6 3x, 7 4x |
| `COALMINE_RESOURCE_BEHAVIOR` | 0x00800001 | 8388609 | same list |
| `IRONMINE_RESOURCE_BEHAVIOR` | 0x00800002 | 8388610 | same list |
| `GOLDMINE_RESOURCE_BEHAVIOR` | 0x00800003 | 8388611 | same list |

`0x00800000` is the former `INEXHAUSTIBLE_GRANITEMINES` slot, so old savegames that contain only that addon keep
their meaning (value 1 = inexhaustible).

## Preset files

`ai-battle --settings` reads a plain INI with an `[addons]` section: key = addon id in decimal, value = option index.
Anything else in the file is treated as an error, so a typo cannot be silently ignored.

```ini
[addons]
8388608=7
8388609=7
8388610=7
8388611=7
```

`presets/mines-4x.ini` in this repository is exactly that; `presets/mines-2x.ini` uses `5`. The game itself stores the
same format as a preset in `<RTTR_USERDATA>/PRESETS/`. `make check-presets` checks every `presets/mines-*.ini` against
the addon ids in `const_addons.h` and the option order of `MineResourceBehavior` in the checkout; run it after the
enum or the ids change.

To find the id of another addon: `grep -n "<NAME>" libs/s25main/addons/const_addons.h`, then convert with
`python3 -c "print(0x00800001)"`.

## Where the value is consumed

- `GlobalGameSettings::getSelection(id)` returns the raw index; code that interprets it must validate it
  (`helpers::isValidEnumValue<Enum>(value)`) and fall back to the default.
- `AddonList` addons expose `getNumOptions()`, which the GUI and `Test_UI` use; both must cover every enum value.
- Serialization writes the raw index, so a value that is appended later stays readable for older clients only if it
  is not selected; do not renumber.
- New Lua constants for an addon need a `rttr:GetFeatureLevel()` bump and an entry in `doc/lua/main.md` (asked for in
  the review of #1942). New option values of an existing addon add no constant; say in the PR whether the level changes.
