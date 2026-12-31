"""Orbis Grove - static data tables (manifests, entities, loot, lang, textures)."""
import json

VERSION = [1, 3, 0]
MIN_ENGINE = [1, 18, 0]

UUIDS = {
    "bp_header": "6f1c7a52-3b8e-4d0a-9c41-0a1b2c3d4e01",
    "bp_module": "6f1c7a52-3b8e-4d0a-9c41-0a1b2c3d4e02",
    "rp_header": "6f1c7a52-3b8e-4d0a-9c41-0a1b2c3d4e03",
    "rp_module": "6f1c7a52-3b8e-4d0a-9c41-0a1b2c3d4e04",
}

# Scoreboard objectives (all "dummy"; names kept short for safety).
OBJECTIVES = [
    "o_on", "o_quest", "o_coins", "o_tokens", "o_shards",
    "o_combat", "o_cxp", "o_mining", "o_mxp",
    "o_cdslash", "o_cdslam", "o_cdboon", "o_cdmine",
    "o_hud", "o_prompt", "o_seen",
    "o_cs", "o_cb", "o_cboss", "o_ps", "o_pb", "o_ds", "o_db",
    "o_breq", "o_bact", "o_adds", "o_addcd", "o_slow", "o_aoecd",
    "o_hk", "o_hunt", "o_wb", "o_pw", "o_dw", "o_cc", "o_pc", "o_dc",
    # v1.2 Howling Sands (zone 2): player scores
    "o_zq", "o_zsh", "o_zfw", "o_z2", "o_zws", "o_zwc", "o_zkc", "o_ws",
    # v1.2 Howling Sands (zone 2): Grove Core scores
    "o_zp", "o_zks", "o_zb", "o_zn", "o_zds", "o_zps", "o_zw", "o_zwst", "o_dq",
    # v1.3 Frostvault (zone 3 + dungeon): player scores
    "o_z3q", "o_fm", "o_fkey", "o_z3", "o_z3c", "o_wh", "o_cdrend", "o_wkc", "o_dgc",
    # v1.3 Frostvault: Sunken Hall dungeon (player scores)
    "o_dg", "o_dfc", "o_dc1", "o_dc2", "o_dwk",
    # v1.3 Frostvault: Grove Core scores (zone 3 + dungeon)
    "o_z3p", "o_zfl", "o_zfp", "o_zfd", "o_ziw", "o_zss",
    "o_dgp", "o_door", "o_dwv", "o_dgact", "o_dl", "o_di", "o_dpl", "o_dpi", "o_dk", "o_p1", "o_p2",
]

# Block ids that exist in Minecraft Bedrock 1.18.11/1.18.12 (legacy numeric
# ids, name + data) with the aux data values this pack uses.
BLOCK_DATA = {
    "air": [0],
    "grass": [0],
    "dirt": [0],
    "stone": [0],
    "cobblestone": [0],
    "stonebrick": [0, 1, 2, 3],
    "planks": [0, 1, 2, 3, 4, 5],
    "log": [0, 1, 2, 3],
    "leaves": [0, 1, 2, 3],
    "wool": list(range(16)),
    "glowstone": [0],
    "fence": [0],
    "campfire": [0],
    "polished_blackstone_bricks": [0],
    "barrier": [0],
    "sand": [0, 1],
    "sandstone": [0, 1, 2],
    "red_sandstone": [0, 1, 2],
    "snow": [0],
    "snow_layer": list(range(8)),
    "packed_ice": [0],
    "ice": [0],
    "chest": [0, 1, 2, 3, 4, 5],
}

# Vanilla item ids used by the pack (verified in the 1.18.11 item list).
ITEM_IDS = {
    "diamond_sword", "iron_axe", "golden_sword", "netherite_sword",
    "gold_nugget", "blaze_powder", "golden_apple", "cooked_beef",
    "bread", "stone_pickaxe",
    "iron_sword", "book", "mushroom_stew", "cookie", "campfire",
    "feather", "egg", "leather",
    "prismarine_shard", "prismarine_crystals", "diamond_axe", "bow", "arrow",
    "iron_chestplate", "honey_bottle", "blaze_rod", "trident",
    "snowball", "iron_nugget", "netherite_axe", "iron_leggings", "sweet_berries",
    "lantern", "torch", "emerald",
}

# Verified 1.18-era sound ids.
SOUNDS = {
    "random.levelup", "random.orb", "random.explode", "random.click",
    "note.pling", "mob.wither.spawn", "mob.ravager.roar",
    "mob.zombie.woodbreak", "mob.villager.yes", "random.anvil_land",
    "mob.irongolem.throw", "dig.stone", "random.break", "mob.wither.shoot",
    "beacon.activate", "raid.horn", "mob.ravager.bite",
}

# Verified vanilla particle identifiers.
PARTICLES = {
    "minecraft:basic_flame_particle", "minecraft:critical_hit_emitter",
    "minecraft:campfire_smoke_particle", "minecraft:explosion_manual",
    "minecraft:basic_smoke_particle", "minecraft:heart_particle",
    "minecraft:basic_crit_particle", "minecraft:totem_particle",
    "minecraft:huge_explosion_emitter", "minecraft:explosion_particle",
    "minecraft:dragon_death_explosion_emitter",
}

# Verified vanilla effect ids (Bedrock).
EFFECTS = {
    "instant_damage", "instant_health", "regeneration", "absorption",
    "resistance", "speed", "strength", "weakness", "slowness", "poison",
    "wither", "night_vision", "fire_resistance",
}

ENCHANTS = {"unbreaking", "sharpness", "protection", "power", "infinity"}

SLOTS = {"slot.weapon.mainhand", "slot.armor.chest", "slot.armor.legs"}

GAMERULES = {"sendCommandFeedback", "doMobSpawning", "keepInventory", "doWeatherCycle"}

# ---------------------------------------------------------------------------
# Entity definitions
# ---------------------------------------------------------------------------

def _families(*f):
    return list(f)


# kind: "core" | "npc" | "hostile" | "neutral"
ENTITIES = [
    {
        "short": "core", "id": "orbis:core", "kind": "core",
        "families": _families("orbis", "core"), "hp": 100,
        "collision": (0.2, 0.2), "invulnerable": True, "persistent": True,
    },
    {
        "short": "elder", "id": "orbis:elder", "kind": "npc",
        "families": _families("orbis", "npc", "kweebec"), "hp": 100,
        "collision": (0.6, 2.0), "invulnerable": True, "persistent": True,
        "nameable": True,
    },
    {
        "short": "trork_deserter", "id": "orbis:trork_deserter", "kind": "npc",
        "families": _families("orbis", "npc", "trork"), "hp": 100,
        "collision": (0.6, 2.0), "invulnerable": True, "persistent": True,
        "nameable": True,
    },
    {
        "short": "kweebec_scout", "id": "orbis:kweebec_scout", "kind": "npc",
        "families": _families("orbis", "npc", "kweebec"), "hp": 100,
        "collision": (0.6, 2.0), "invulnerable": True, "persistent": True,
        "nameable": True,
    },
    {
        "short": "trork_scout", "id": "orbis:trork_scout", "kind": "hostile",
        "families": _families("orbis", "trork", "monster", "mob"), "hp": 20,
        "collision": (0.6, 1.9), "attack": 2, "speed": 0.33, "follow": 16,
        "loot": "trork_scout",
    },
    {
        "short": "trork_brute", "id": "orbis:trork_brute", "kind": "hostile",
        "families": _families("orbis", "trork", "monster", "mob"), "hp": 40,
        "collision": (0.95, 2.5), "attack": 4, "speed": 0.2, "follow": 16,
        "loot": "trork_brute", "kbr": 0.6,
    },
    {
        "short": "kweebec_guard", "id": "orbis:kweebec_guard", "kind": "neutral",
        "families": _families("orbis", "kweebec", "guard", "mob"), "hp": 30,
        "collision": (0.6, 1.9), "attack": 4, "speed": 0.28, "follow": 12,
    },
    {
        "short": "wild_beast", "id": "orbis:wild_beast", "kind": "hostile",
        "families": _families("orbis", "beast", "monster", "mob"), "hp": 14,
        "collision": (0.9, 1.1), "attack": 2, "speed": 0.35, "follow": 14,
        "loot": "wild_beast",
    },
    {
        "short": "grove_rabbit", "id": "orbis:grove_rabbit", "kind": "critter",
        "families": _families("orbis", "critter", "animal", "mob"), "hp": 4,
        "collision": (0.45, 0.5), "speed": 0.28, "follow": 8,
        "loot": "grove_rabbit",
    },
    {
        "short": "meadow_fowl", "id": "orbis:meadow_fowl", "kind": "critter",
        "families": _families("orbis", "critter", "animal", "mob"), "hp": 4,
        "collision": (0.4, 0.7), "speed": 0.22, "follow": 8,
        "loot": "meadow_fowl",
    },
    {
        "short": "sunscale_skink", "id": "orbis:sunscale_skink", "kind": "critter",
        "families": _families("orbis", "critter", "animal", "mob"), "hp": 5,
        "collision": (0.7, 0.45), "speed": 0.3, "follow": 8,
        "loot": "sunscale_skink",
    },
    {
        "short": "varthen", "id": "orbis:varthen", "kind": "hostile",
        "families": _families("orbis", "trork", "monster", "boss", "mob"), "hp": 180,
        "collision": (1.0, 2.9), "attack": 4, "speed": 0.25, "follow": 18,
        "loot": "varthen", "kbr": 1.0,
    },
    # ---- v1.2 Howling Sands (zone 2) ----
    {
        "short": "sands_wayfinder", "id": "orbis:sands_wayfinder", "kind": "npc",
        "families": _families("orbis", "npc", "sands"), "hp": 100,
        "collision": (0.6, 2.0), "invulnerable": True, "persistent": True,
        "nameable": True,
    },
    {
        "short": "sandsage_nara", "id": "orbis:sandsage_nara", "kind": "npc",
        "families": _families("orbis", "npc", "sands"), "hp": 100,
        "collision": (0.6, 2.0), "invulnerable": True, "persistent": True,
        "nameable": True,
    },
    {
        "short": "dune_trader", "id": "orbis:dune_trader", "kind": "npc",
        "families": _families("orbis", "npc", "sands"), "hp": 100,
        "collision": (0.6, 2.0), "invulnerable": True, "persistent": True,
        "nameable": True,
    },
    {
        "short": "sand_skitter", "id": "orbis:sand_skitter", "kind": "ranged",
        "families": _families("orbis", "sands", "skitter", "monster", "mob"), "hp": 12,
        "collision": (0.7, 0.6), "attack": 2, "speed": 0.42, "follow": 16,
        "loot": "sand_skitter",
    },
    {
        "short": "dune_brute", "id": "orbis:dune_brute", "kind": "hostile",
        "families": _families("orbis", "sands", "brute", "monster", "mob"), "hp": 60,
        "collision": (0.95, 2.5), "attack": 5, "speed": 0.18, "follow": 14,
        "loot": "dune_brute", "kbr": 0.8,
    },
    {
        "short": "dune_nomad", "id": "orbis:dune_nomad", "kind": "neutral",
        "families": _families("orbis", "sands", "nomad", "mob"), "hp": 40,
        "collision": (0.6, 1.9), "attack": 4, "speed": 0.26, "follow": 12,
    },
    {
        "short": "sand_wyrm", "id": "orbis:sand_wyrm", "kind": "hostile",
        "families": _families("orbis", "sands", "wyrm", "monster", "boss", "mob"), "hp": 240,
        "collision": (1.2, 2.2), "attack": 5, "speed": 0.22, "follow": 20,
        "loot": "sand_wyrm", "kbr": 1.0,
    },
    # ---- v1.3 Frostvault (zone 3: Borea) ----
    {
        "short": "frostsage_yrsa", "id": "orbis:frostsage_yrsa", "kind": "npc",
        "families": _families("orbis", "npc", "borea"), "hp": 100,
        "collision": (0.6, 2.0), "invulnerable": True, "persistent": True,
        "nameable": True,
    },
    {
        "short": "frost_trader", "id": "orbis:frost_trader", "kind": "npc",
        "families": _families("orbis", "npc", "borea"), "hp": 100,
        "collision": (0.6, 2.0), "invulnerable": True, "persistent": True,
        "nameable": True,
    },
    {
        "short": "frost_leaper", "id": "orbis:frost_leaper", "kind": "hostile",
        "families": _families("orbis", "borea", "leaper", "monster", "mob"), "hp": 24,
        "collision": (0.7, 1.4), "attack": 3, "speed": 0.46, "follow": 16,
        "loot": "frost_leaper", "kbr": 0.1,
    },
    {
        "short": "ice_warden", "id": "orbis:ice_warden", "kind": "hostile",
        "families": _families("orbis", "borea", "warden", "monster", "mob"), "hp": 70,
        "collision": (0.95, 2.4), "attack": 6, "speed": 0.16, "follow": 14,
        "loot": "ice_warden", "kbr": 0.9,
    },
    {
        "short": "snow_strider", "id": "orbis:snow_strider", "kind": "neutral",
        "families": _families("orbis", "borea", "strider", "mob"), "hp": 45,
        "collision": (0.9, 1.3), "attack": 4, "speed": 0.28, "follow": 12,
    },
]

ENTITY_BY_SHORT = {e["short"]: e for e in ENTITIES}
ENTITY_IDS = {e["id"] for e in ENTITIES}

# Client-side presentation per entity
CLIENT = {
    "core": {"material": "entity_alphatest", "anim": None, "scale": None},
    "elder": {"material": "entity_alphatest", "anim": None, "scale": None},
    "trork_deserter": {"material": "entity_alphatest", "anim": None, "scale": None},
    "kweebec_scout": {"material": "entity_alphatest", "anim": None, "scale": None},
    "trork_scout": {"material": "entity_alphatest", "anim": "humanoid", "scale": None},
    "trork_brute": {"material": "entity_alphatest", "anim": "humanoid", "scale": "1.3"},
    "kweebec_guard": {"material": "entity_alphatest", "anim": "humanoid", "scale": None},
    "wild_beast": {"material": "entity_alphatest", "anim": "beast", "scale": None},
    "grove_rabbit": {"material": "entity_alphatest", "anim": "beast", "scale": None},
    "meadow_fowl": {"material": "entity_alphatest", "anim": None, "scale": None},
    "sunscale_skink": {"material": "entity_alphatest", "anim": "beast", "scale": None},
    "varthen": {"material": "entity_alphatest", "anim": "humanoid", "scale": "1.5"},
    "sands_wayfinder": {"material": "entity_alphatest", "anim": None, "scale": None},
    "sandsage_nara": {"material": "entity_alphatest", "anim": None, "scale": None},
    "dune_trader": {"material": "entity_alphatest", "anim": None, "scale": None},
    "sand_skitter": {"material": "entity_alphatest", "anim": "beast", "scale": None},
    "dune_brute": {"material": "entity_alphatest", "anim": "humanoid", "scale": "1.35"},
    "dune_nomad": {"material": "entity_alphatest", "anim": "humanoid", "scale": None},
    "sand_wyrm": {"material": "entity_alphatest", "anim": "beast", "scale": "1.6"},
    "frostsage_yrsa": {"material": "entity_alphatest", "anim": None, "scale": None},
    "frost_trader": {"material": "entity_alphatest", "anim": None, "scale": None},
    "frost_leaper": {"material": "entity_alphatest", "anim": "beast", "scale": None},
    "ice_warden": {"material": "entity_alphatest", "anim": "humanoid", "scale": "1.3"},
    "snow_strider": {"material": "entity_alphatest", "anim": "beast", "scale": None},
}


def bp_entity(ent):
    kind = ent["kind"]
    comps = {}
    comps["minecraft:type_family"] = {"family": ent["families"]}
    comps["minecraft:collision_box"] = {"width": ent["collision"][0], "height": ent["collision"][1]}
    comps["minecraft:health"] = {"value": ent["hp"], "max": ent["hp"]}
    if kind == "core":
        comps["minecraft:physics"] = {"has_collision": False, "has_gravity": False}
        comps["minecraft:pushable"] = {"is_pushable": False, "is_pushable_by_piston": False}
        comps["minecraft:persistent"] = {}
        comps["minecraft:damage_sensor"] = {"triggers": [{"cause": "all", "deals_damage": False}]}
    elif kind == "npc":
        comps["minecraft:physics"] = {}
        comps["minecraft:pushable"] = {"is_pushable": False, "is_pushable_by_piston": False}
        comps["minecraft:knockback_resistance"] = {"value": 1.0}
        comps["minecraft:persistent"] = {}
        comps["minecraft:damage_sensor"] = {"triggers": [{"cause": "all", "deals_damage": False}]}
        comps["minecraft:nameable"] = {"always_show": True}
    else:
        comps["minecraft:physics"] = {}
        comps["minecraft:pushable"] = {"is_pushable": False, "is_pushable_by_piston": False}
        comps["minecraft:movement"] = {"value": ent["speed"]}
        comps["minecraft:movement.basic"] = {}
        comps["minecraft:navigation.walk"] = {"can_path_over_water": True, "avoid_damage_blocks": True}
        comps["minecraft:jump.static"] = {}
        comps["minecraft:follow_range"] = {"value": ent["follow"]}
        if ent.get("kbr"):
            comps["minecraft:knockback_resistance"] = {"value": ent["kbr"]}
        if ent.get("loot"):
            comps["minecraft:loot"] = {"table": "loot_tables/entities/%s.json" % ent["loot"]}
        player_filter = {"test": "is_family", "subject": "other", "value": "player"}
        if kind == "critter":
            # Passive wildlife: wanders, looks at players, never attacks.
            comps["minecraft:behavior.random_stroll"] = {"priority": 6, "speed_multiplier": 0.7}
            comps["minecraft:behavior.look_at_player"] = {"priority": 7, "look_distance": 5.0, "probability": 0.04}
        elif kind == "ranged":
            # Fast desert skitter: keeps its distance and shoots arrows (1.18-era shooter JSON).
            comps["minecraft:shooter"] = {"def": "minecraft:arrow"}
            comps["minecraft:behavior.hurt_by_target"] = {"priority": 1}
            comps["minecraft:behavior.nearest_attackable_target"] = {
                "priority": 2,
                "must_see": True,
                "reselect_targets": True,
                "within_radius": 14.0,
                "must_see_forget_duration": 6.0,
                "entity_types": [{"filters": player_filter, "max_dist": 14}],
            }
            comps["minecraft:behavior.ranged_attack"] = {
                "priority": 3, "attack_interval": 2.0, "attack_radius": 12.0,
                "attack_radius_min": 3.0, "speed_multiplier": 1.0,
            }
            comps["minecraft:behavior.random_stroll"] = {"priority": 6, "speed_multiplier": 0.8}
            comps["minecraft:behavior.look_at_player"] = {"priority": 7, "look_distance": 6.0, "probability": 0.04}
        elif kind == "hostile":
            comps["minecraft:attack"] = {"damage": ent["attack"]}
            comps["minecraft:behavior.hurt_by_target"] = {"priority": 1}
            comps["minecraft:behavior.nearest_attackable_target"] = {
                "priority": 2,
                "must_see": True,
                "reselect_targets": True,
                "within_radius": 14.0,
                "must_see_forget_duration": 6.0,
                "entity_types": [{"filters": player_filter, "max_dist": 14}],
            }
            comps["minecraft:behavior.melee_attack"] = {"priority": 3, "speed_multiplier": 1.0, "track_target": True}
            comps["minecraft:behavior.random_stroll"] = {"priority": 6, "speed_multiplier": 0.7}
            comps["minecraft:behavior.look_at_player"] = {"priority": 7, "look_distance": 6.0, "probability": 0.02}
        elif kind == "neutral":
            # Kweebec Guard: never attacks first, only fights back when hurt.
            comps["minecraft:attack"] = {"damage": ent["attack"]}
            comps["minecraft:behavior.hurt_by_target"] = {"priority": 1}
            comps["minecraft:behavior.melee_attack"] = {"priority": 2, "speed_multiplier": 1.0, "track_target": True}
            comps["minecraft:behavior.random_stroll"] = {"priority": 6, "speed_multiplier": 0.7}
            comps["minecraft:behavior.look_at_player"] = {"priority": 7, "look_distance": 6.0, "probability": 0.05}
    return {
        "format_version": "1.16.0",
        "minecraft:entity": {
            "description": {
                "identifier": ent["id"],
                "is_spawnable": False,
                "is_summonable": True,
                "is_experimental": False,
            },
            "component_groups": {},
            "components": comps,
            "events": {},
        },
    }


def client_entity(ent):
    short = ent["short"]
    c = CLIENT[short]
    desc = {
        "identifier": ent["id"],
        "materials": {"default": c["material"]},
        "textures": {"default": "textures/entity/orbis/%s" % short},
        "geometry": {"default": "geometry.orbis.%s" % short},
        "render_controllers": ["controller.render.orbis"],
    }
    if c["anim"]:
        anim_name = "humanoid_walk" if c["anim"] == "humanoid" else "beast_walk"
        desc["animations"] = {"walk": "animation.orbis.%s" % anim_name}
        scripts = {"animate": ["walk"]}
        if c["scale"]:
            scripts["scale"] = c["scale"]
        desc["scripts"] = scripts
    return {"format_version": "1.10.0", "minecraft:client_entity": {"description": desc}}


RENDER_CONTROLLER = {
    "format_version": "1.8.0",
    "render_controllers": {
        "controller.render.orbis": {
            "geometry": "Geometry.default",
            "materials": [{"*": "Material.default"}],
            "textures": ["Texture.default"],
        }
    },
}

ANIMATIONS = {
    "format_version": "1.8.0",
    "animations": {
        "animation.orbis.humanoid_walk": {
            "loop": True,
            "bones": {
                "leg_left": {"rotation": ["Math.cos(query.modified_distance_moved * 38.17) * query.modified_move_speed * 40.0", 0.0, 0.0]},
                "leg_right": {"rotation": ["Math.cos(query.modified_distance_moved * 38.17 + 180.0) * query.modified_move_speed * 40.0", 0.0, 0.0]},
                "arm_left": {"rotation": ["Math.cos(query.modified_distance_moved * 38.17 + 180.0) * query.modified_move_speed * 24.0", 0.0, 0.0]},
                "arm_right": {"rotation": ["Math.cos(query.modified_distance_moved * 38.17) * query.modified_move_speed * 24.0", 0.0, 0.0]},
            },
        },
        "animation.orbis.beast_walk": {
            "loop": True,
            "bones": {
                "leg_fl": {"rotation": ["Math.cos(query.modified_distance_moved * 38.17) * query.modified_move_speed * 45.0", 0.0, 0.0]},
                "leg_br": {"rotation": ["Math.cos(query.modified_distance_moved * 38.17) * query.modified_move_speed * 45.0", 0.0, 0.0]},
                "leg_fr": {"rotation": ["Math.cos(query.modified_distance_moved * 38.17 + 180.0) * query.modified_move_speed * 45.0", 0.0, 0.0]},
                "leg_bl": {"rotation": ["Math.cos(query.modified_distance_moved * 38.17 + 180.0) * query.modified_move_speed * 45.0", 0.0, 0.0]},
            },
        },
    },
}


def _count(min_c, max_c):
    return {"function": "set_count", "count": {"min": min_c, "max": max_c}}


def _pool(item, min_c, max_c):
    return {
        "rolls": 1,
        "entries": [{
            "type": "item",
            "name": "minecraft:%s" % item,
            "weight": 1,
            "functions": [_count(min_c, max_c)],
        }],
    }


LOOT_TABLES = {
    "trork_scout": {"pools": [
        _pool("gold_nugget", 1, 2),
        _pool("blaze_powder", 1, 1),
    ]},
    "trork_brute": {"pools": [
        _pool("gold_nugget", 2, 4),
        _pool("blaze_powder", 2, 2),
    ]},
    "wild_beast": {"pools": [
        _pool("gold_nugget", 1, 1),
    ]},
    "varthen": {"pools": [
        _pool("nether_star", 1, 1),
        _pool("gold_nugget", 8, 12),
        _pool("blaze_powder", 3, 3),
        _pool("golden_apple", 1, 1),
    ]},
    "grove_rabbit": {"pools": [
        _pool("leather", 1, 1),
        _pool("gold_nugget", 1, 2),
    ]},
    "meadow_fowl": {"pools": [
        _pool("feather", 1, 2),
        _pool("egg", 1, 1),
        _pool("gold_nugget", 1, 1),
    ]},
    "sunscale_skink": {"pools": [
        _pool("gold_nugget", 2, 3),
        _pool("leather", 1, 1),
    ]},
    "sand_skitter": {"pools": [
        _pool("prismarine_shard", 1, 2),
        _pool("gold_nugget", 1, 2),
    ]},
    "dune_brute": {"pools": [
        _pool("prismarine_shard", 2, 2),
        _pool("gold_nugget", 2, 4),
    ]},
    "sand_wyrm": {"pools": [
        _pool("prismarine_crystals", 2, 3),
        _pool("prismarine_shard", 4, 6),
        _pool("gold_nugget", 10, 16),
        _pool("golden_apple", 1, 1),
    ]},
    "frost_leaper": {"pools": [
        _pool("snowball", 1, 2),
        _pool("gold_nugget", 1, 3),
    ]},
    "ice_warden": {"pools": [
        _pool("snowball", 2, 3),
        _pool("gold_nugget", 3, 5),
    ]},
}

LOOT_ITEM_IDS = {
    "gold_nugget", "blaze_powder", "nether_star", "golden_apple",
    "feather", "egg", "leather",
    "prismarine_shard", "prismarine_crystals", "diamond_axe", "bow", "arrow",
    "iron_chestplate", "honey_bottle", "blaze_rod", "trident",
    "snowball", "iron_nugget", "netherite_axe", "iron_leggings", "sweet_berries",
    "lantern", "torch", "emerald",
}

# RP texture overrides at vanilla item texture paths (16x16 each).
ITEM_TEXTURES = {
    "textures/items/diamond_sword.png": "orbis_sword",
    "textures/items/iron_axe.png": "trork_club",
    "textures/items/gold_sword.png": "kweebec_leaf",
    "textures/items/netherite_sword.png": "wardens_edge",
    "textures/items/gold_nugget.png": "emerald_coin",
    "textures/items/blaze_powder.png": "ember_shard",
    "textures/items/iron_sword.png": "groveborn",
    "textures/items/book.png": "grove_guide",
    "textures/items/mushroom_stew.png": "grove_stew",
    "textures/items/cookie.png": "swiftroot",
    "textures/items/feather.png": "grove_plume",
    "textures/items/egg.png": "speckled_egg",
    "textures/items/leather.png": "cottontail_pelt",
    "textures/items/diamond_axe.png": "sandreaver",
    "textures/items/bow_standby.png": "sunstring_bow",
    "textures/items/arrow.png": "sun_arrow",
    "textures/items/trident.png": "wyrmfang",
    "textures/items/iron_chestplate.png": "dunehide_chest",
    "textures/items/honey_bottle.png": "dune_tonic",
    "textures/items/prismarine_shard.png": "sun_shard",
    "textures/items/prismarine_crystals.png": "wyrm_scale",
    "textures/items/blaze_rod.png": "sun_key",
    "textures/items/snowball.png": "frost_mote",
    "textures/items/iron_nugget.png": "frost_key",
    "textures/items/netherite_axe.png": "rimecleaver",
    "textures/items/iron_leggings.png": "frostguard_legs",
    "textures/items/sweet_berries.png": "frostberry",
    "textures/items/lantern.png": "frost_lantern",
    "textures/items/emerald.png": "heartstone",
}

ASSET_COPIES = {
    "orbis_sword": "assets/items/orbis_sword.png",
    "trork_club": "assets/items/trork_club.png",
    "kweebec_leaf": "assets/items/kweebec_leaf.png",
    "emerald_coin": "assets/items/emerald_coin.png",
    "ember_shard": "assets/items/ember_shard.png",
    "wardens_edge": "assets/items/wardens_edge.png",
    "groveborn": "assets/items/groveborn_blade.png",
    "grove_guide": "assets/items/grove_guide.png",
    "grove_stew": "assets/items/grove_stew.png",
    "swiftroot": "assets/items/swiftroot_bite.png",
    "grove_plume": "assets/items/grove_plume.png",
    "speckled_egg": "assets/items/speckled_egg.png",
    "cottontail_pelt": "assets/items/cottontail_pelt.png",
    "sandreaver": "assets/items/sandreaver.png",
    "sunstring_bow": "assets/items/sunstring_bow.png",
    "sun_arrow": "assets/items/sun_arrow.png",
    "wyrmfang": "assets/items/wyrmfang.png",
    "dunehide_chest": "assets/items/dunehide_chestguard.png",
    "dune_tonic": "assets/items/duneberry_tonic.png",
    "sun_shard": "assets/items/sun_shard.png",
    "wyrm_scale": "assets/items/wyrm_scale.png",
    "sun_key": "assets/items/sun_key.png",
    "frost_mote": "assets/items/frost_mote.png",
    "frost_key": "assets/items/frost_key.png",
    "rimecleaver": "assets/items/rimecleaver.png",
    "frostguard_legs": "assets/items/frostguard_leggings.png",
    "frostberry": "assets/items/frostberry_tonic.png",
    "frost_lantern": "assets/items/frostlight_lantern.png",
    "heartstone": "assets/items/heartstone.png",
}

LANG_LINES = [
    "## Orbis Grove - vanilla item renames (both legacy and modern keys are",
    "## included so the names apply on 1.18.12 and newer versions).",
    "item.diamond_sword.name=Orbis Blade",
    "item.swordDiamond.name=Orbis Blade",
    "item.iron_axe.name=Trork Club",
    "item.axeIron.name=Trork Club",
    "item.golden_sword.name=Kweebec Charm",
    "item.swordGolden.name=Kweebec Charm",
    "item.netherite_sword.name=Warden's Edge",
    "item.swordNetherite.name=Warden's Edge",
    "item.gold_nugget.name=Emerald Coin",
    "item.goldNugget.name=Emerald Coin",
    "item.blaze_powder.name=Ember Shard",
    "item.blazePowder.name=Ember Shard",
    "item.nether_star.name=Warden's Heart",
    "item.netherStar.name=Warden's Heart",
    "item.iron_sword.name=Groveborn Blade",
    "item.swordIron.name=Groveborn Blade",
    "item.book.name=Grove Guide",
    "item.mushroom_stew.name=Grove Stew",
    "item.mushroomStew.name=Grove Stew",
    "item.cookie.name=Swiftroot Bite",
    "item.feather.name=Grove Plume",
    "item.egg.name=Speckled Egg",
    "item.leather.name=Cottontail Pelt",
    "item.diamond_axe.name=Sandreaver",
    "item.axeDiamond.name=Sandreaver",
    "item.bow.name=Sunstring Bow",
    "item.arrow.name=Sunstring Arrow",
    "item.trident.name=Wyrmfang",
    "item.iron_chestplate.name=Dunehide Chestguard",
    "item.chestplateIron.name=Dunehide Chestguard",
    "item.honey_bottle.name=Duneberry Tonic",
    "item.prismarine_shard.name=Sun Shard",
    "item.prismarine_crystals.name=Wyrm Scale",
    "item.blaze_rod.name=Sun Key",
    "item.snowball.name=Frost Mote",
    "item.iron_nugget.name=Frost Key",
    "item.ironNugget.name=Frost Key",
    "item.netherite_axe.name=Rimecleaver",
    "item.axeNetherite.name=Rimecleaver",
    "item.iron_leggings.name=Frostguard Leggings",
    "item.leggingsIron.name=Frostguard Leggings",
    "item.sweet_berries.name=Frostberry Tonic",
    "item.lantern.name=Frostlight Lantern",
    "item.emerald.name=Heartstone",
    "",
    "## Custom entities",
    "entity.orbis:core.name=Grove Core",
    "entity.orbis:elder.name=Elder Kweebec",
    "entity.orbis:trork_deserter.name=Trork Deserter",
    "entity.orbis:kweebec_scout.name=Kweebec Scout",
    "entity.orbis:trork_scout.name=Trork Scout",
    "entity.orbis:trork_brute.name=Trork Brute",
    "entity.orbis:kweebec_guard.name=Kweebec Guard",
    "entity.orbis:wild_beast.name=Wild Beast",
    "entity.orbis:grove_rabbit.name=Grove Rabbit",
    "entity.orbis:meadow_fowl.name=Meadow Fowl",
    "entity.orbis:sunscale_skink.name=Sunscale Skink",
    "entity.orbis:varthen.name=Varthen, Grove Warden",
    "entity.orbis:sands_wayfinder.name=Sands Wayfinder",
    "entity.orbis:sandsage_nara.name=Sandsage Nara",
    "entity.orbis:dune_trader.name=Dune Trader Hakim",
    "entity.orbis:sand_skitter.name=Sand Skitter",
    "entity.orbis:dune_brute.name=Dune Brute",
    "entity.orbis:dune_nomad.name=Dune Nomad",
    "entity.orbis:sand_wyrm.name=The Dune Wyrm",
    "entity.orbis:frostsage_yrsa.name=Frostsage Yrsa",
    "entity.orbis:frost_trader.name=Frost Trader Skadi",
    "entity.orbis:frost_leaper.name=Frost Leaper",
    "entity.orbis:ice_warden.name=Ice Warden",
    "entity.orbis:snow_strider.name=Snow Strider",
    "",
]


def bp_manifest():
    return {
        "format_version": 2,
        "header": {
            "name": "Orbis Grove - Behavior Pack",
            "description": "Zones 1-3: Emerald Grove, Howling Sands and Borea (Frostvault dungeon). A Hytale-inspired quest addon for Minecraft Bedrock 1.18.12. Pure JSON, no experiment toggles needed.",
            "uuid": UUIDS["bp_header"],
            "version": VERSION,
            "min_engine_version": MIN_ENGINE,
        },
        "modules": [
            {"type": "data", "uuid": UUIDS["bp_module"], "version": VERSION}
        ],
        "dependencies": [
            {"uuid": UUIDS["rp_header"], "version": VERSION}
        ],
    }


def rp_manifest():
    return {
        "format_version": 2,
        "header": {
            "name": "Orbis Grove - Resource Pack",
            "description": "Textures, models, animations and names for Orbis Grove (Minecraft Bedrock 1.18.12).",
            "uuid": UUIDS["rp_header"],
            "version": VERSION,
            "min_engine_version": MIN_ENGINE,
        },
        "modules": [
            {"type": "resources", "uuid": UUIDS["rp_module"], "version": VERSION}
        ],
    }


TICK_JSON = {"values": ["grove/tick"]}


def dumps(obj):
    return json.dumps(obj, indent=2, ensure_ascii=False) + "\n"
