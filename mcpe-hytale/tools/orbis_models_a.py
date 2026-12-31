"""Orbis Grove - entity model specs part A (zone 1 + zone 2) for orbis_art.py.

All models are original code-built boxes; orbis_art.py paints them into textures
and packs their UVs into geometry JSON.
"""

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


def _base_specs():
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

    # ---- Grove Rabbit (passive wildlife, drops Cottontail Pelt + coins) ----
    q_bones = ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br"]
    q_pivots = {"body": [0, 4, 0], "head": [0, 4, -3], "leg_fl": [1, 2, -2],
                "leg_fr": [-2, 2, -2], "leg_bl": [1, 2, 3], "leg_br": [-2, 2, 3]}
    cubes = [
        {"bone": "body", "origin": [-3, 2, -3], "size": [5, 4, 6], "share": "body",
         "paint": {"base": "#b08a5e", "pattern": "fur"}},
        {"bone": "head", "origin": [-2, 3, -6], "size": [4, 3, 3], "share": "head",
         "paint": {"base": "#c79a6c", "pattern": "fur",
                   "face": {"eye": "#2a1c12", "eye_w": 1, "mouth": "#5a3a22"}}},
        {"bone": "head", "origin": [1, 6, -5], "size": [1, 3, 1], "share": "ear",
         "paint": {"base": "#c79a6c"}},
        {"bone": "head", "origin": [-2, 6, -5], "size": [1, 3, 1], "share": "ear",
         "paint": {"base": "#c79a6c"}},
        {"bone": "leg_fl", "origin": [0, 0, -3], "size": [2, 2, 2], "share": "leg",
         "paint": {"base": "#8a6a48", "pattern": "fur"}},
        {"bone": "leg_fr", "origin": [-3, 0, -3], "size": [2, 2, 2], "share": "leg",
         "paint": {"base": "#8a6a48", "pattern": "fur"}},
        {"bone": "leg_bl", "origin": [0, 0, 2], "size": [2, 2, 2], "share": "leg",
         "paint": {"base": "#8a6a48", "pattern": "fur"}},
        {"bone": "leg_br", "origin": [-3, 0, 2], "size": [2, 2, 2], "share": "leg",
         "paint": {"base": "#8a6a48", "pattern": "fur"}},
        {"bone": "body", "origin": [-1, 3, 3], "size": [2, 2, 1], "share": "tail",
         "paint": {"base": "#e8d2b0"}},
    ]
    specs["grove_rabbit"] = {"id": "orbis:grove_rabbit", "cubes": cubes, "bones": q_bones,
                             "pivots": q_pivots, "bounds": (0.9, 0.9, 0.4)}

    # ---- Meadow Fowl (passive wildlife, drops Grove Plume, Speckled Egg, coins) ----
    f_bones = ["body", "head", "leg_left", "leg_right"]
    f_pivots = {"body": [0, 5, 0], "head": [0, 8, -2], "leg_left": [1, 3, 0], "leg_right": [-1, 3, 0]}
    cubes = [
        {"bone": "body", "origin": [-2, 3, -3], "size": [4, 4, 5], "share": "body",
         "paint": {"base": "#d9c9a0", "pattern": "fur"}},
        {"bone": "body", "origin": [2, 4, -2], "size": [1, 3, 3], "share": "wing",
         "paint": {"base": "#b9a678", "pattern": "fur"}},
        {"bone": "body", "origin": [-3, 4, -2], "size": [1, 3, 3], "share": "wing",
         "paint": {"base": "#b9a678", "pattern": "fur"}},
        {"bone": "body", "origin": [-1, 6, 2], "size": [2, 2, 1], "share": "tail",
         "paint": {"base": "#a8895a"}},
        {"bone": "head", "origin": [-1, 7, -4], "size": [3, 3, 3], "share": "head",
         "paint": {"base": "#e6d8b4", "pattern": "fur",
                   "face": {"eye": "#2a1c12", "eye_w": 1, "mouth": "#d98a2a"}}},
        {"bone": "head", "origin": [-1, 10, -3], "size": [2, 1, 2], "share": "comb",
         "paint": {"base": "#c9432f"}},
        {"bone": "head", "origin": [-1, 8, -5], "size": [2, 1, 1], "share": "beak",
         "paint": {"base": "#e59a2f"}},
        {"bone": "leg_left", "origin": [1, 0, -1], "size": [1, 3, 1], "share": "leg",
         "paint": {"base": "#d98a2a"}},
        {"bone": "leg_right", "origin": [-2, 0, -1], "size": [1, 3, 1], "share": "leg",
         "paint": {"base": "#d98a2a"}},
    ]
    specs["meadow_fowl"] = {"id": "orbis:meadow_fowl", "cubes": cubes, "bones": f_bones,
                            "pivots": f_pivots, "bounds": (0.8, 1.0, 0.45)}

    # ---- Sunscale Skink (passive wildlife, drops coins + Cottontail Pelt) ----
    s_bones = ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br", "tail"]
    s_pivots = {"body": [0, 2, 0], "head": [0, 2, -4], "leg_fl": [1, 1, -3],
                "leg_fr": [-1, 1, -3], "leg_bl": [1, 1, 2], "leg_br": [-1, 1, 2],
                "tail": [0, 2, 3]}
    cubes = [
        {"bone": "body", "origin": [-2, 1, -4], "size": [4, 3, 7], "share": "body",
         "paint": {"base": "#d09a3a", "pattern": "rock", "bands": [(0, 1, "#8a5a1c")]}},
        {"bone": "head", "origin": [-2, 1, -7], "size": [4, 3, 3], "share": "head",
         "paint": {"base": "#d9a64a", "pattern": "rock",
                   "face": {"eye": "#1c2a12", "eye_w": 1, "mouth": "#6b3a1c"}}},
        {"bone": "head", "origin": [-1, 4, -6], "size": [2, 1, 2], "share": "crest",
         "paint": {"base": "#e2603a"}},
        {"bone": "leg_fl", "origin": [1, 0, -4], "size": [2, 1, 1], "share": "leg",
         "paint": {"base": "#b07a2a"}},
        {"bone": "leg_fr", "origin": [-3, 0, -4], "size": [2, 1, 1], "share": "leg",
         "paint": {"base": "#b07a2a"}},
        {"bone": "leg_bl", "origin": [1, 0, 1], "size": [2, 1, 1], "share": "leg",
         "paint": {"base": "#b07a2a"}},
        {"bone": "leg_br", "origin": [-3, 0, 1], "size": [2, 1, 1], "share": "leg",
         "paint": {"base": "#b07a2a"}},
        {"bone": "tail", "origin": [-1, 1, 3], "size": [2, 2, 4], "share": "tail",
         "paint": {"base": "#c98a2e", "pattern": "rock"}},
    ]
    specs["sunscale_skink"] = {"id": "orbis:sunscale_skink", "cubes": cubes, "bones": s_bones,
                               "pivots": s_pivots, "bounds": (1.0, 0.7, 0.3)}

    # ---- Grove Core marker (invisible) ----
    cubes = [
        {"bone": "root", "origin": [0, 0, 0], "size": [2, 2, 2], "share": "core",
         "paint": {"base": "#000000"}, "nopaint": True},
    ]
    specs["core"] = {"id": "orbis:core", "cubes": cubes, "bones": ["root"],
                     "pivots": {"root": [0, 0, 0]}, "tex_size": 16, "invisible": True}

    # ---- v1.2 Howling Sands: 3 desert NPCs ----
    # Sands Wayfinder (grove gate guide, desert explorer with wide-brim hat)
    p = {"skin": "#b9764a", "eye": "#2b1c12", "mouth": "#4a2a18", "tunic": "#c9a45c",
         "belt": "#2f6f8f", "buckle": "#f0d070", "stripe": [(1, 3, "#2f6f8f")],
         "sleeve": "#b8893f", "hand": "#b9764a", "pants": "#7a5a34", "boots": "#3a2a1a"}
    cubes = humanoid_cubes(p) + [
        acc("hat", "head", [-5, 31.5, -5], [10, 1, 10], {"base": "#d9b46a"}),
        acc("hat", "head", [-2.5, 32.5, -2.5], [5, 2, 5], {"base": "#b8893f", "pattern": "fur"}),
        acc("sash", "body", [4, 15, -2], [2, 5, 5], {"base": "#2f6f8f"}),
    ]
    specs["sands_wayfinder"] = {"id": "orbis:sands_wayfinder", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # Sandsage Nara (zone-2 quest giver: teal robe, gold trim, white headwrap)
    p = {"skin": "#d09a6a", "eye": "#1f6a6a", "mouth": "#5a3a22", "tunic": "#1f8a8a",
         "belt": "#e0b84a", "buckle": "#fff0a0", "stripe": [(2, 4, "#e0b84a")],
         "sleeve": "#26a0a0", "hand": "#d09a6a", "pants": "#14606a", "boots": "#8a5a2b",
         "hat_band": (0, 2, "#f2ead4")}
    cubes = humanoid_cubes(p) + [
        acc("wrap", "head", [-4, 32, -4], [8, 2, 8], {"base": "#f2ead4", "pattern": "fur"}),
        acc("wrap", "head", [-2, 34, -2], [4, 2, 4], {"base": "#e0b84a"}),
        acc("robe", "body", [-4.5, 0.5, -2.5], [9, 12, 5], {"base": "#1f8a8a", "bands": [(9, 12, "#e0b84a")]}),
    ]
    specs["sandsage_nara"] = {"id": "orbis:sandsage_nara", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # Dune Trader Hakim (zone-2 trader: orange vest, red turban, trade pack)
    p = {"skin": "#9a6a44", "eye": "#2a1a10", "mouth": "#3a2416", "tunic": "#d97a2a",
         "belt": "#3a2a1a", "buckle": "#ffd24a", "stripe": [(2, 4, "#f2d27a")],
         "sleeve": "#e8d8c0", "hand": "#9a6a44", "pants": "#8a5a2c", "boots": "#3a2a1a",
         "brow": True}
    cubes = humanoid_cubes(p) + [
        acc("turban", "head", [-4, 32, -4], [8, 2, 8], {"base": "#b8402c", "pattern": "fur"}),
        acc("turban", "head", [-2, 34, -2], [4, 2, 4], {"base": "#e0b84a"}),
        acc("pack", "body", [-3, 13, 2], [6, 7, 3], {"base": "#7a5a2c", "bands": [(0, 2, "#2f8a8a")]}),
    ]
    specs["dune_trader"] = {"id": "orbis:dune_trader", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Sand Skitter (fast ranged desert skitter: low body, stinger tail) ----
    sk_bones = ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br", "tail"]
    sk_pivots = {"body": [0, 4, 0], "head": [0, 4, -5], "leg_fl": [2, 2, -4],
                 "leg_fr": [-2, 2, -4], "leg_bl": [2, 2, 3], "leg_br": [-2, 2, 3],
                 "tail": [0, 5, 4]}
    cubes = [
        {"bone": "body", "origin": [-3, 2, -5], "size": [6, 4, 8], "share": "body",
         "paint": {"base": "#d9a44a", "pattern": "rock", "bands": [(0, 1, "#8a5a1c")]}},
        {"bone": "head", "origin": [-2.5, 2, -9], "size": [5, 4, 4], "share": "head",
         "paint": {"base": "#e0b05a", "pattern": "rock",
                   "face": {"eye": "#ff3a2a", "eye_w": 1, "mouth": "#5a2a12"}}},
        {"bone": "head", "origin": [-1.5, 6, -8], "size": [3, 1, 2], "share": "crest",
         "paint": {"base": "#e2603a"}},
        {"bone": "leg_fl", "origin": [2, 0, -5], "size": [2, 2, 2], "share": "leg",
         "paint": {"base": "#a86a2c"}},
        {"bone": "leg_fr", "origin": [-4, 0, -5], "size": [2, 2, 2], "share": "leg",
         "paint": {"base": "#a86a2c"}},
        {"bone": "leg_bl", "origin": [2, 0, 2], "size": [2, 2, 2], "share": "leg",
         "paint": {"base": "#a86a2c"}},
        {"bone": "leg_br", "origin": [-4, 0, 2], "size": [2, 2, 2], "share": "leg",
         "paint": {"base": "#a86a2c"}},
        {"bone": "tail", "origin": [-1, 5, 3], "size": [2, 2, 5], "share": "tail",
         "paint": {"base": "#c98a2e", "pattern": "rock"}},
        {"bone": "tail", "origin": [-1, 7, 7], "size": [2, 3, 2], "share": "stinger",
         "paint": {"base": "#b8402c"}},
    ]
    specs["sand_skitter"] = {"id": "orbis:sand_skitter", "cubes": cubes, "bones": sk_bones,
                             "pivots": sk_pivots, "bounds": (0.9, 0.9, 0.35)}

    # ---- Dune Brute (heavy armored desert brute) ----
    p = {"skin": "#c68a4e", "eye": "#ffb03a", "eye_w": 2, "mouth": "#3a2210", "tunic": "#b8893f",
         "belt": "#3a2a1a", "buckle": "#7fe0d0", "stripe": [(0, 3, "#d9c08a")],
         "sleeve": "#c9a45c", "hand": "#c68a4e", "pants": "#8a6a3a", "boots": "#3a2a1a",
         "brow": True}
    cubes = humanoid_cubes(p) + _tusks(y=24, sh="tusk", h=3, color="#f2ead4") + [
        acc("pauldron", "body", [4, 20, -3], [5, 4, 6], {"base": "#d9c08a", "pattern": "metal"}),
        acc("pauldron", "body", [-9, 20, -3], [5, 4, 6], {"base": "#d9c08a", "pattern": "metal"}),
        acc("crest", "head", [-1.5, 31, -7], [3, 3, 6], {"base": "#7fe0d0", "pattern": "metal"}),
    ]
    specs["dune_brute"] = {"id": "orbis:dune_brute", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Dune Nomad (neutral tradeable desert nomad) ----
    p = {"skin": "#8a5a38", "eye": "#2a1a10", "mouth": "#3a2216", "tunic": "#6a4a8a",
         "belt": "#d9a44a", "buckle": "#f0d070", "stripe": [(1, 4, "#e8d8b0")],
         "sleeve": "#7a5a9a", "hand": "#8a5a38", "pants": "#5a4028", "boots": "#2f2016"}
    cubes = humanoid_cubes(p) + [
        acc("turban", "head", [-4, 32, -4], [8, 2, 8], {"base": "#e8d8b0", "pattern": "fur"}),
        acc("turban", "head", [-2, 34, -2], [4, 1, 4], {"base": "#d9a44a"}),
        acc("scarf", "body", [-3, 20, -2.5], [6, 2, 5], {"base": "#d9a44a", "pattern": "fur"}),
    ]
    specs["dune_nomad"] = {"id": "orbis:dune_nomad", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- The Dune Wyrm (zone-2 boss: armored sand wyrm with horns and back spikes) ----
    w_bones = ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br", "tail"]
    w_pivots = {"body": [0, 10, 0], "head": [0, 11, -10], "leg_fl": [3, 6, -4],
                "leg_fr": [-3, 6, -4], "leg_bl": [3, 6, 6], "leg_br": [-3, 6, 6],
                "tail": [0, 9, 6]}
    wyrm_paint = {"base": "#cfa85e", "pattern": "rock", "bands": [(1, 3, "#8a6a2c")]}
    cubes = [
        {"bone": "body", "origin": [-5, 6, -8], "size": [10, 8, 14], "share": "body",
         "paint": {"base": "#cfa85e", "pattern": "rock", "bands": [(5, 7, "#8a6a2c")]}},
        {"bone": "head", "origin": [-4, 8, -14], "size": [8, 7, 7], "share": "head",
         "paint": {"base": "#d9b46a", "pattern": "rock",
                   "face": {"eye": "#ffd23f", "eye_w": 2, "mouth": "#4a2a12", "brow": True}}},
        {"bone": "head", "origin": [-3, 15, -12], "size": [2, 4, 2], "share": "horn",
         "paint": {"base": "#f2ead4"}},
        {"bone": "head", "origin": [1, 15, -12], "size": [2, 4, 2], "share": "horn",
         "paint": {"base": "#f2ead4"}},
        {"bone": "body", "origin": [-2.5, 10, -9], "size": [5, 5, 5], "share": "neck",
         "paint": {"base": "#b8893f", "pattern": "rock"}},
        {"bone": "body", "origin": [-1, 14, -4], "size": [2, 3, 2], "share": "spike",
         "paint": {"base": "#b8402c"}},
        {"bone": "body", "origin": [-1, 14, 0], "size": [2, 3, 2], "share": "spike",
         "paint": {"base": "#b8402c"}},
        {"bone": "body", "origin": [-1, 14, 4], "size": [2, 3, 2], "share": "spike",
         "paint": {"base": "#b8402c"}},
        {"bone": "tail", "origin": [-2.5, 7, 6], "size": [5, 5, 10], "share": "tail",
         "paint": {"base": "#c9a45c", "pattern": "rock"}},
        {"bone": "leg_fl", "origin": [1, 0, -6], "size": [4, 5, 4], "share": "leg",
         "paint": {"base": "#a87e3c", "pattern": "rock", "bands": [(3, 5, "#f2ead4")]}},
        {"bone": "leg_fr", "origin": [-5, 0, -6], "size": [4, 5, 4], "share": "leg",
         "paint": {"base": "#a87e3c", "pattern": "rock", "bands": [(3, 5, "#f2ead4")]}},
        {"bone": "leg_bl", "origin": [1, 0, 4], "size": [4, 5, 4], "share": "leg",
         "paint": {"base": "#a87e3c", "pattern": "rock", "bands": [(3, 5, "#f2ead4")]}},
        {"bone": "leg_br", "origin": [-5, 0, 4], "size": [4, 5, 4], "share": "leg",
         "paint": {"base": "#a87e3c", "pattern": "rock", "bands": [(3, 5, "#f2ead4")]}},
    ]
    specs["sand_wyrm"] = {"id": "orbis:sand_wyrm", "cubes": cubes, "bones": w_bones,
                          "pivots": w_pivots, "bounds": (2.2, 1.8, 0.9)}
    return specs


def build_entity_specs():
    """Full spec table: part A (zone 1/2) plus the v1.3 zone-3 and dungeon entities."""
    from orbis_models_b import _add_v13
    specs = _base_specs()
    _add_v13(specs)
    return specs
