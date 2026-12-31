"""Orbis Grove - entity model specs part B: v1.3 Frostvault (Borea NPCs, Frost Leaper, Ice Warden, Snow Strider)."""
from orbis_models_a import humanoid_cubes, acc, HUM_BONES, HUM_PIVOTS, _tusks  # noqa: F401


def _add_v13(specs):
    """Add the v1.3 entity specs to the table built by orbis_models_a._base_specs()."""
    # ---- v1.3 Frostvault: 2 Borea NPCs ----
    # Frostsage Yrsa (zone-3 quest giver: white-blue robe, ice circlet)
    p = {"skin": "#e0c0a0", "eye": "#2a5a8a", "mouth": "#6a4a3a", "tunic": "#3a6aa8",
         "belt": "#d8e8f4", "buckle": "#8fd8ff", "stripe": [(2, 4, "#d8e8f4")],
         "sleeve": "#4a7ab8", "hand": "#e0c0a0", "pants": "#2a4a7a", "boots": "#e8eef4",
         "hat_band": (0, 2, "#f2f8ff")}
    cubes = humanoid_cubes(p) + [
        acc("circlet", "head", [-3.5, 31, -3.5], [7, 1, 7], {"base": "#bfe8ff", "pattern": "metal"}),
        acc("gem", "head", [-1, 32, -3.5], [2, 2, 1], {"base": "#5ab8ff", "front_fill": "#d8f4ff"}),
        acc("robe", "body", [-4.5, 0.5, -2.5], [9, 12, 5], {"base": "#3a6aa8", "bands": [(9, 12, "#d8e8f4")]}),
    ]
    specs["frostsage_yrsa"] = {"id": "orbis:frostsage_yrsa", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # Frost Trader Skadi (zone-3 trader: fur hood, blue vest, trade pack)
    p = {"skin": "#c9a07a", "eye": "#2a3a5a", "mouth": "#4a3226", "tunic": "#2f5a8a",
         "belt": "#5a3a1c", "buckle": "#cfe8f8", "stripe": [(1, 4, "#e8f0f8")],
         "sleeve": "#e8e0d0", "hand": "#c9a07a", "pants": "#4a3a2a", "boots": "#2f241a",
         "brow": True}
    cubes = humanoid_cubes(p) + [
        acc("hood", "head", [-4, 31.5, -4], [8, 3, 8], {"base": "#e8e0d0", "pattern": "fur"}),
        acc("hood", "head", [-2, 33.5, -2], [4, 2, 4], {"base": "#c9c0b0", "pattern": "fur"}),
        acc("pack", "body", [-3, 13, 2], [6, 7, 3], {"base": "#6a4a2a", "bands": [(0, 2, "#2f5a8a")]}),
    ]
    specs["frost_trader"] = {"id": "orbis:frost_trader", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Frost Leaper (fast leaping frost mob: ice-blue quadruped with long hind legs) ----
    l_bones = ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br", "tail"]
    l_pivots = {"body": [0, 7, 0], "head": [0, 9, -7], "leg_fl": [2.5, 5, -4],
                "leg_fr": [-2.5, 5, -4], "leg_bl": [2.5, 6, 4], "leg_br": [-2.5, 6, 4],
                "tail": [0, 8, 5]}
    cubes = [
        {"bone": "body", "origin": [-3.5, 5, -6], "size": [7, 6, 11], "share": "body",
         "paint": {"base": "#8fd0e8", "pattern": "fur", "bands": [(0, 1, "#4a9ac8")]}},
        {"bone": "head", "origin": [-3, 6, -11], "size": [6, 5, 5], "share": "head",
         "paint": {"base": "#a8e0f4", "pattern": "fur",
                   "face": {"eye": "#ff4a3a", "eye_w": 2, "mouth": "#2a5a7a", "brow": True}}},
        {"bone": "head", "origin": [-2, 11, -9], "size": [1, 3, 1], "share": "ear",
         "paint": {"base": "#d8f4ff"}},
        {"bone": "head", "origin": [1, 11, -9], "size": [1, 3, 1], "share": "ear",
         "paint": {"base": "#d8f4ff"}},
        {"bone": "head", "origin": [-1, 5, -12], "size": [2, 2, 1], "share": "nose",
         "paint": {"base": "#4a9ac8"}},
        {"bone": "leg_fl", "origin": [1, 0, -5], "size": [2, 5, 2], "share": "leg",
         "paint": {"base": "#6ab8d8", "bands": [(0, 2, "#d8f4ff")]}},
        {"bone": "leg_fr", "origin": [-3, 0, -5], "size": [2, 5, 2], "share": "leg",
         "paint": {"base": "#6ab8d8", "bands": [(0, 2, "#d8f4ff")]}},
        {"bone": "leg_bl", "origin": [1, 0, 3], "size": [3, 7, 3], "share": "leg",
         "paint": {"base": "#6ab8d8", "bands": [(0, 2, "#d8f4ff")]}},
        {"bone": "leg_br", "origin": [-4, 0, 3], "size": [3, 7, 3], "share": "leg",
         "paint": {"base": "#6ab8d8", "bands": [(0, 2, "#d8f4ff")]}},
        {"bone": "tail", "origin": [-1, 8, 5], "size": [2, 2, 5], "share": "tail",
         "paint": {"base": "#bfe8ff", "pattern": "fur"}},
    ]
    specs["frost_leaper"] = {"id": "orbis:frost_leaper", "cubes": cubes, "bones": l_bones,
                             "pivots": l_pivots, "bounds": (1.1, 1.0, 0.4)}

    # ---- Ice Warden (heavy shielded brute: rime armor, tower shield, crest helm) ----
    p = {"skin": "#7ab8d8", "eye": "#ff5a2a", "eye_w": 2, "mouth": "#1c3a52", "tunic": "#4a7aa8",
         "belt": "#2a3a4a", "buckle": "#bfe8ff", "stripe": [(0, 3, "#bfe8ff")],
         "sleeve": "#d8e8f4", "hand": "#7ab8d8", "pants": "#3a5a7a", "boots": "#22303c",
         "pattern": "metal", "brow": True}
    cubes = humanoid_cubes(p) + _tusks(y=24, sh="tusk", h=3, color="#e8f4ff") + [
        acc("pauldron", "body", [4, 20, -3], [5, 4, 6], {"base": "#bfe8ff", "pattern": "metal"}),
        acc("pauldron", "body", [-9, 20, -3], [5, 4, 6], {"base": "#bfe8ff", "pattern": "metal"}),
        acc("helm", "head", [-3.5, 31, -3.5], [7, 2, 7], {"base": "#d8e8f4", "pattern": "metal"}),
        acc("crest", "head", [-1, 33, -5], [2, 4, 7], {"base": "#5ab8ff", "pattern": "metal"}),
        acc("shield", "arm_right", [-10, 8, -5], [3, 14, 10], {"base": "#8fd0e8", "pattern": "rock",
                                                               "bands": [(0, 2, "#d8f4ff")]}),
    ]
    specs["ice_warden"] = {"id": "orbis:ice_warden", "cubes": cubes, "bones": HUM_BONES, "pivots": HUM_PIVOTS}

    # ---- Snow Strider (neutral ice creature, bartered with: white-blue quadruped with ice horns) ----
    st_bones = ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br", "tail"]
    st_pivots = {"body": [0, 9, 0], "head": [0, 10, -7], "leg_fl": [3, 6, -4],
                 "leg_fr": [-3, 6, -4], "leg_bl": [3, 6, 4], "leg_br": [-3, 6, 4],
                 "tail": [0, 9, 6]}
    cubes = [
        {"bone": "body", "origin": [-4, 6, -6], "size": [8, 7, 12], "share": "body",
         "paint": {"base": "#e8f0f8", "pattern": "fur", "bands": [(0, 2, "#9ac8e8")]}},
        {"bone": "head", "origin": [-3, 8, -11], "size": [6, 5, 5], "share": "head",
         "paint": {"base": "#f4f8ff", "pattern": "fur",
                   "face": {"eye": "#2a5a8a", "eye_w": 1, "mouth": "#4a7aa8"}}},
        {"bone": "head", "origin": [-4, 12, -9], "size": [2, 4, 2], "share": "horn",
         "paint": {"base": "#8fd0e8", "pattern": "metal"}},
        {"bone": "head", "origin": [2, 12, -9], "size": [2, 4, 2], "share": "horn",
         "paint": {"base": "#8fd0e8", "pattern": "metal"}},
        {"bone": "leg_fl", "origin": [1, 0, -5], "size": [3, 6, 3], "share": "leg",
         "paint": {"base": "#cfe0ee", "bands": [(0, 2, "#7ab8d8")]}},
        {"bone": "leg_fr", "origin": [-4, 0, -5], "size": [3, 6, 3], "share": "leg",
         "paint": {"base": "#cfe0ee", "bands": [(0, 2, "#7ab8d8")]}},
        {"bone": "leg_bl", "origin": [1, 0, 3], "size": [3, 6, 3], "share": "leg",
         "paint": {"base": "#cfe0ee", "bands": [(0, 2, "#7ab8d8")]}},
        {"bone": "leg_br", "origin": [-4, 0, 3], "size": [3, 6, 3], "share": "leg",
         "paint": {"base": "#cfe0ee", "bands": [(0, 2, "#7ab8d8")]}},
        {"bone": "tail", "origin": [-1, 9, 6], "size": [2, 2, 4], "share": "tail",
         "paint": {"base": "#f4f8ff", "pattern": "fur"}},
    ]
    specs["snow_strider"] = {"id": "orbis:snow_strider", "cubes": cubes, "bones": st_bones,
                             "pivots": st_pivots, "bounds": (1.4, 1.2, 0.6)}
    return specs
