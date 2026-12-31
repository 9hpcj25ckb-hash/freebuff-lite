"""Orbis Grove - original pixel art + entity texture/geometry helpers.

Pure Python standard library only (no PIL). All art in this module is original
code-generated pixel art in the style of the Orbis Grove concept thumbnails.
"""
import os
import random
import struct
import zlib

from orbis_models import build_entity_specs  # noqa: E402,F401  (re-exported for build_orbis.py)

# ---------------------------------------------------------------------------
# PNG writer
# ---------------------------------------------------------------------------

def write_png(path, img):
    """Write an RGB(A) image (list of rows of (r,g,b,a) tuples) as a PNG file."""
    h = len(img)
    w = len(img[0])
    raw = bytearray()
    for row in img:
        raw.append(0)
        for px in row:
            raw.extend(px)
    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data +
                struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff))
    png = (b"\x89PNG\r\n\x1a\n" +
           chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) +
           chunk(b"IDAT", zlib.compress(bytes(raw), 9)) +
           chunk(b"IEND", b""))
    parent = os.path.dirname(os.path.abspath(path))
    os.makedirs(parent, exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def blank(w, h, color=(0, 0, 0, 0)):
    return [[color for _ in range(w)] for _ in range(h)]


def put(img, x, y, color):
    if 0 <= y < len(img) and 0 <= x < len(img[0]):
        img[y][x] = color


def rect(img, x, y, w, h, color):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            put(img, xx, yy, color)


def hexc(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def shade(color, factor):
    r, g, b, a = color
    f = lambda v: max(0, min(255, int(v * factor)))
    return (f(r), f(g), f(b), a)


def blend(c1, c2, t):
    return tuple(int(c1[i] * (1 - t) + c2[i] * t) for i in range(4))


# ---------------------------------------------------------------------------
# 16x16 item art (ASCII maps -> RGBA)
# ---------------------------------------------------------------------------

ITEM_PALETTES = {
    "orbis_sword": {
        "o": "#0b2a33", "L": "#b6fff4", "C": "#4fe0d2", "D": "#1f9aa3",
        "G": "#3b2a17", "g": "#8a5a2b", "H": "#6f431c", "h": "#a56a33",
    },
    "trork_club": {
        "o": "#1e1208", "h": "#a06a35", "H": "#6b4420", "g": "#3a2a1a",
        "r": "#8a3a2a",
    },
    "kweebec_leaf": {
        "o": "#0c3a20", "g": "#2f8f4a", "G": "#46c063", "L": "#a7f5b0",
    },
    "ember_shard": {
        "o": "#5a2208", "Y": "#ffe08a", "W": "#ffab3d", "O": "#e06a1a",
    },
    "wardens_edge": {
        "o": "#0a1f26", "L": "#dffff4", "E": "#35c9ac", "D": "#146e68",
        "G": "#b8912f", "g": "#7a5a1f", "H": "#5a3a1c", "h": "#8a5a2b",
    },
    "groveborn": {
        "o": "#0c2218", "L": "#e4fff0", "C": "#66d68f", "D": "#2c9458",
        "G": "#c9a23a", "g": "#8a6a24", "H": "#5a3a1c", "h": "#8a5a2b",
    },
    "grove_guide": {
        "o": "#0b2418", "g": "#2f8f4a", "G": "#46c063", "d": "#1f5a3a",
        "p": "#f2e8c8", "P": "#d8c8a0", "L": "#b6fff4",
    },
    "grove_stew": {
        "o": "#3a2412", "b": "#8a5a2b", "B": "#b07a3e", "s": "#7fcf5a",
        "S": "#c9f08a", "r": "#e8a63a", "w": "#f2e6c6",
    },
    "swiftroot": {
        "o": "#5a3412", "c": "#e0a94a", "C": "#f4c96a", "d": "#a86a2c",
        "g": "#5fb56b", "G": "#3f9a55",
    },
    "grove_plume": {
        "o": "#1c2a22", "w": "#f2f6ea", "W": "#ffffff", "g": "#7fd08a",
        "s": "#4a9a5a", "t": "#c8d8b8",
    },
    "speckled_egg": {
        "o": "#5a4a32", "w": "#f4ead0", "W": "#fff8e4", "s": "#b08a5e",
        "d": "#8a6a44",
    },
    "cottontail_pelt": {
        "o": "#3a2a1c", "f": "#c8a878", "F": "#e8d2b0", "d": "#8a6a48",
        "s": "#6b4a2c", "w": "#f4ead8",
    },
    "sandreaver": {
        "o": "#2a1c10", "L": "#fff0b0", "W": "#fff4c8", "C": "#e8c45a", "D": "#b8893f",
        "H": "#6b4a22", "h": "#8a5a2b", "G": "#7fe0d0",
    },
    "sunstring_bow": {
        "o": "#2a1c10", "W": "#fff0b0", "G": "#e8c45a", "s": "#f2f6ea", "h": "#8a5a2b",
    },
    "sun_arrow": {
        "o": "#2a1c10", "W": "#fff0b0", "G": "#e8c45a", "s": "#8a5a2b", "f": "#7fe0d0",
    },
    "wyrmfang": {
        "o": "#0a1f26", "L": "#dffff4", "E": "#35c9ac", "D": "#146e68",
        "G": "#b8912f", "g": "#7a5a1f", "H": "#5a3a1c", "h": "#8a5a2b",
    },
    "dunehide_chest": {
        "o": "#2a1c10", "T": "#d9b46a", "t": "#b8893f", "d": "#8a6a3a",
        "G": "#7fe0d0", "g": "#2f8a8a",
    },
    "dune_tonic": {
        "o": "#2a1c10", "c": "#e8c45a", "g": "#7fe0d0", "G": "#b6fff4",
        "w": "#f2e8c8", "r": "#e2603a",
    },
    "sun_shard": {
        "o": "#5a2208", "Y": "#ffe08a", "W": "#fff4c8", "O": "#ffab3d", "D": "#e06a1a",
    },
    "wyrm_scale": {
        "o": "#0a1f26", "L": "#dffff4", "E": "#35c9ac", "D": "#146e68",
        "P": "#8a6ad9", "p": "#5a3a9a",
    },
    "sun_key": {
        "o": "#3a2412", "G": "#e8c45a", "g": "#b8893f", "Y": "#fff0b0", "D": "#ffab3d",
    },
    "frost_mote": {
        "o": "#1c3a5a", "L": "#ffffff", "C": "#bfe8ff", "D": "#5ab8e8", "d": "#2a7ab8",
    },
    "frost_key": {
        "o": "#1c3a5a", "L": "#e8f8ff", "C": "#8fd8f4", "D": "#3a8ac8", "d": "#2a6a9a", "G": "#bfe8ff",
    },
    "rimecleaver": {
        "o": "#0c1c2a", "L": "#e8f8ff", "E": "#8fd8f4", "D": "#3a8ac8", "d": "#2a6a9a",
        "H": "#5a3a1c", "h": "#8a5a2b", "G": "#d8e8f4", "g": "#7a9ab8",
    },
    "frostguard_legs": {
        "o": "#12202c", "L": "#e8f4ff", "C": "#8fd0e8", "D": "#4a8ab8",
        "B": "#2a4a6a", "b": "#1c3450",
    },
    "frostberry": {
        "o": "#102a44", "B": "#3a8ae0", "b": "#2a5ab8", "L": "#bfe8ff",
        "g": "#5fb56b", "G": "#3f9a55",
    },
    "frost_lantern": {
        "o": "#14222e", "F": "#2a3a4a", "f": "#4a5a6a", "L": "#e8fbff",
        "C": "#8fe0ff", "D": "#4ab8e8", "G": "#bfe8ff",
    },
    "heartstone": {
        "o": "#0c2a24", "L": "#d8fff4", "E": "#5ae0c0", "D": "#1f9a8a", "d": "#14766a", "M": "#a8f4e8",
    },
}

ITEM_ROWS = {
    "orbis_sword": [
        "................",
        "............oo..",
        "...........oLCo.",
        "..........oLCCo.",
        ".........oLCCo..",
        "........oLCCo...",
        ".......oLCCo....",
        "......oLCCo.....",
        ".....oLCCo......",
        "....oLCCo.......",
        "....oCCDo.......",
        "...ooGGo........",
        "..oHHGgo........",
        "..ohhHo.........",
        "...ohHo.........",
        "....oo..........",
    ],
    "trork_club": [
        "................",
        "...........ooo..",
        ".........oohhho.",
        "........ohhhhHho",
        ".......ohhhhHHo.",
        "......ohhhHHHo..",
        ".....ohhHHHo....",
        "....ohhHHHo.....",
        "...ohhHHo.......",
        "..ohHHo.........",
        "..oHHo..........",
        ".oHHo...........",
        ".oggo...........",
        "..oo............",
        "................",
        "................",
    ],
    "kweebec_leaf": [
        "................",
        "............ooo.",
        "..........oogGo.",
        ".........ogLLGo.",
        "........ogLLGo..",
        ".......ogLLGo...",
        "......ogLLGo....",
        ".....ogLLGo.....",
        "....ogLLGo......",
        "...ogLLGo.......",
        "..ogLGGo........",
        "..oGGGo.........",
        "..oGgo..........",
        "...oo...........",
        "................",
        "................",
    ],
    "ember_shard": [
        "................",
        "...........ooo..",
        "..........oYYo..",
        ".........oYWWo..",
        "........oYWWOo..",
        ".......oYWWOo...",
        "......oYWWOo....",
        ".....oYWWOo.....",
        "....oYWWOo......",
        "...oYWWOo.......",
        "..oYWOOo........",
        "..oOOoo.........",
        "..oo............",
        "................",
        "................",
        "................",
    ],
    "wardens_edge": [
        "................",
        "............oo..",
        "...........oLEo.",
        "..........oLEEo.",
        ".........oLEEo..",
        "........oLEEo...",
        ".......oLEEo....",
        "......oLEEo.....",
        ".....oLEEo......",
        "....oLEEo.......",
        "....oEEDo.......",
        "...ooGGo........",
        "..oHHGgo........",
        "..ohhHo.........",
        "...ohHo.........",
        "....oo..........",
    ],
    "groveborn": [
        "................",
        "............oo..",
        "...........oLDo.",
        "..........oLCo..",
        ".........oLCo...",
        "........oLCo....",
        ".......oLCo.....",
        "......oLCo......",
        ".....oLCo.......",
        "....oLCo........",
        "....oCDo........",
        "...ooGGo........",
        "..oHHGgo........",
        "..ohhHo.........",
        "...ohHo.........",
        "....oo..........",
    ],
    "grove_guide": [
        "................",
        "....oooooooo....",
        "...oGGGGGGGGo...",
        "...oGdGGGGGdo...",
        "...oGGdLLdGGo...",
        "...oGGdLGdGGo...",
        "...oGGdLLdGGo...",
        "...oGdGGGGdGo...",
        "...oGGGGGGGGo...",
        "...oGggggggGo...",
        "...oGppppppPo...",
        "...oGppppppPo...",
        "...oGppppppPo...",
        "...oGPPPPPPPo...",
        "...oooooooooo...",
        "................",
    ],
    "grove_stew": [
        "................",
        "................",
        "....oooooooo....",
        "...owwwwwwwwo...",
        "..osSsSrsSssSo..",
        "..osSsssSssSso..",
        "..obBBBBBBBBbo..",
        "...obBBBBBBbo...",
        "....obBBBBbo....",
        ".....obBBbo.....",
        "......obbo......",
        ".......oo.......",
        "................",
        "................",
        "................",
        "................",
    ],
    "swiftroot": [
        "................",
        "................",
        ".....gg..gg.....",
        "....gGGggGGg....",
        "...oooooooooo...",
        "..ocCccdcccCco..",
        ".ocCcCcccCdccco.",
        ".occdcccCcCccdo.",
        ".ocCccdcccccCco.",
        ".occCccccdcccdo.",
        ".ocdcccCcccCcco.",
        "..occcdccCcCco..",
        "...oooooooooo...",
        "................",
        "................",
        "................",
    ],
    "grove_plume": [
        "................",
        "...........ooo..",
        ".........oowWo..",
        "........owWWgo..",
        ".......owWWgo...",
        "......owWWgo....",
        ".....owWtgo.....",
        "....owWtgo......",
        "....oWtgo.......",
        "...owtgo........",
        "...otgo.........",
        "..osgo..........",
        "..oso...........",
        "..oo............",
        "................",
        "................",
    ],
    "speckled_egg": [
        "................",
        "......oooo......",
        ".....oWwwwo.....",
        "....oWwwwwwo....",
        "...oWwwswwwso...",
        "...oWwwwwwwwo...",
        "..oWwswwwwdwwo..",
        "..oWwwwwwswwwo..",
        "..oWwwdwwwwwwo..",
        "..oWswwwwswwdo..",
        "..oWwwwwwwwwwo..",
        "...owwwsdwwwo...",
        "...owwwwwwswo...",
        "....owwwwwwo....",
        ".....oooooo.....",
        "................",
    ],
    "cottontail_pelt": [
        "................",
        "................",
        "....oooooooo....",
        "...oFFfffdffo...",
        "..oFffdffffddo..",
        "..oFffFFfffddo..",
        "..offdFFffddso..",
        "..offfdffdddso..",
        "..ofddfdddssso..",
        "..oddddddsssso..",
        "...odddssssso...",
        "....ooosssoo....",
        "......oooo......",
        "................",
        "................",
        "................",
    ],
    "sandreaver": [
        "................",
        "...........ooo..",
        ".........ooLCCo.",
        "........oLCCCWo.",
        ".......oLCWWCo..",
        "......oLCWCCo...",
        ".....oLCCCCo....",
        "....oLCCCWo.....",
        "....oCCCDo......",
        ".....oGDo.......",
        "...ooHGo........",
        "..oHHHo.........",
        "..ohHHo.........",
        "...ohHo.........",
        "....oo..........",
        "................",
    ],
    "sunstring_bow": [
        "................",
        "......oooo......",
        "....ooWGGho.....",
        "...oWGGooho.....",
        "..oWGo..oso.....",
        "..oGo...oso.....",
        ".oWGo...oso.....",
        ".oGo....oso.....",
        ".oGo....oso.....",
        ".oGo....oso.....",
        ".oWGo...oso.....",
        "..oGo...oso.....",
        "..oWGo..oso.....",
        "...oWGGohoo.....",
        "....ooWGho......",
        "......oooo......",
    ],
    "sun_arrow": [
        "................",
        "...........oo...",
        "..........oWGo..",
        ".........oWGo...",
        "........oWGo....",
        ".......oWGo.....",
        "......oWGo......",
        ".....oWGo.......",
        "....oWGo........",
        "...oWGo.........",
        "..oWGo..........",
        "..oGo...........",
        ".osfo...........",
        "osso............",
        ".oo.............",
        "................",
    ],
    "wyrmfang": [
        "................",
        "..........oo....",
        ".........oLEo...",
        "........oLEEo...",
        ".......oLEEDo...",
        "......oLEEDo....",
        ".....oLEEDo.....",
        "....oLEEDo......",
        "...ooEEDo.......",
        "..oGGoDo........",
        "..oGgGo.........",
        "...ooGgo........",
        "....oHHo........",
        "....ohHo........",
        ".....oo.........",
        "................",
    ],
    "dunehide_chest": [
        "................",
        "..oooo....oooo..",
        ".oTTTTo..oTTTTo.",
        ".oTttTo..oTttTo.",
        "..oTtTooooTtTo..",
        "..oTTTTTTTTTTo..",
        ".oTTgGGGGGgTTTo.",
        ".oTTgGdddGgTTTo.",
        ".otTtgGGGgTttTo.",
        "..oTTTgggTTTTo..",
        "..otTTTTTTTtto..",
        "..otttTTTtttto..",
        "...otttttttto...",
        "...oddddddddo...",
        "....oddddddo....",
        ".....oooooo.....",
    ],
    "dune_tonic": [
        "................",
        "......occc......",
        "......occo......",
        "......oggo......",
        ".....ooGGoo.....",
        "....oGwwwwGo....",
        "...oGwrrwwGGGo..",
        "...oGwrwrwGGGo..",
        "...oGwwwwwwGGo..",
        "...oGwwrrwwGGo..",
        "...oGGwwwwGGgo..",
        "....oGGGGGGgo...",
        "....oGggggggo...",
        ".....oogggoo....",
        ".......ooo......",
        "................",
    ],
    "sun_shard": [
        "................",
        "...........oo...",
        "..........oYYo..",
        ".........oYWYo..",
        "........oYWWYo..",
        ".......oYWWYo...",
        "......oYWWYOo...",
        ".....oYWWYOo....",
        "....oYWWYOo.....",
        "...oYWWYOo......",
        "...oWYYOo.......",
        "..oWYYOo........",
        "..oYYOo.........",
        "..oOOo..........",
        "..oo............",
        "................",
    ],
    "wyrm_scale": [
        "................",
        "......oooo......",
        ".....oLLEEo.....",
        "....oLLEEDo.....",
        "...oLLEEDDo.....",
        "..oLLEEDDDo.....",
        "..oLEEDDpDo.....",
        ".oLLEEDDpDo.....",
        ".oLEEDDppDo.....",
        "..oEEDDpDo......",
        "..oEDDppDo......",
        "...oDDpDo.......",
        "...oDpDo........",
        "....oDo.........",
        ".....o..........",
        "................",
    ],
    "sun_key": [
        "................",
        "................",
        "....oooo........",
        "...oGYYGo.......",
        "..oGYggGGo......",
        "..oGgoooGgo.....",
        "..oGo..oGgo.....",
        "..oGgo.oGgo.....",
        "...oGo.oGgo.....",
        "...oGgooGgo.....",
        "....oGGGgo......",
        ".....ogggo......",
        "......oGgo......",
        "......oGgo......",
        "......oooo......",
        "................",
    ],
    "frost_mote": [
        "................",
        "......oooo......",
        ".....oCCCCo.....",
        "....oCLCCCDo....",
        "...oCLCLLCDDo...",
        "...oCCLLCCDDo...",
        "..oCCLLCCCDDDo..",
        "..oCLCCCCDDDdo..",
        "..oCCCCDDDDddo..",
        "...oCCDDDDddo...",
        "...oCDDDDdddo...",
        "....oDDDdddo....",
        ".....oDdddo.....",
        "......oooo......",
        "................",
        "................",
    ],
    "frost_key": [
        "................",
        ".....oooooo.....",
        "....oCLCCCCo....",
        "...oCLo..oCCo...",
        "...oCo....oCo...",
        "...oCCo..oCCo...",
        "....oCCDDCCo....",
        ".....oDDDdo.....",
        "......oDdo......",
        "......oDdo......",
        "......oDdo......",
        "......oDdDo.....",
        "......oDdDDo....",
        "......oDdoo.....",
        ".......oo.......",
        "................",
    ],
    "rimecleaver": [
        "................",
        ".......oooo.....",
        "......oLLLLo....",
        ".....oLLEEEEo...",
        "....oLLEDDDEEo..",
        "....oLEDoHHoEo..",
        "...oLEDoHhoo....",
        "...oEEdoHho.....",
        "..oEEdoohHo.....",
        "..oEdo..oHho....",
        ".oEdo...oHho....",
        ".ooo....oHho....",
        "........oGgo....",
        "........oGgo....",
        ".........oo.....",
        "................",
    ],
    "frostguard_legs": [
        "................",
        "....oooooooo....",
        "...oLLLLLLLLo...",
        "...oCCDDDDCCo...",
        "..oCCDDDDDDCCo..",
        "..oCDo....oDCo..",
        "..oCDo....oDCo..",
        "..oCDo....oDCo..",
        "..oCDo....oDCo..",
        "..oCDo....oDCo..",
        "..oCDo....oDCo..",
        "..oCDo....oDCo..",
        "..oBBo....oBBo..",
        ".oBBBbo..oBBBbo.",
        ".oBBbbo..oBBbbo.",
        "..ooo......ooo..",
    ],
    "frostberry": [
        "................",
        "................",
        ".......gg.......",
        "....gGGGGg......",
        "...gGg..gGg.....",
        "....g....g......",
        "..oooo..oooo....",
        ".oBBBBooBBBBo...",
        "oBLLBBooBLLBBo..",
        "oBLBBBBoBLBBBbo.",
        "oBBBBBBoBBBBBbo.",
        "oBBBBBboBBBBbbo.",
        ".oBBBbboBBBbbo..",
        "..oobbo..oobo...",
        "................",
        "................",
    ],
    "frost_lantern": [
        "................",
        "......oooo......",
        ".....oGFFo......",
        "....oGFffFo.....",
        "....ooFffo......",
        "...oooooooooo...",
        "...oFFLLLLFFo...",
        "...oFLCLLCLFo...",
        "...oFLCCCCLFo...",
        "...oFLLCCLLFo...",
        "...oFLCLLCLFo...",
        "...oFFDDDDFFo...",
        "...oFFffffFFo...",
        "...ooFFFFFFoo...",
        "....oooooooo....",
        "................",
    ],
    "heartstone": [
        "................",
        ".....oooooo.....",
        "....oLLLLEEo....",
        "...oLLMLEEEDo...",
        "..oLLMLEEEDDDo..",
        ".oLLMLEEEDDDDDo.",
        ".oLMMLEEEDDDDDo.",
        ".oMLLEEEDDDDDdo.",
        "..oLEEEDDDDDdo..",
        "..oLEEDDDDDDdo..",
        "...oEEDDDDDdo...",
        "....oEDDDDdo....",
        ".....oDDDdo.....",
        "......oDdo......",
        ".......oo.......",
        "................",
    ],
}


def art_from_rows(rows, palette, name="art"):
    if len(rows) != 16:
        raise ValueError("%s: expected 16 rows, got %d" % (name, len(rows)))
    img = blank(16, 16)
    for y, row in enumerate(rows):
        if len(row) != 16:
            raise ValueError("%s: row %d has %d chars (need 16): %r" % (name, y, len(row), row))
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            if ch not in palette:
                raise ValueError("%s: unknown palette char %r" % (name, ch))
            img[y][x] = hexc(palette[ch])
    return img


def coin_art():
    img = blank(16, 16)
    c_out = hexc("#6b4a12")
    c_rim = hexc("#e0a92e")
    c_gold = hexc("#ffd24a")
    c_hi = hexc("#fff0a0")
    c_emb = hexc("#c98f22")
    c_sh = hexc("#b9821f")
    for y in range(16):
        for x in range(16):
            dx = x - 7.5
            dy = y - 7.5
            r = (dx * dx + dy * dy) ** 0.5
            if r <= 7.1:
                if r > 6.15:
                    c = c_out
                elif r > 5.15:
                    c = c_rim
                else:
                    c = c_gold
                put(img, x, y, c)
    for xy in [(4, 4), (5, 3), (6, 3), (3, 5), (3, 6), (4, 3)]:
        put(img, xy[0], xy[1], c_hi)
    # stylised leaf/diamond emblem stamped on the coin
    for xy in [(7, 5), (8, 5), (6, 6), (7, 6), (8, 6), (9, 6), (6, 7), (7, 7),
               (8, 7), (9, 7), (7, 8), (8, 8), (6, 9), (7, 9), (8, 9), (9, 9),
               (7, 10), (8, 10)]:
        put(img, xy[0], xy[1], c_emb)
    for xy in [(10, 11), (9, 12), (8, 12), (11, 10), (12, 9), (11, 11)]:
        put(img, xy[0], xy[1], c_sh)
    return img


def image_to_rows(img):
    return ["".join("%02x%02x%02x%02x" % px for px in row) for row in img]


def item_image(name):
    if name == "emerald_coin":
        return coin_art()
    return art_from_rows(ITEM_ROWS[name], ITEM_PALETTES[name], name)


def pack_icon_image():
    """128x128 pack icon: scaled Orbis sword on a dark navy background."""
    img = blank(128, 128)
    top = hexc("#16283f")
    bot = hexc("#0c1829")
    for y in range(128):
        t = y / 127.0
        col = blend(top, bot, t)
        for x in range(128):
            put(img, x, y, col)
    # subtle vignette frame
    frame = hexc("#2b5470")
    for i in range(3):
        for x in range(128):
            put(img, x, i, frame)
            put(img, x, 127 - i, frame)
        for y in range(128):
            put(img, i, y, frame)
            put(img, 127 - i, y, frame)
    # faint rune ring behind the sword
    ring = hexc("#1f4258")
    cx = cy = 63.5
    for y in range(128):
        for x in range(128):
            dx = x - cx
            dy = y - cy
            r = (dx * dx + dy * dy) ** 0.5
            if 44 <= r <= 46 or 52 <= r <= 53:
                if (x + y) % 2 == 0:
                    put(img, x, y, ring)
    sword = art_from_rows(ITEM_ROWS["orbis_sword"], ITEM_PALETTES["orbis_sword"], "icon")
    for y in range(16):
        for x in range(16):
            px = sword[y][x]
            if px[3] == 0:
                continue
            for yy in range(8):
                for xx in range(8):
                    put(img, x * 8 + xx - 4, y * 8 + yy - 4, px)
    # sparkles
    sp = hexc("#9ff5ea")
    for (x, y) in [(104, 22), (22, 100), (110, 76), (18, 30)]:
        put(img, x, y, sp)
        put(img, x - 1, y, sp)
        put(img, x + 1, y, sp)
        put(img, x, y - 1, sp)
        put(img, x, y + 1, sp)
    return img


def cube_dims(size):
    w, h, d = size
    return (2 * d + 2 * w, d + h)


def layout_cubes(cubes, tex_size=(64, 64), pad=1):
    """Shelf-pack unique cube UV boxes. Returns {share: (u, v)}."""
    uniq = {}
    order = []
    for c in cubes:
        key = c["share"]
        if key not in uniq:
            uniq[key] = cube_dims(c["size"])
            order.append(key)
    order.sort(key=lambda k: (-uniq[k][1], -uniq[k][0], k))
    place = {}
    x = 0
    y = 0
    row_h = 0
    for key in order:
        w, h = uniq[key]
        if w > tex_size[0]:
            raise ValueError("cube %s too wide (%d > %d)" % (key, w, tex_size[0]))
        if x > 0 and x + w > tex_size[0]:
            y += row_h + pad
            x = 0
            row_h = 0
        if y + h > tex_size[1]:
            raise ValueError("texture layout overflow at cube %s" % key)
        place[key] = (x, y)
        x += w + pad
        row_h = max(row_h, h)
    return place


def paint_cube(img, u, v, size, paint, rng):
    w, h, d = size
    base = hexc(paint["base"])
    faces = {
        "top": (u + d, v, w, d, 1.12),
        "bottom": (u + d + w, v, w, d, 0.78),
        "side_a": (u, v + d, d, h, 0.92),
        "front": (u + d, v + d, w, h, 1.0),
        "side_b": (u + d + w, v + d, d, h, 0.86),
        "back": (u + d + w + d, v + d, w, h, 0.82),
    }
    pat = paint.get("pattern")
    for name, (rx, ry, rw, rh, f) in faces.items():
        for yy in range(rh):
            for xx in range(rw):
                col = shade(base, f)
                if pat == "leaves":
                    r = rng.random()
                    if r < 0.22:
                        col = shade(base, f * 0.78)
                    elif r < 0.40:
                        col = shade(base, f * 1.16)
                elif pat == "fur":
                    if (yy // 2) % 2 == 1:
                        col = shade(base, f * 0.84)
                elif pat == "metal":
                    if (xx + yy) % 5 == 0:
                        col = shade(base, f * 1.25)
                    elif yy == rh - 1:
                        col = shade(base, f * 0.7)
                elif pat == "rock":
                    r = rng.random()
                    if r < 0.2:
                        col = shade(base, f * 0.82)
                    elif r < 0.35:
                        col = shade(base, f * 1.14)
                put(img, rx + xx, ry + yy, col)

    def band(y0, y1, colr):
        for name in ("front", "back", "side_a", "side_b"):
            rx, ry, rw, rh, f = faces[name]
            for yy in range(max(0, y0), min(rh, y1)):
                for xx in range(rw):
                    put(img, rx + xx, ry + yy, shade(hexc(colr), f))

    for (y0, y1, colr) in paint.get("bands", []):
        band(y0, y1, colr)
    for (y0, y1, colr) in paint.get("stripe", []):
        band(y0, y1, colr)
    if "belt" in paint and paint["belt"]:
        band(h - 3, h, paint["belt"])
        if paint.get("buckle"):
            rx, ry, rw, rh, _f = faces["front"]
            bcol = hexc(paint["buckle"])
            for yy in range(rh - 3, rh - 1):
                for xx in range(rw // 2 - 1, rw // 2 + 1):
                    put(img, rx + xx, ry + yy, bcol)
    if paint.get("hat_band"):
        y0, y1, colr = paint["hat_band"]
        band(y0, y1, colr)
    if paint.get("front_fill"):
        rx, ry, rw, rh, _f = faces["front"]
        rect(img, rx, ry, rw, rh, hexc(paint["front_fill"]))
    if paint.get("face"):
        fc = paint["face"]
        rx, ry, rw, rh, _f = faces["front"]
        er = max(1, rh // 3)
        ew = fc.get("eye_w", 1)
        if ew >= 2:
            x1 = max(1, rw // 4 - 1)
            x2 = rw - 1 - x1 - (ew - 1)
        else:
            x1 = max(1, rw // 4)
            x2 = rw - 1 - x1
        eye = hexc(fc["eye"])
        for ex in (x1, x2):
            for k in range(ew):
                put(img, rx + ex + k, ry + er, eye)
            if fc.get("brow"):
                for k in range(ew):
                    put(img, rx + ex + k, ry + er - 1, shade(base, 0.55))
        mouth = hexc(fc.get("mouth", "#2c1f14"))
        for xx in range(max(0, rw // 2 - 1), min(rw, rw // 2 + 1)):
            put(img, rx + xx, ry + rh - 2, mouth)


def paint_entity_texture(spec):
    size = spec.get("tex_size", 64)
    if spec.get("invisible"):
        return blank(size, size)
    img = blank(size, size)
    layout = layout_cubes(spec["cubes"], (size, size))
    rng = random.Random(spec["id"])
    for c in spec["cubes"]:
        if c.get("nopaint"):
            continue
        u, v = layout[c["share"]]
        paint_cube(img, u, v, c["size"], c["paint"], rng)
    return img


def geometry_json(spec):
    size = spec.get("tex_size", 64)
    layout = layout_cubes(spec["cubes"], (size, size))
    bones = {}
    for name in spec["bones"]:
        bones[name] = {"name": name, "pivot": spec["pivots"][name]}
    for c in spec["cubes"]:
        b = bones[c["bone"]]
        b.setdefault("cubes", []).append({
            "origin": list(c["origin"]),
            "size": list(c["size"]),
            "uv": list(layout[c["share"]]),
        })
    ident = "geometry.orbis." + spec["id"].split(":")[1]
    if spec.get("invisible"):
        vb = [0.5, 0.5, 0.5, [0, 0.0, 0]]
        vw, vh = 0.5, 0.5
    elif "bounds" in spec:
        bnd = spec["bounds"]
        vb = [bnd[0], bnd[1], bnd[0], [0, bnd[2], 0]]
        vw, vh = bnd[0], bnd[1]
    elif spec["id"] == "orbis:wild_beast":
        vw, vh = 1.6, 1.4
        vb = [1.2, 1.2, 1.2, [0, 0.7, 0]]
    else:
        vw, vh = 1.5, 2.2
        vb = [1.0, 2.0, 1.0, [0, 1.0, 0]]
    return {
        "format_version": "1.12.0",
        "minecraft:geometry": [{
            "description": {
                "identifier": ident,
                "texture_width": size,
                "texture_height": size,
                "visible_bounds_width": vb[0],
                "visible_bounds_height": vb[1],
                "visible_bounds_offset": vb[3],
            },
            "bones": list(bones.values()),
        }],
    }
