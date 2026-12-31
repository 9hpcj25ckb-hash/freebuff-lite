"""Orbis Grove v1.4 - Deepworks: mine, ore mining, workbench crafting, skill perks, achievements.

All v1.4 world checks are SLOW-GATED: grove/deep/tick is called from ONE slow-gated core line in
grove/tick (execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/deep/tick), so it
runs 1 of 4 game ticks for everyone and never every tick. The three sleep gates (o_z2/o_zp,
o_z3/o_z3p, o_dg/o_dgp) stay unchanged in grove/gates.

Break/dig detection (old-style execute only, no custom blocks): each ore node is a vanilla ore
block in a mine wall. Every slow tick a position check sets a scoreboard marker on nearby
players (o_orn = node index, capped at ORE_MARKER_CAP), then
    execute @a[scores={o_orn=N}] ~ ~ ~ detect <x> <y> <z> air 0 <payout>
pays the node and restores the ore block. The marker + detect pattern means a broken ore only
pays a nearby player, and a player on cooldown (o_orncd) gets no marker.
"""
from orbis_funcs import rt, btn, ex1, sep, sc, core
from orbis_funcs_skills import PERKS, START_MSG

# ---------------------------------------------------------------------------
# Mine geometry + depth layers (all under the zone-1 camp / Grove, below y=100)
# ---------------------------------------------------------------------------
ORE_MARKER_CAP = 12   # hard cap on ore markers: 12 nodes (6 two-block veins) are used
ORE_CD = 4            # slow ticks between ore payouts (0.8 s)

LAYERS = {
    1: {"block": "iron_ore", "obj": "o_dusk", "item": "raw_iron", "coins": 3, "mxp": 1,
        "name": "Duskiron Ore", "colour": "§7", "pitch": "0.9"},
    2: {"block": "gold_ore", "obj": "o_gild", "item": "raw_gold", "coins": 6, "mxp": 2,
        "name": "Gildstone Ore", "colour": "§e", "pitch": "1.0"},
    3: {"block": "diamond_ore", "obj": "o_star", "item": "diamond", "coins": 12, "mxp": 3,
        "name": "Starstone", "colour": "§b", "pitch": "1.2"},
}

# (marker index, depth layer, x, y, z): 2 veins per layer, 2 blocks per vein = 12 ore nodes
ORE_NODES = [
    (1, 1, -26, 88, 2), (2, 1, -26, 89, 2),      # vein A - layer 1 west wall
    (3, 1, -12, 88, 12), (4, 1, -12, 89, 12),    # vein B - layer 1 south wall
    (5, 2, -42, 80, 3), (6, 2, -42, 81, 3),      # vein C - layer 2 west wall
    (7, 2, -36, 80, 0), (8, 2, -36, 81, 0),      # vein D - layer 2 north wall
    (9, 3, -54, 72, 3), (10, 3, -54, 73, 3),     # vein E - layer 3 west wall
    (11, 3, -44, 72, 12), (12, 3, -44, 73, 12),  # vein F - layer 3 south wall
]

# (x1, x2, z1, z2, floor y, air height, floor block, [(glowstone x, z) in the ceiling])
MINE_HALLS = [
    (-26, -4, 0, 12, 86, 4, "cobblestone", [(-24, 3), (-15, 6), (-6, 10)]),
    (-42, -30, 0, 12, 78, 4, "stonebrick 1", [(-40, 3), (-36, 6), (-32, 10)]),
    (-54, -42, 0, 12, 70, 4, "polished_blackstone_bricks", [(-52, 3), (-48, 6), (-44, 10)]),
]

# (list of (x, y) steps, z1, z2, step block)
MINE_STAIRS = [
    ([(10 - k, 100 - k) for k in range(15)], 10, 12, "cobblestone"),      # camp (10,100) -> layer 1 (-4,86)
    ([(-22 - k, 86 - k) for k in range(9)], 5, 7, "stonebrick 1"),        # layer 1 (-22,86) -> layer 2 (-30,78)
    ([(-34 - k, 78 - k) for k in range(9)], 5, 7, "polished_blackstone_bricks"),  # layer 2 (-34,78) -> layer 3 (-42,70)
]

WORKBENCH = (12, 101, 8)   # Deepworks Workbench station in camp, beside the mine entrance
MINE_ENTRY = (10, 101, 11)

# Player objectives added in v1.4: created as 0 for started players by /function grove/start
NEW_SCORES = (
    "o_dusk", "o_gild", "o_star", "o_mined", "o_orn", "o_orncd", "o_crf", "o_craft", "o_tier", "o_trades",
    "o_lightkit", "o_deepglow",
    "o_sl", "o_sm", "o_bn", "o_rd",
    "o_pk1", "o_pk2", "o_pk3", "o_pk4", "o_pk5", "o_pk6", "o_pk7", "o_pk8",
    "o_kills", "o_vz2", "o_vz3", "o_acnt",
    "o_a1", "o_a2", "o_a3", "o_a4", "o_a5", "o_a6", "o_a7", "o_a8", "o_a9", "o_a10",
)

# ---------------------------------------------------------------------------
# Achievements: 10 one-time achievements across the zones. Reward = 1 Deepworks Seal
# (gold_ingot, named Deepworks Seal) so achievement payouts never disturb the coin economy.
# "conds" = selector score conditions; each flag o_aN is checked in grove/deep/tick (slow-gated).
# ---------------------------------------------------------------------------
ACHIEVEMENTS = [
    {"obj": "o_a1", "name": "First Blood", "desc": "Slay your first monster",
     "conds": ["o_kills=1.."]},
    {"obj": "o_a2", "name": "Boss Breaker", "desc": "Defeat Varthen or the Dune Wyrm",
     "conds": ["o_quest=6", "o_zws=2"]},
    {"obj": "o_a3", "name": "Three Zones", "desc": "Visit Howling Sands and Borea",
     "conds": ["o_vz2=1,o_vz3=1"]},
    {"obj": "o_a4", "name": "Hall Cleared", "desc": "Claim the Sunken Hall final chest (first clear)",
     "conds": ["o_dfc=1"]},
    {"obj": "o_a5", "name": "Good Customer", "desc": "Buy from any trader",
     "conds": ["o_trades=1.."]},
    {"obj": "o_a6", "name": "Tier-4 Weapon", "desc": "Forge or buy a tier-4 blade (Rimecleaver / Warden's Edge)",
     "conds": ["o_tier=4.."]},
    {"obj": "o_a7", "name": "Deep Delver", "desc": "Mine Starstone in the deep layer (y 70) of the Deepworks",
     "conds": ["o_star=1.."]},
    {"obj": "o_a8", "name": "Pick to Stone", "desc": "Mine your first ore in the Deepworks",
     "conds": ["o_mined=1.."]},
    {"obj": "o_a9", "name": "Frostsmith", "desc": "Forge the Frost Key (Yrsa's chain or the key room)",
     "conds": ["o_fkey=1"]},
    {"obj": "o_a10", "name": "Deepworks Smith", "desc": "Craft any recipe at the Deepworks Workbench",
     "conds": ["o_craft=1.."]},
]
ACHIEVEMENT_COUNT = len(ACHIEVEMENTS)   # 10


# ---------------------------------------------------------------------------
# Mine + workbench build (called from /function grove/start)
# ---------------------------------------------------------------------------
def mine_build_lines():
    a = []
    A = a.append
    A("# --- v1.4 DEEPWORKS MINE (under the Grove, below the zone-1 floor y=100): 3 depth layers, 6 veins, 12 ore nodes ---")
    A("# Layer 1 (shallow, floor y=86): iron_ore -> Duskiron Ore (+3 coins, +1 Mining XP). Layer 2 (mid, floor y=78):")
    A("# gold_ore -> Gildstone Ore (+6 coins, +2 Mining XP). Layer 3 (deep, floor y=70): diamond_ore -> Starstone (+12 coins, +3 Mining XP).")
    for x1, x2, z1, z2, floor, height, floor_block, glow in MINE_HALLS:
        ceil = floor + height + 1
        A("fill %d %d %d %d %d %d air" % (x1, floor, z1, x2, ceil, z2))
        A("fill %d %d %d %d %d %d %s" % (x1, floor, z1, x2, floor, z2, floor_block))
        A("fill %d %d %d %d %d %d stonebrick 0" % (x1, ceil, z1, x2, ceil, z2))
        A("fill %d %d %d %d %d %d stonebrick 0" % (x1, floor + 1, z1, x2, ceil - 1, z1))
        A("fill %d %d %d %d %d %d stonebrick 0" % (x1, floor + 1, z2, x2, ceil - 1, z2))
        A("fill %d %d %d %d %d %d stonebrick 0" % (x1, floor + 1, z1, x1, ceil - 1, z2))
        A("fill %d %d %d %d %d %d stonebrick 0" % (x2, floor + 1, z1, x2, ceil - 1, z2))
        for gx, gz in glow:
            A("setblock %d %d %d glowstone 0" % (gx, ceil, gz))
    A("# Doorways from the stair tunnels into the halls (the stair roof block stays as the lintel)")
    A("fill -4 87 10 -4 89 12 air")
    A("fill -30 79 5 -30 81 7 air")
    A("fill -42 71 5 -42 73 7 air")
    A("# Three enclosed stair tunnels: steps, 3-high air, side walls and roof on every step (no way to fall out)")
    for steps, z1, z2, block in MINE_STAIRS:
        for x, y in steps:
            A("fill %d %d %d %d %d %d %s" % (x, y, z1, x, y, z2, block))
            A("fill %d %d %d %d %d %d air" % (x, y + 1, z1, x, y + 3, z2))
            A("fill %d %d %d %d %d %d stonebrick 0" % (x, y, z1 - 1, x, y + 4, z1 - 1))
            A("fill %d %d %d %d %d %d stonebrick 0" % (x, y, z2 + 1, x, y + 4, z2 + 1))
            A("fill %d %d %d %d %d %d stonebrick 0" % (x, y + 4, z1, x, y + 4, z2))
    A("# Ore veins: 6 two-block veins (2 per depth layer) = 12 ore markers (cap %d). grove/deep/tick pays and restores them." % ORE_MARKER_CAP)
    for idx, layer, x, y, z in ORE_NODES:
        A("setblock %d %d %d %s 0" % (x, y, z, LAYERS[layer]["block"]))
    A("# Deepworks Workbench station in camp, beside the mine entrance at (10,101,10..12): crafting_table + spruce post")
    A("setblock %d %d %d crafting_table 0" % WORKBENCH)
    A("setblock 12 100 8 stonebrick 1")
    A("fill 13 101 7 13 102 7 log 1")
    return a


# ---------------------------------------------------------------------------
# grove/deep/tick - slow-gated (1 of 4 ticks): ore mining, perks, achievements, workbench prompt
# ---------------------------------------------------------------------------
def deep_tick_fn():
    t = []
    A = t.append
    A("# Orbis Grove v1.4 - Deepworks slow tick: ore mining (marker + detect), skill perk unlocks, achievements, workbench prompt.")
    A("# Called from the ONE slow-gated line in grove/tick: execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/deep/tick")
    A("# Runs 1 of 4 game ticks for everyone (never every tick). The three sleep gates stay in grove/gates.")
    A("# ---- Ore payout cooldown: -1 per slow tick for players on cooldown ----")
    A("execute @a[scores={o_on=1,o_orncd=1..}] ~ ~ ~ scoreboard players remove @s o_orncd 1")
    A("# ---- Kill counter for the first-kill achievement (zone-1 deltas set by the slow block: o_dq scouts/brutes, o_dw wild beasts) ----")
    A("execute @e[type=orbis:core,scores={o_dq=1..}] ~ ~ ~ scoreboard players operation @a[scores={o_on=1}] o_kills += @e[type=orbis:core] o_dq")
    A("execute @e[type=orbis:core,scores={o_dw=1..}] ~ ~ ~ scoreboard players operation @a[scores={o_on=1}] o_kills += @e[type=orbis:core] o_dw")
    A("# ---- Ore mining: clear markers, then for each node set the marker from a position check and pay when the ore block is air ----")
    A("scoreboard players set @a[scores={o_orn=1..}] o_orn 0")
    for idx, layer, x, y, z in ORE_NODES:
        L = LAYERS[layer]
        A("# ore node %d: %s at (%d,%d,%d), depth layer %d -> %s" % (idx, L["block"], x, y, z, layer, L["name"]))
        A("scoreboard players set @a[scores={o_on=1,o_orncd=..0},x=%d,y=%d,z=%d,r=4] o_orn %d" % (x, y, z, idx))
        det = "execute @a[scores={o_orn=%d}] ~ ~ ~ detect %d %d %d air 0 " % (idx, x, y, z)
        msg = rt("§7>> §fYou mine §b%s§f (depth layer %d): §e+%d coins§7, §b+%d Mining XP§7, §f+1 %s§7." % (
            L["name"], layer, L["coins"], L["mxp"], L["name"]))
        for cmd in (
            "scoreboard players add @s o_mined 1",
            "scoreboard players add @s %s 1" % L["obj"],
            "scoreboard players add @s o_coins %d" % L["coins"],
            "scoreboard players add @s o_mxp %d" % L["mxp"],
            "give @s %s 1 0" % L["item"],
            "tellraw @s " + msg,
            "playsound dig.stone @s ~ ~ ~ 1 %s" % L["pitch"],
            "scoreboard players set @s o_orncd %d" % ORE_CD,
            # the ore block is restored last of the detect lines (the restore must come after every payout line)
            "setblock %d %d %d %s 0" % (x, y, z, L["block"]),
        ):
            A(det + cmd)
        # marker clear: unconditional, outside the detect chain (the block is no longer air after the restore)
        A("scoreboard players set @a[scores={o_orn=%d}] o_orn 0" % idx)
    A("# ---- Deepworks Workbench prompt (camp 12 101 8): repeats every 8 s while a started player stands nearby ----")
    pr = "@a[scores={o_on=1,o_prompt=..0},x=%d,y=%d,z=%d,r=3]" % WORKBENCH
    A(ex1(pr, "tellraw @s " + rt("§6Deepworks Workbench §7and mine entrance. Smith gear from ore and coins. ",
                                  btn("§6[Workbench]", "/function grove/craft"), " ",
                                  btn("§e[Achievements]", "/function grove/achievements"), " §8(/function grove/craft)")))
    A(ex1(pr, "scoreboard players set @s o_prompt 160"))
    A("# ---- Skill perks: 2 per skill, unlocked by the use counter (o_sl / o_sm / o_bn / o_rd); flags o_pk1..o_pk8 ----")
    for flag, use, at, skill, name, effect in PERKS:
        sel = "@a[scores={o_on=1,%s=0,%s=%d..}]" % (flag, use, at)
        A(ex1(sel, "tellraw @s " + rt("§d[Perk unlocked] §f%s: §d%s§f - %s. §7Shown in §a/function grove/skills§7 and the guide." % (skill, name, effect))))
        A(ex1(sel, "playsound random.levelup @s ~ ~ ~ 1 1.5"))
        A(ex1(sel, "scoreboard players set @s %s 1" % flag))
    A("# ---- Achievements: 10 one-time achievements; each pays 1 Deepworks Seal (gold_ingot) and adds 1 to o_acnt ----")
    for ach in ACHIEVEMENTS:
        for cond in ach["conds"]:
            sel = "@a[scores={o_on=1,%s=0,%s}]" % (ach["obj"], cond)
            A(ex1(sel, "give @s gold_ingot 1 0"))
            A(ex1(sel, "scoreboard players add @s o_acnt 1"))
            A(ex1(sel, "tellraw @s " + rt("§6[Achievement] §e" + ach["name"] + "§f - " + ach["desc"] + "! §7Reward: §e1 Deepworks Seal§7. §8Total: ",
                                          sc("o_acnt"), "/%d" % ACHIEVEMENT_COUNT)))
            A(ex1(sel, "playsound random.levelup @s ~ ~ ~ 1 1.45"))
            A(ex1(sel, "scoreboard players set @s %s 1" % ach["obj"]))
    return t


# ---------------------------------------------------------------------------
# Deepworks Workbench: menu + six recipes (player-run; each checks materials and coins,
# refuses cleanly when short, and pays/deducts through a scratch flag so one click can
# never pay twice or deduct twice)
# ---------------------------------------------------------------------------
def craft_fn():
    m = []
    A = m.append
    A("tellraw @s " + rt(sep("§6§lDeepworks Workbench")))
    A("tellraw @s " + rt("§7\"Ore in, gear out.\" §8| §eCoins: §f", sc("o_coins"), " §8| §7Duskiron: §f", sc("o_dusk"),
                         " §8| §eGildstone: §f", sc("o_gild"), " §8| §bStarstone: §f", sc("o_star"),
                         " §8| §7Blade tier: §f", sc("o_tier")))
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")))
    A("tellraw @s " + rt("§7Mine ore in the §6Deepworks§7 (covered stair at the south-east of camp, 10 101 10..12). Deeper layers pay more: ",
                         "§7shallow y 86 Duskiron (iron ore) → mid y 78 Gildstone (gold ore) → deep y 70 Starstone (diamond ore)."))
    A("tellraw @s " + rt(btn("§a[Tier 1 -> 2: Groveborn Blade] §7- 2 Duskiron + 40 coins", "/function grove/craft/tier2"), " ",
                         btn("§6[Tier 2 -> 3: Sandreaver] §7- 2 Duskiron + 2 Gildstone + 120 coins", "/function grove/craft/tier3")))
    A("tellraw @s " + rt(btn("§b[Tier 3 -> 4: Rimecleaver] §7- 2 Gildstone + 3 Starstone + 180 coins", "/function grove/craft/tier4"), " ",
                         btn("§e[Deepforge Cuirass] §7- 4 Duskiron + 2 Gildstone + 100 coins", "/function grove/craft/cuirass")))
    A("tellraw @s " + rt(btn("§b[Deepcore Pickaxe] §7- 2 Duskiron + 1 Starstone + 80 coins", "/function grove/craft/pickaxe"), " ",
                         btn("§6[Upgrade: Deepglow Lantern Kit] §7- 2 Gildstone + 1 Starstone + 90 coins", "/function grove/craft/deepglow")))
    A("tellraw @s " + rt("§7Blade upgrades replace your main-hand item and unlock Frost Rend at tier 4. Deepforge Cuirass goes to your chest slot; Deepcore Pickaxe goes to your main hand. ",
                         "§7The Deepglow upgrade is one-time and needs Skadi's §6Frostlight Lantern Kit§7 first (Borea, 60 coins). Every recipe checks materials and coins and refuses with a message when short."))
    A("tellraw @s " + rt(btn("§e[Achievements]", "/function grove/achievements"), " ",
                         btn("§d[Field Guide]", "/function grove/guide"), " ",
                         btn("§b[Menu]", "/function grove/menu")))
    return m


def _craft_fn(title, mats, coins, body, msg, gate="", extra=None, after=None):
    """Build one workbench recipe.

    mats: [(objective, amount, what, hint)]; coins: int; body: command strings; msg: success rawtext;
    gate: extra score conditions required for the whole recipe (e.g. one-time upgrade flags);
    extra: pre-built refusal lines (ex1 strings) shown before the generic short checks;
    after: pre-built ex1 strings run while the scratch flag o_crf=1 (tier / one-time flags).
    """
    lines = []
    A = lines.append
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt(START_MSG)))
    for e in (extra or []):
        A(e)
    g = (gate + ",") if gate else ""
    cost_text = " + ".join("%d %s" % (amt, what) for _obj, amt, what, _hint in mats) + " + %d coins" % coins
    for obj, amt, what, hint in mats:
        A(ex1("@s[scores={o_on=1,%s%s=..%d}]" % (g, obj, amt - 1),
               "tellraw @s " + rt("§cNot enough %s. §7The %s§7 costs §e%s§7 - you have §e" % (what, title, cost_text),
                                  sc(obj), "§7. " + hint)))
    A(ex1("@s[scores={o_on=1,%so_coins=..%d}]" % (g, coins - 1),
           "tellraw @s " + rt("§cNot enough coins. §7The %s§7 costs §e%s§7 - you have §e" % (title, cost_text),
                              sc("o_coins"), "§7 coins.")))
    A("scoreboard players set @s o_crf 0")
    ok = "@s[scores={o_on=1,%s%s}]" % (g, ",".join("%s=%d.." % (obj, amt) for obj, amt, _w, _h in mats) + ",o_coins=%d.." % coins)
    for b in body:
        A(ex1(ok, b))
    A(ex1(ok, "tellraw @s " + rt(msg)))
    A(ex1(ok, "scoreboard players set @s o_crf 1"))
    for obj, amt, _what, _hint in mats:
        A(ex1("@s[scores={o_on=1,o_crf=1,%s=%d..}]" % (obj, amt), "scoreboard players remove @s %s %d" % (obj, amt)))
    A(ex1("@s[scores={o_on=1,o_crf=1,o_coins=%d..}]" % coins, "scoreboard players remove @s o_coins %d" % coins))
    A(ex1("@s[scores={o_on=1,o_crf=1}]", "scoreboard players add @s o_craft 1"))
    for e in (after or []):
        A(e)
    A(ex1("@s[scores={o_on=1,o_crf=1}]", "scoreboard players set @s o_crf 0"))
    return lines


def craft_tier2_fn():
    return _craft_fn(
        "§aGroveborn Blade§7 (tier 2)",
        [("o_dusk", 2, "Duskiron Ore", "Mine iron ore veins in the shallow layer (y 86) of the Deepworks.")],
        40,
        ["replaceitem entity @s slot.weapon.mainhand 0 iron_sword 1 0",
         "enchant @s unbreaking 3",
         "enchant @s sharpness 1"],
        "§a[Workbench] §fForged the §aGroveborn Blade§f (tier 2): main hand, Unbreaking III + Sharpness I.",
        after=[ex1("@s[scores={o_on=1,o_crf=1,o_tier=..1}]", "scoreboard players set @s o_tier 2")])


def craft_tier3_fn():
    return _craft_fn(
        "§6Sandreaver§7 (tier 3)",
        [("o_dusk", 2, "Duskiron Ore", "Mine iron ore veins in the shallow layer (y 86)."),
         ("o_gild", 2, "Gildstone Ore", "Mine gold ore veins in the mid layer (y 78).")],
        120,
        ["replaceitem entity @s slot.weapon.mainhand 0 diamond_axe 1 0",
         "enchant @s unbreaking 3",
         "enchant @s sharpness 2"],
        "§a[Workbench] §fForged §6Sandreaver§f (tier 3): main hand, Unbreaking III + Sharpness II.",
        after=[ex1("@s[scores={o_on=1,o_crf=1,o_tier=..2}]", "scoreboard players set @s o_tier 3")])


def craft_tier4_fn():
    return _craft_fn(
        "§bRimecleaver§7 (tier 4)",
        [("o_gild", 2, "Gildstone Ore", "Mine gold ore veins in the mid layer (y 78)."),
         ("o_star", 3, "Starstone", "Mine diamond ore veins in the deep layer (y 70).")],
        180,
        ["replaceitem entity @s slot.weapon.mainhand 0 netherite_axe 1 0",
         "enchant @s unbreaking 3",
         "enchant @s sharpness 3",
         "tag @s add orbis_skill_rend"],
        "§a[Workbench] §fForged the §bRimecleaver§f (tier 4): main hand, Unbreaking III + Sharpness III. Unlocked skill: §bFrost Rend§f.",
        after=[ex1("@s[scores={o_on=1,o_crf=1,o_tier=..3}]", "scoreboard players set @s o_tier 4")])


def craft_cuirass_fn():
    return _craft_fn(
        "§eDeepforge Cuirass§7 (chest armor)",
        [("o_dusk", 4, "Duskiron Ore", "Mine iron ore veins in the shallow layer (y 86)."),
         ("o_gild", 2, "Gildstone Ore", "Mine gold ore veins in the mid layer (y 78).")],
        100,
        ["replaceitem entity @s slot.armor.chest 0 diamond_chestplate 1 0"],
        "§a[Workbench] §fForged the §eDeepforge Cuirass§f: a deep-steel chest piece, now in your chest armor slot (replaces your previous chest piece).")


def craft_pickaxe_fn():
    return _craft_fn(
        "§bDeepcore Pickaxe§7 (tool)",
        [("o_dusk", 2, "Duskiron Ore", "Mine iron ore veins in the shallow layer (y 86)."),
         ("o_star", 1, "Starstone", "Mine diamond ore veins in the deep layer (y 70).")],
        80,
        ["replaceitem entity @s slot.weapon.mainhand 0 diamond_pickaxe 1 0",
         "enchant @s unbreaking 3",
         "enchant @s efficiency 3"],
        "§a[Workbench] §fForged the §bDeepcore Pickaxe§f: main hand, Unbreaking III + Efficiency III (replaces your previous main-hand item).")


def craft_deepglow_fn():
    gate = "o_deepglow=0,o_lightkit=1"
    extra = [
        ex1("@s[scores={o_on=1,o_deepglow=1}]", "tellraw @s " + rt("§bThe Deepglow upgrade is already yours. §7It is a one-time upgrade - nothing more to pay.")),
        ex1("@s[scores={o_on=1,o_deepglow=0,o_lightkit=0}]", "tellraw @s " + rt("§cYou do not own a Frostlight Lantern Kit. §7Buy the §6Frostlight Lantern Kit§7 from §bFrost Trader Skadi§7 in Borea (60 coins), then upgrade it here.")),
    ]
    return _craft_fn(
        "§6Deepglow Lantern Kit§7 (one-time lantern upgrade)",
        [("o_gild", 2, "Gildstone Ore", "Mine gold ore veins in the mid layer (y 78)."),
         ("o_star", 1, "Starstone", "Mine diamond ore veins in the deep layer (y 70).")],
        90,
        ["give @s lantern 8 0",
         "give @s torch 32 0",
         "effect @s night_vision 120 0 true"],
        "§a[Workbench] §fUpgraded your frostlight kit into a §6Deepglow Lantern Kit§f: 8 lanterns + 32 torches and Night Vision for 2 minutes. §7One-time upgrade.",
        gate=gate, extra=extra,
        after=[ex1("@s[scores={o_on=1,o_crf=1}]", "scoreboard players set @s o_deepglow 1")])


# ---------------------------------------------------------------------------
# grove/achievements - menu listing all 10 achievements, their state and the total
# ---------------------------------------------------------------------------
def achievements_fn():
    a = []
    A = a.append
    A("tellraw @s " + rt(sep("§6§lAchievements")))
    A("tellraw @s " + rt("§eUnlocked: §f", sc("o_acnt"), "§f/%d §7| §7Kills: §f" % ACHIEVEMENT_COUNT, sc("o_kills"),
                         " §8| §7Ore mined: §f", sc("o_mined"), " §8| §7Crafts: §f", sc("o_craft"),
                         " §8| §7Trades: §f", sc("o_trades"), " §8| §7Blade tier: §f", sc("o_tier")))
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")))
    for ach in ACHIEVEMENTS:
        A(ex1("@s[scores={%s=0}]" % ach["obj"],
               "tellraw @s " + rt("§8[ ] §7%s §8- %s §8(§7reward: 1 Deepworks Seal§8)" % (ach["name"], ach["desc"]))))
        A(ex1("@s[scores={%s=1}]" % ach["obj"],
               "tellraw @s " + rt("§a[+] §f%s §8- §7%s §8(seal claimed)" % (ach["name"], ach["desc"]))))
    A("tellraw @s " + rt("§7Each achievement pays §e1 Deepworks Seal§7 (gold ingot, named) once and adds 1 to your total. Total: §e",
                         sc("o_acnt"), "§7/%d. Checks run on the slow clock, never every tick." % ACHIEVEMENT_COUNT))
    A("tellraw @s " + rt(btn("§6[Workbench]", "/function grove/craft"), " ",
                         btn("§d[Field Guide]", "/function grove/guide"), " ",
                         btn("§b[Menu]", "/function grove/menu")))
    return a


def build_deep_functions():
    return {
        "grove/deep/tick": deep_tick_fn(),
        "grove/craft": craft_fn(),
        "grove/craft/tier2": craft_tier2_fn(),
        "grove/craft/tier3": craft_tier3_fn(),
        "grove/craft/tier4": craft_tier4_fn(),
        "grove/craft/cuirass": craft_cuirass_fn(),
        "grove/craft/pickaxe": craft_pickaxe_fn(),
        "grove/craft/deepglow": craft_deepglow_fn(),
        "grove/achievements": achievements_fn(),
    }
