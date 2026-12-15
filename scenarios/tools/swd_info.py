#!/usr/bin/env python3
# Copyright (C) 2026 Settlers Freaks (sf-team at siedler25.org)
#
# SPDX-License-Identifier: GPL-2.0-or-later
"""Read-only inspection of S2 map files (.swd/.wld) for the scenario scripts.

Layout follows external/libsiedler2 (ArchivItem_Map_Header / ArchivItem_Map):
  header: "WORLD_V1.0", name[20], width u16, height u16, gfxset u8, numPlayers u8, author[20],
          playerHQx[7] u16, playerHQy[7] u16, isInvalid u8, playerFaces[7] u8, areaInfos[250*9] u8, ...
  then 14 layer blocks: id u16 (0x2710), unknown u32, w u16, h u16, multiplier u16,
          blockLength u32, data[blockLength]  (one u8 per node)
  layer 11 is the resource layer: high nibble = resource type, low nibble = amount.
"""

import argparse
import struct
import sys

RESOURCE_LAYER = 11
# Map files use the S2 encoding (see libs/s25main/world/MapLoader.cpp), not the runtime Resource packing
NAME_TO_TYPE = {"water": "water", "coal": "coal", "iron": "iron", "gold": "gold", "granite": "granite",
                "fish": "fish"}


class MapError(RuntimeError):
    pass


def read_header(data):
    if data[:10] != b"WORLD_V1.0":
        raise MapError("not an S2 map file (missing WORLD_V1.0 signature)")
    width, height = struct.unpack_from("<HH", data, 30)
    num_players = data[35]
    hq_x = struct.unpack_from("<7H", data, 56)
    hq_y = struct.unpack_from("<7H", data, 70)
    return width, height, num_players, hq_x, hq_y


def read_layers(data, width, height):
    """Return the layer data blocks. The first block is found by scanning, the rest follow directly."""
    expected = width * height
    start = None
    for pos in range(84, min(len(data) - 16, 84 + 4096), 2):
        block_id, unknown, w, h, multiplier, block_length = struct.unpack_from("<HIHHHI", data, pos)
        if block_id == 0x2710 and unknown == 0 and w == width and h == height and multiplier == 1 \
                and block_length == expected:
            start = pos
            break
    if start is None:
        raise MapError("could not locate the map layer blocks")

    layers = []
    pos = start
    for _ in range(14):
        block_id, unknown, w, h, multiplier, block_length = struct.unpack_from("<HIHHHI", data, pos)
        if block_id != 0x2710 or unknown != 0:
            raise MapError(f"bad layer block at offset {pos}")
        pos += 16
        if multiplier == 0:
            layers.append(None)
            continue
        if block_length != expected:
            raise MapError(f"layer at offset {pos} has unexpected length {block_length}, expected {expected}")
        layers.append(data[pos:pos + block_length])
        pos += block_length
    return layers


def decode_resource(value):
    """Map a map-layer byte to (type, amount) for mineral deposits. Water and fish are ignored."""
    if 0x40 < value < 0x48:
        return "coal", value - 0x40
    if 0x48 < value < 0x50:
        return "iron", value - 0x48
    if 0x50 < value < 0x58:
        return "gold", value - 0x50
    if 0x58 < value < 0x60:
        return "granite", value - 0x58
    return None


def deposit_nodes(layer, width):
    """Yield (x, y, type, amount) for every node with a mineral deposit."""
    if layer is None:
        return
    for idx, value in enumerate(layer):
        decoded = decode_resource(value)
        if decoded:
            yield idx % width, idx // width, decoded[0], decoded[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("map", help="map file (.swd/.wld)")
    parser.add_argument("--resource", default="coal",
                        help="resource to report: " + ", ".join(sorted(NAME_TO_TYPE)) + " (default: coal)")
    parser.add_argument("--hq", type=int, default=0, help="player index whose start position is reported (default: 0)")
    parser.add_argument("--near", type=int, default=None,
                        help="only report resource nodes within this hex distance of the chosen start position")
    parser.add_argument("--lua-table", metavar="NAME", default=None,
                        help="print the matching nodes as a Lua table with the given name")
    args = parser.parse_args()

    with open(args.map, "rb") as file:
        data = file.read()

    global width, height
    width, height, num_players, hq_x, hq_y = read_header(data)
    layers = read_layers(data, width, height)

    if args.resource not in NAME_TO_TYPE:
        raise MapError(f"unknown resource '{args.resource}'")
    wanted = NAME_TO_TYPE[args.resource]
    hq = (hq_x[args.hq], hq_y[args.hq])

    def hex_distance(x, y):
        # Only used to filter "near", a rough distance is enough for picking candidates.
        return max(abs(x - hq[0]), abs(y - hq[1]))

    nodes = []
    for x, y, rtype, amount in deposit_nodes(layers[RESOURCE_LAYER], width):
        if rtype != wanted:
            continue
        if args.near is not None and hex_distance(x, y) > args.near:
            continue
        nodes.append((x, y, amount))

    if args.lua_table:
        print(f"local {args.lua_table} = {{")
        for x, y, amount in nodes:
            print(f"    {{x = {x}, y = {y}, amount = {amount}}},")
        print("}")
        return 0

    print(f"map: {args.map}")
    print(f"size: {width}x{height}, players: {num_players}, gfxset: {data[34]}")
    print(f"start positions: " + ", ".join(f"p{i}=({hq_x[i]},{hq_y[i]})" for i in range(num_players)))
    print(f"{args.resource} nodes: {len(nodes)}, total amount: {sum(n[2] for n in nodes)}")
    if nodes:
        by_amount = {}
        for _, _, amount in nodes:
            by_amount[amount] = by_amount.get(amount, 0) + 1
        print("amounts: " + ", ".join(f"{k}: {v} nodes" for k, v in sorted(by_amount.items())))
        nearest = sorted(nodes, key=lambda n: hex_distance(n[0], n[1]))[:5]
        print(f"nearest to p{args.hq} {(hq[0], hq[1])}: " +
              ", ".join(f"({x},{y}) amount {a}" for x, y, a in nearest))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except MapError as error:
        print(f"error: {error}", file=sys.stderr)
        sys.exit(1)
