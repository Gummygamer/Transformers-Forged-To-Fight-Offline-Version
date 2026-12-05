#!/usr/bin/env python3
"""Lay out the story-board scenery and write Server/data/story_scenery.json.

The server cannot invent props: a tile carries `renderTemplate {id, rot}` and the client instantiates that prefab of
the quest's theme library (or of library_common) with its top-left corner on the tile. The footprint of each prefab is
the `SlotDefinitions` entry of the 9.2 global `quest` bundle (width along tile x, length along tile y); the heights
below are the mesh AABB tops from the 9.2 theme bundles (world units, one tile = 20). Both were read with UnityPy.

Rules, so nothing hides a story node:
  * no piece covers a walkable tile;
  * a piece taller than LOW_HEIGHT keeps at least one empty tile between itself and every node it is not wholly
    behind (see below);
  * only low pieces (rubble, ground rocks) may sit next to a node.
The board camera looks over the player's shoulder across the board, toward -y on the boards whose path runs along x
and toward +y on the Motormaster board (seen on the phone: BOARDS[...]["far"]). A tall piece beside or in front of a
node fills the view and hides the boss cards; one wholly beyond it on the far side is backdrop and may stand next to it. A path that runs along the board edge would have nothing on that side, so pieces anchored on the
x=0 / y=0 edge may be turned 180 degrees and reach past the board onto the fringe terrain.
Each board gets landmarks (the "buildings": outposts, terraformers, temples, portals) ahead of and beside the path
first, then energon harvesters one tile clear of the fights, then landmasses filling the rest, largest first. The layout is seeded by the
quest id, so it is reproducible.

Usage: tools/gen_story_scenery.py [--print]   (--print draws each board as ASCII)
"""
import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Server/data/story_scenery.json"

PAD = 6          # filler tiles added beyond the path (gamedata.lbl scenery_pad)
LOW_HEIGHT = 15  # pieces at most this tall may stand next to a node

# id: (width, length, height). Only ids present in both the theme library and SlotDefinitions.
THEMES = {
    "primordial": {
        "landmarks": {
            "qb_landmark_3x3_01": (3, 3, 68),   # Quintesson terraformer, smoking
            "qb_landmark_4x3_01": (4, 3, 193),  # boring machine
            "qb_landmark_4x4_01": (4, 4, 30),   # ancient portal
            "qb_landmark_5x4_01": (5, 4, 44),   # Quintesson outpost
            "qb_landmark_6x6_01": (6, 6, 62),   # Prime obelisk with lightning
        },
        "landmasses": {
            "qb_landmass_6x6_01": (6, 6, 56),   # volcano
            "qb_landmass_5x5_02": (5, 5, 42),   # crashed ship
            "qb_landmass_5x5_01": (5, 5, 30),   # crystals
            "qb_landmass_4x8_01": (4, 8, 49),   # temple
            "qb_landmass_3x9_01": (3, 9, 9),    # lava channel
            "qb_landmass_3x7_01": (3, 7, 29),   # temple ruins
            "qb_landmass_3x7_02": (3, 7, 25),
            "qb_landmass_4x4_01": (4, 4, 27),   # outcropping
            "qb_landmass_3x5_01": (3, 5, 21),
            "qb_landmass_3x4_01": (3, 4, 25),
            "qb_landmass_3x3_02": (3, 3, 50),   # rocks and obelisk
            "qb_landmass_3x3_01": (3, 3, 7),
            "qb_landmass_2x2_01": (2, 2, 8),
            "qb_landmass_2x2_diag_01": (2, 2, 5),
            "qb_landmass_1x1_01": (1, 1, 8),
            "qb_landmass_1x1_02": (1, 1, 3),
            "qb_landmass_1x1_03": (1, 1, 4),
        },
        "harvesters": ["qb_energonharvester_1x1_01", "qb_energonharvester_1x1_02"],
        "boss_harvester": "qb_energonharvester_1x1_Boss",
    },
    "ruinedcity": {
        "landmarks": {
            "qb_landmass_4x4_01": (4, 4, 55),   # collapsed tower block
            "qb_landmass_3x9_02": (3, 9, 64),   # tower ridge
            "qb_landmass_3x9_01": (3, 9, 40),   # arch ruins
        },
        "landmasses": {
            "qb_landmass_6x6_01": (6, 6, 38),
            "qb_landmass_5x5_01": (5, 5, 40),
            "qb_landmass_4x10_01": (4, 10, 47),
            "qb_landmass_4x8_01": (4, 8, 38),
            "qb_landmass_3x7_01": (3, 7, 23),
            "qb_landmass_3x7_02": (3, 7, 13),
            "qb_landmass_3x5_01": (3, 5, 27),
            "qb_landmass_3x4_01": (3, 4, 32),
            "qb_landmass_3x3_02": (3, 3, 56),
            "qb_landmass_3x3_01": (3, 3, 2),    # broken arch, low
        },
        "harvesters": ["qb_energonharvester_1x1_01"],
        "boss_harvester": "qb_energonharvester_1x1_01",
    },
    "unicron": {
        "landmarks": {
            "qb_una_her_7x7_03": (7, 7, 93),    # hero statue
            "qb_unm_her_5x5_01": (5, 5, 75),    # sensor tower
            "qb_una_gen_3x5_01": (3, 5, 53),    # temple
            "qb_una_gen_3x3_02": (3, 3, 39),    # temple
            "qb_una_arc_3x7_01": (3, 7, 71),    # arch
        },
        "landmasses": {
            "qb_una_her_7x7_04": (7, 7, 48),    # arena
            "qb_unm_her_7x7_01": (7, 7, 72),
            "qb_una_gen_5x5_02": (5, 5, 60),
            "qb_unm_gen_3x5_01": (3, 5, 57),    # horns
            "qb_unm_gen_3x3_02": (3, 3, 32),
            "qb_unm_gen_3x3_01": (3, 3, 67),
            "qb_una_gen_3x3_01": (3, 3, 31),    # shrine
            "qb_una_gen_3x3_04": (3, 3, 13),    # cliff, low
            "qb_un_gen_2x2_01": (2, 2, 23),
            "qb_un_gen_1x1_01": (1, 1, 12),     # bot debris, low
            "qb_un_gen_1x1_02": (1, 1, 43),     # antenna
        },
        "harvesters": ["qb_un_gen_1x1_02"],
        "boss_harvester": "qb_un_gen_1x1_02",
    },
}

# The custom story boards (gamedata.lbl build_quest_map_base): dimension, theme (quest_terrain.json),
# walkable tiles, fight tiles and the final boss tile, as (x, y).
BOARDS = {
    "2.1.1": {"far": -1, "dim": 4, "theme": "ruinedcity", "nodes": [(0, 1), (1, 1), (2, 1), (3, 1)],
              "fights": [(1, 1), (2, 1)], "boss": (3, 1)},
    "2.2.1": {"far": -1, "dim": 4, "theme": "unicron", "nodes": [(0, 1), (1, 1), (2, 1), (3, 1)],
              "fights": [(1, 1), (2, 1)], "boss": (3, 1)},
    "2.3.1": {"far": -1, "dim": 5, "theme": "primordial", "nodes": [(0, 2), (1, 2), (2, 1), (2, 3), (3, 2)],
              "fights": [(1, 2), (2, 1), (2, 3)], "boss": (3, 2)},
    "2.3.2": {"far": -1, "dim": 5, "theme": "primordial", "nodes": [(0, 2), (1, 2), (2, 2), (3, 2), (4, 2)],
              "fights": [(1, 2), (2, 2), (3, 2)], "boss": (4, 2)},
    "2.4.1": {"far": 1, "dim": 5, "theme": "primordial", "nodes": [(2, 1), (2, 2), (1, 2), (3, 2), (2, 3), (2, 4)],
              "fights": [(1, 2), (3, 2), (2, 3)], "boss": (2, 4)},
}


def rect(x, y, w, l, rot):
    """The tiles a piece covers, unclipped: rot 0 grows +x/+y from its anchor, rot 180 grows -x/-y."""
    if rot == 180:
        return x - w + 1, y - l + 1, x, y
    return x, y, x + w - 1, y + l - 1


def near(nodes, r, gap, far):
    """True when the rectangle comes within `gap` tiles (Chebyshev) of a node, unless it lies wholly beyond that node
    on the side the board camera looks toward (`far` = -1 for smaller y, +1 for larger y): there it is backdrop."""
    x0, y0, x1, y1 = r
    return any(x0 - gap <= nx <= x1 + gap and y0 - gap <= ny <= y1 + gap
               and not (far < 0 and y1 < ny) and not (far > 0 and y0 > ny) for nx, ny in nodes)


def on_board(r, n):
    x0, y0, x1, y1 = r
    return [(i, j) for i in range(max(0, x0), min(n - 1, x1) + 1) for j in range(max(0, y0), min(n - 1, y1) + 1)]


def spots_for(occ, n, nodes, far, w, l, h):
    """Every legal anchor: rot 0 wholly on the board, or rot 180 anchored on the x=0 or y=0 edge so the piece
    reaches past the board onto the fringe terrain (the side of a path that runs along the edge)."""
    gap = 0 if h <= LOW_HEIGHT else 1
    out = []
    for x in range(n):
        for y in range(n):
            for rot in (0, 180):
                r = rect(x, y, w, l, rot)
                if rot == 0 and (r[2] >= n or r[3] >= n):
                    continue
                if rot == 180 and not (r[0] < 0 or r[1] < 0):
                    continue
                if any(c in occ for c in on_board(r, n)) or near(nodes, r, gap, far):
                    continue
                out.append((x, y, rot))
    return out


def take(occ, pieces, n, pid, size, spot):
    w, l, _ = size
    x, y, rot = spot
    occ.update(on_board(rect(x, y, w, l, rot), n))
    pieces.append({"id": pid, "x": x, "y": y, "rot": rot, "w": w, "l": l})


def centre(spot, w, l):
    x0, y0, x1, y1 = rect(spot[0], spot[1], w, l, spot[2])
    return (x0 + x1) / 2, (y0 + y1) / 2


def place_near(occ, pieces, n, nodes, far, pid, size, target, rng):
    spots = spots_for(occ, n, nodes, far, *size)
    if not spots:
        return False
    tx, ty = target
    spots.sort(key=lambda s: ((centre(s, size[0], size[1])[0] - tx) ** 2 + (centre(s, size[0], size[1])[1] - ty) ** 2, rng.random()))
    take(occ, pieces, n, pid, size, spots[0])
    return True


def place_any(occ, pieces, n, nodes, far, pid, size, rng):
    spots = spots_for(occ, n, nodes, far, *size)
    if not spots:
        return False
    take(occ, pieces, n, pid, size, rng.choice(spots))
    return True


def layout(qid, spec):
    theme = THEMES[spec["theme"]]
    n = spec["dim"] + PAD
    nodes = spec["nodes"]
    far = spec["far"]
    rng = random.Random(qid)
    occ = set(nodes)
    pieces = []
    # The first landmark stands ahead of the final node, the second beyond the middle of the path on the side the
    # camera looks toward, where it is the backdrop of every move.
    bx, by = spec["boss"]
    px, py = spec["nodes"][-2] if spec["nodes"][-1] == spec["boss"] else spec["nodes"][-1]
    ahead = (bx + 4 * (bx - px), by + 4 * (by - py))
    mid = (sum(p[0] for p in nodes) / len(nodes), (min(p[1] for p in nodes) - 3) if far < 0 else (max(p[1] for p in nodes) + 3))
    marks = sorted(theme["landmarks"].items(), key=lambda kv: -kv[1][0] * kv[1][1])
    first = marks[rng.randrange(min(2, len(marks)))]
    place_near(occ, pieces, n, nodes, far, first[0], first[1], ahead, rng)
    rest = [m for m in marks if m[0] != first[0]]
    rng.shuffle(rest)
    for pid, size in rest:
        if place_near(occ, pieces, n, nodes, far, pid, size, mid, rng):
            break
    # energon harvesters one tile clear of each fight, the boss one by the final node
    for idx, (fx, fy) in enumerate(spec["fights"] + [spec["boss"]]):
        pid = theme["boss_harvester"] if (fx, fy) == spec["boss"] else theme["harvesters"][idx % len(theme["harvesters"])]
        ring = [(fx + dx, fy + dy) for dx in range(-2, 3) for dy in range(-2, 3) if max(abs(dx), abs(dy)) == 2]
        rng.shuffle(ring)
        for x, y in ring:
            if 0 <= x < n and 0 <= y < n and (x, y) not in occ and not near(nodes, (x, y, x, y), 1, far) and (y - fy) * far >= 0:
                take(occ, pieces, n, pid, (1, 1, 30), (x, y, 0))
                break
    # landmasses, largest first, until nothing more fits
    masses = sorted(theme["landmasses"].items(), key=lambda kv: -kv[1][0] * kv[1][1])
    for _ in range(3):
        for pid, size in masses:
            place_any(occ, pieces, n, nodes, far, pid, size, rng)
    return n, pieces


def draw(qid, n, spec, pieces):
    cells = [["." for _ in range(n)] for _ in range(n)]
    for k, p in enumerate(pieces):
        ch = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"[k % 62]
        for i, j in on_board(rect(p["x"], p["y"], p["w"], p["l"], p["rot"]), n):
            cells[i][j] = ch
    for x, y in spec["nodes"]:
        cells[x][y] = "#"
    print("==", qid, spec["theme"], "%dx%d" % (n, n))
    for x in range(n):
        print("  x=%2d %s" % (x, " ".join(cells[x])))
    for k, p in enumerate(pieces):
        print("   ", "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"[k % 62], p["id"], (p["x"], p["y"]), p["rot"])


def main():
    quests = {}
    for qid, spec in BOARDS.items():
        n, pieces = layout(qid, spec)
        quests[qid] = pieces
        if "--print" in sys.argv:
            draw(qid, n, spec, pieces)
    data = {
        "_doc": "Story-board scenery, generated by tools/gen_story_scenery.py (edit that, then rerun it). Each piece puts "
                "renderTemplate {id, rot} on tile (x, y) of the padded board; w/l are its SlotDefinitions footprint, growing +x/+y from the anchor at rot 0 and -x/-y at rot 180 (edge pieces reach off the board). "
                "The server drops a piece that would cover a walkable tile, overlap another piece or leave the board. "
                "Ids must exist in the quest's theme library (quest_terrain.json theme).",
        "quests": quests,
    }
    OUT.write_text(json.dumps(data, indent=1) + "\n")


if __name__ == "__main__":
    main()
