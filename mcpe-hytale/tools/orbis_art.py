"""Orbis Grove - original pixel art + entity texture/geometry helpers.

Pure Python standard library only (no PIL). All art in this module is original
code-generated pixel art in the style of the Orbis Grove concept thumbnails.
"""
import os
import random
import struct
import zlib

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


# ---------------------------------------------------------------------------
# Entity geometry + texture specification helpers
# ---------------------------------------------------------------------------

def R(h):
    return hexc(h)


HUM_BONES = ["body", "head", "arm_left", "arm_right", "leg_left", "leg_right"]
HUM_PIVOTS = {
    "body": [0, 12, 0],
    "head": [0, 24, 0],
    "arm_left": [6, 22, 0],
    "arm_right": [-6, 22, 0],
    "leg_left": [2, 12, 0],
    "leg_right": [-2, 12, 0],
}


def humanoid_cubes(p):
    """Build the base humanoid cubes for a palette dict p."""
    eye_w = p.get("eye_w", 1)
    face = {"eye": p["eye"], "eye_w": eye_w, "mouth": p.get("mouth", "#2c1f14")}
    if p.get("brow"):
        face["brow"] = True
    body_paint = {"base": p["tunic"], "belt": p["belt"], "buckle": p.get("buckle", "#e0b84a")}
    if p.get("stripe"):
        body_paint["stripe"] = p["stripe"]
    if p.get("pattern"):
        body_paint["pattern"] = p["pattern"]
    head_paint = {"base": p["skin"], "face": face}
    if p.get("hat_band"):
        head_paint["hat_band"] = p["hat_band"]
    return [
        {"bone": "body", "origin": [-4, 12, -2], "size": [8, 12, 4], "share": "body", "paint": body_paint},
        {"bone": "head", "origin": [-4, 24, -4], "size": [8, 8, 8], "share": "head", "paint": head_paint},
        {"bone": "arm_left", "origin": [4, 12, -2], "size": [4, 12, 4], "share": "arm",
         "paint": {"base": p["sleeve"], "bands": [(9, 12, p["hand"])]}},
        {"bone": "arm_right", "origin": [-8, 12, -2], "size": [4, 12, 4], "share": "arm",
         "paint": {"base": p["sleeve"], "bands": [(9, 12, p["hand"])]}},
        {"bone": "leg_left", "origin": [0, 0, -2], "size": [4, 12, 4], "share": "leg",
         "paint": {"base": p["pants"], "bands": [(9, 12, p["boots"])]}},
        {"bone": "leg_right", "origin": [-4, 0, -2], "size": [4, 12, 4], "share": "leg",
         "paint": {"base": p["pants"], "bands": [(9, 12, p["boots"])]}},
    ]


def acc(share, bone, origin, size, paint):
    return {"bone": bone, "origin": origin, "size": size, "share": share, "paint": paint}


def _tusks(y=25, sh="tusk", h=2, color="#efe7d0"):
    return [
        acc(sh, "head", [-2.5, y, -5], [1, h, 1], {"base": color}),
        acc(sh, "head", [1.5, y, -5], [1, h, 1], {"base": color}),
    ]


def build_entity_specs():
    specs = {}

    # ---- Elder Kweebec (quest giver) ----
    p = {"skin": "#d6a06a", "eye": "#fff2b0", "mouth": "#5a3a22", "tunic": "#2f7d4f",
         "belt": "#5a3a1c", "buckle": "#f0c85a", "stripe": [(2, 4, "#d9b44a")],
         "sleeve": "#368a58", "hand": "#d6a06a", "pants": "#3b5a3a", "boots": "#5a3a1c",
         "hat_band": (0, 2, "#2f7d4f")}
    cubes = humanoid_cubes(p) + [
        acc("hat", "head", [-3.5, 31, -3.5], [7, 2, 7], {"base": "#3fae5a", "pattern": "leaves"}),
    ]
    specs["elder"] = {"id": "orbis:elder", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Trork Deserter (shop) ----
    p = {"skin": "#7c9a4c", "eye": "#ffd23f", "mouth": "#2c3318", "tunic": "#7a4a22",
         "belt": "#2f2a1c", "buckle": "#c9a43a", "stripe": [(1, 4, "#2f9a8f")],
         "sleeve": "#8a5a2c", "hand": "#7c9a4c", "pants": "#4a3a2a", "boots": "#2f241a",
         "brow": True}
    cubes = humanoid_cubes(p) + _tusks() + [
        acc("pack", "body", [-2.5, 14, 2], [5, 6, 3], {"base": "#6b4a2a", "pattern": "fur",
                                                       "bands": [(0, 2, "#a33b2f")]}),
    ]
    specs["trork_deserter"] = {"id": "orbis:trork_deserter", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Kweebec Scout ----
    p = {"skin": "#cf9a66", "eye": "#25321f", "mouth": "#5a3a22", "tunic": "#5fb56b",
         "belt": "#6b4a22", "buckle": "#e0c060", "stripe": [(2, 4, "#d9e8a0")],
         "sleeve": "#57a862", "hand": "#cf9a66", "pants": "#4d6b3a", "boots": "#5a3a1c"}
    cubes = humanoid_cubes(p) + [
        acc("cap", "head", [-3, 31, -3], [6, 2, 6], {"base": "#3f9a55", "pattern": "leaves"}),
    ]
    specs["kweebec_scout"] = {"id": "orbis:kweebec_scout", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Trork Scout (fast melee) ----
    p = {"skin": "#86a04e", "eye": "#ff4d3a", "mouth": "#2c3318", "tunic": "#6b5a2a",
         "belt": "#8a3a2a", "buckle": "#d8c070", "stripe": [(1, 3, "#8a3a2a")],
         "sleeve": "#7a6632", "hand": "#86a04e", "pants": "#3f3a2a", "boots": "#2a2018",
         "brow": True}
    cubes = humanoid_cubes(p) + _tusks() + [
        acc("knot", "head", [-1, 32, -1], [2, 2, 2], {"base": "#2a1c14", "pattern": "fur"}),
    ]
    specs["trork_scout"] = {"id": "orbis:trork_scout", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Trork Brute (tank) ----
    p = {"skin": "#5f7a3c", "eye": "#ff5a2a", "eye_w": 2, "mouth": "#20260f", "tunic": "#5a3a22",
         "belt": "#2a2018", "buckle": "#b8912f", "stripe": [(0, 3, "#4a4a52")],
         "sleeve": "#6b4a2a", "hand": "#5f7a3c", "pants": "#3a2f22", "boots": "#241c14",
         "brow": True}
    cubes = humanoid_cubes(p) + _tusks(y=24, sh="tusk", h=3, color="#f2ead4") + [
        acc("pauldron", "body", [4, 20, -3], [5, 4, 6], {"base": "#4a4a52", "pattern": "metal"}),
        acc("pauldron", "body", [-9, 20, -3], [5, 4, 6], {"base": "#4a4a52", "pattern": "metal"}),
    ]
    specs["trork_brute"] = {"id": "orbis:trork_brute", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Kweebec Guard (neutral ally-ish) ----
    p = {"skin": "#c98f5c", "eye": "#ffd766", "mouth": "#4a2f1c", "tunic": "#3f8f55",
         "belt": "#7a5a2a", "buckle": "#f0c85a", "stripe": [(2, 4, "#d9b44a")],
         "sleeve": "#4a9a5e", "hand": "#c98f5c", "pants": "#3a5a3a", "boots": "#5a3a1c"}
    cubes = humanoid_cubes(p) + [
        acc("mantle", "body", [4, 19.5, -2.5], [4, 3, 5], {"base": "#4fae62", "pattern": "leaves"}),
        acc("mantle", "body", [-8, 19.5, -2.5], [4, 3, 5], {"base": "#4fae62", "pattern": "leaves"}),
        acc("crown", "head", [-2, 31, -2], [4, 2, 4], {"base": "#3f9a55", "pattern": "leaves"}),
    ]
    specs["kweebec_guard"] = {"id": "orbis:kweebec_guard", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Varthen, Grove Warden (boss) ----
    p = {"skin": "#5a6a3a", "eye": "#9dff5a", "eye_w": 2, "mouth": "#1c2210", "tunic": "#3a3a44",
         "belt": "#2a2a30", "buckle": "#7dffc0", "stripe": [(1, 4, "#4f7a4a")],
         "sleeve": "#3f3f4a", "hand": "#5a6a3a", "pants": "#2f2f38", "boots": "#1c1c22",
         "pattern": "rock", "brow": True}
    cubes = humanoid_cubes(p) + _tusks(y=24, sh="tusk", h=3, color="#e6e0c8") + [
        acc("pauldron", "body", [4, 20, -3], [5, 4, 6], {"base": "#46524a", "pattern": "rock"}),
        acc("pauldron", "body", [-9, 20, -3], [5, 4, 6], {"base": "#46524a", "pattern": "rock"}),
        acc("antler", "head", [-3, 32, -1], [1, 5, 1], {"base": "#d8d2b8"}),
        acc("antler", "head", [2, 32, -1], [1, 5, 1], {"base": "#d8d2b8"}),
        acc("core", "body", [-1, 18, -2.5], [2, 2, 1], {"base": "#16302a", "front_fill": "#8dffc0"}),
    ]
    specs["varthen"] = {"id": "orbis:varthen", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Wild Beast (quadruped) ----
    beast_bones = ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br"]
    beast_pivots = {"body": [0, 10, 0], "head": [0, 10, -6], "leg_fl": [2.5, 6, -3.5],
                    "leg_fr": [-2.5, 6, -3.5], "leg_bl": [2.5, 6, 4.5], "leg_br": [-2.5, 6, 4.5]}
    leg_paint = {"base": "#4a3a2a", "pattern": "fur", "bands": [(5, 6, "#2a2018")]}
    cubes = [
        {"bone": "body", "origin": [-4, 6, -6], "size": [8, 8, 12], "share": "body",
         "paint": {"base": "#5a4632", "pattern": "fur"}},
        {"bone": "head", "origin": [-3.5, 6, -11], "size": [7, 7, 5], "share": "head",
         "paint": {"base": "#6b563c", "pattern": "fur", "brow": True,
                   "face": {"eye": "#ffc23a", "eye_w": 1, "mouth": "#2a1c12", "brow": True}}},
        {"bone": "head", "origin": [-2, 6.5, -13], "size": [4, 3, 2], "share": "snout",
         "paint": {"base": "#8a6f52"}},
        {"bone": "leg_fl", "origin": [1, 0, -5], "size": [3, 6, 3], "share": "leg", "paint": leg_paint},
        {"bone": "leg_fr", "origin": [-4, 0, -5], "size": [3, 6, 3], "share": "leg", "paint": leg_paint},
        {"bone": "leg_bl", "origin": [1, 0, 3], "size": [3, 6, 3], "share": "leg", "paint": leg_paint},
        {"bone": "leg_br", "origin": [-4, 0, 3], "size": [3, 6, 3], "share": "leg", "paint": leg_paint},
        {"bone": "body", "origin": [-1, 9, 6], "size": [2, 2, 4], "share": "tail",
         "paint": {"base": "#4a3a2a", "pattern": "fur"}},
    ]
    specs["wild_beast"] = {"id": "orbis:wild_beast", "cubes": cubes, "bones": beast_bones, "pivots": beast_pivots}

    # ---- Grove Core marker (invisible) ----
    cubes = [
        {"bone": "root", "origin": [0, 0, 0], "size": [2, 2, 2], "share": "core",
         "paint": {"base": "#000000"}, "nopaint": True},
    ]
    specs["core"] = {"id": "orbis:core", "cubes": cubes, "bones": ["root"],
                     "pivots": {"root": [0, 0, 0]}, "tex_size": 16, "invisible": True}
    return specs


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
