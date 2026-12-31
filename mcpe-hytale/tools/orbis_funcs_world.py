"""Orbis Grove - start, menu, guide, camp, skills and mining function generators (part 2 of 3).

Uses the rawtext/execute helpers from orbis_funcs.py.
"""
from orbis_funcs import rt, btn, ex1, sep, sc, obj_add_lines


# ---------------------------------------------------------------------------
# start.mcfunction
# ---------------------------------------------------------------------------

def start_fn():
    s = []
    A = s.append
    A("# Orbis Grove - start / rebuild the Emerald Grove. Run as a player: /function grove/start")
    A("# World settings (chat feedback is silenced so functions do not spam the HUD)")
    A("gamerule sendCommandFeedback false")
    A("gamerule doMobSpawning false")
    A("gamerule keepInventory true")
    A("gamerule doWeatherCycle false")
    A("difficulty normal")
    A("time set day")
    A("weather clear")
    A("setworldspawn 0 101 7")
    A("")
    A("# Scoreboard objectives (all dummy; re-adding an existing objective fails harmlessly)")
    s.extend(obj_add_lines())
    A("")
    A("# Remove any previous Orbis entities (core, NPCs, mobs, wildlife) so the build stays clean")
    A("kill @e[family=orbis]")
    A("")
    A("# Clear the build volumes (each fill well under the 1.18 fill limit): zone 1 x -48..49, zone 2 x 52..126")
    A("fill -48 100 -16 -24 114 16 air")
    A("fill -23 100 -16 1 114 16 air")
    A("fill 2 100 -16 26 114 16 air")
    A("fill 27 100 -16 49 114 16 air")
    A("fill 52 100 -18 88 114 18 air")
    A("fill 89 100 -18 126 114 18 air")
    A("")
    A("# Platforms at y=100")
    A("fill -46 100 -14 14 100 14 grass 0")
    A("fill 15 100 -2 19 100 2 stonebrick 0")
    A("fill 20 100 -14 48 100 14 stonebrick 0")
    A("")
    A("# Paths and plaza")
    A("fill -35 100 -5 -29 100 5 stonebrick 1")
    A("fill -36 100 -1 14 100 1 cobblestone 0")
    A("fill -2 100 2 2 100 9 stonebrick 0")
    A("fill 21 100 -1 36 100 1 stonebrick 1")
    for x, z in ((-10, 0), (10, 0), (-22, 0), (-40, 0), (0, 8)):
        A("setblock %d 100 %d glowstone 0" % (x, z))
    A("")
    A("# Camp hub: campfire, seats, three roofed posts")
    A("setblock 0 100 2 campfire 0")
    A("setblock -2 101 2 log 0")
    A("setblock 2 101 2 log 0")
    A("# Elder pavilion (green canopy)")
    for x, z in ((-9, -9), (-1, -9), (-9, -2), (-1, -2)):
        A("fill %d 101 %d %d 102 %d log 0" % (x, z, x, z))
        A("setblock %d 103 %d glowstone 0" % (x, z))
    A("fill -10 104 -10 0 104 -1 planks 0")
    A("fill -9 105 -9 -1 105 -2 wool 13")
    A("# Trork Deserter shop (spruce roof, red cloth)")
    for x, z in ((3, -9), (8, -9), (3, -3), (8, -3)):
        A("fill %d 101 %d %d 102 %d log 1" % (x, z, x, z))
        A("setblock %d 103 %d glowstone 0" % (x, z))
    A("fill 2 104 -10 9 104 -2 planks 1")
    A("fill 3 105 -9 8 105 -3 wool 14")
    A("fill 4 101 -6 7 101 -6 planks 1")
    A("setblock 5 102 -6 wool 14")
    A("# Kweebec Scout watch post (white roof)")
    for x, z in ((-2, -11), (2, -11), (-2, -7), (2, -7)):
        A("fill %d 101 %d %d 102 %d log 0" % (x, z, x, z))
        A("setblock %d 103 %d glowstone 0" % (x, z))
    A("fill -3 104 -12 3 104 -6 wool 8")
    A("fill -2 105 -11 2 105 -7 wool 0")
    A("")
    A("# Camp trees (oak, canopy y=105..107)")
    for x, z in ((-11, -11), (11, -11), (-11, 11), (11, 11)):
        A("fill %d 101 %d %d 104 %d log 0" % (x, z, x, z))
        A("fill %d 105 %d %d 105 %d leaves 0" % (x - 2, z - 2, x + 2, z + 2))
        A("fill %d 106 %d %d 106 %d leaves 0" % (x - 1, z - 1, x + 1, z + 1))
        A("setblock %d 107 %d leaves 0" % (x, z))
    A("# Grove trees (spruce, taller, canopy y=107..109)")
    for x, z in ((-44, -11), (-43, 10), (-33, -12), (-32, 11), (-24, -10), (-23, 10)):
        A("fill %d 101 %d %d 106 %d log 1" % (x, z, x, z))
        A("fill %d 107 %d %d 107 %d leaves 1" % (x - 2, z - 2, x + 2, z + 2))
        A("fill %d 108 %d %d 108 %d leaves 1" % (x - 1, z - 1, x + 1, z + 1))
        A("setblock %d 109 %d leaves 1" % (x, z))
    A("")
    A("# Fences: outer perimeter of grove + camp, camp/grove border, bridge rails")
    A("fill -46 101 -14 14 101 -14 fence 0")
    A("fill -46 101 14 14 101 14 fence 0")
    A("fill -46 101 -13 -46 101 13 fence 0")
    A("fill 14 101 -13 14 101 13 fence 0")
    A("fill 14 101 -1 14 101 1 air")
    A("fill -14 101 -13 -14 101 13 fence 0")
    A("fill -14 101 -1 -14 101 1 air")
    A("fill 15 101 -2 19 101 -2 fence 0")
    A("fill 15 101 2 19 101 2 fence 0")
    A("# Invisible barrier layer at head height above every outer fence and bridge rail")
    A("fill -46 102 -14 14 102 -14 barrier 0")
    A("fill -46 102 14 14 102 14 barrier 0")
    A("fill -46 102 -13 -46 102 13 barrier 0")
    A("fill 14 102 -13 14 102 13 barrier 0")
    A("fill 14 102 -1 14 102 1 air")
    A("fill 15 102 -2 19 102 -2 barrier 0")
    A("fill 15 102 2 19 102 2 barrier 0")
    A("")
    A("# The Sunken Hall: floor, outer walls, roof, entrance")
    A("fill 20 101 -14 48 106 -14 stonebrick 0")
    A("fill 20 101 14 48 106 14 stonebrick 0")
    A("fill 20 101 -13 20 106 13 stonebrick 0")
    A("fill 48 101 -13 48 106 13 stonebrick 0")
    A("fill 20 101 -1 20 102 1 air")
    A("fill 20 107 -14 48 107 14 stonebrick 1")
    for x, z in ((23, -9), (23, 0), (23, 9), (33, -8), (33, 8), (40, 0), (45, -8), (45, 8)):
        A("setblock %d 107 %d glowstone 0" % (x, z))
    A("# Arena floor pattern and glowstone markers")
    A("fill 37 100 -3 43 100 3 polished_blackstone_bricks 0")
    A("fill 39 100 -1 41 100 1 stonebrick 3")
    for x, z in ((37, 0), (43, 0), (40, -3), (40, 3)):
        A("setblock %d 100 %d glowstone 0" % (x, z))
    A("# Dividing wall with the sealed gate (chiseled frame + cracked stone gate)")
    A("fill 30 101 -13 30 106 13 stonebrick 0")
    A("fill 30 101 -2 30 103 -2 stonebrick 3")
    A("fill 30 101 2 30 103 2 stonebrick 3")
    A("fill 30 103 -1 30 103 1 stonebrick 3")
    A("fill 30 101 -1 30 102 1 stonebrick 2")
    A("# Arena pillars with glowstone caps")
    for x, z in ((34, -9), (34, 9), (46, -9), (46, 9)):
        A("fill %d 101 %d %d 106 %d stonebrick 1" % (x, z, x, z))
        A("setblock %d 106 %d glowstone 0" % (x, z))
    A("")
    A("# Sands Wayfinder at the grove gate (west) + sandstone waystones marking the road to Howling Sands")
    A("fill -13 101 -2 -13 102 -2 sandstone 1")
    A("fill -13 101 2 -13 102 2 sandstone 1")
    A("setblock -13 103 -2 glowstone 0")
    A("setblock -13 103 2 glowstone 0")
    A("summon orbis:sands_wayfinder -12 101 -3")
    A("")
    A("# --- Zone 2: HOWLING SANDS (desert, x 52..126, z -18..18, walk y=101) ---")
    A("# Entrance road and desert floor")
    A("fill 52 100 -1 57 100 1 sandstone 0")
    A("fill 58 100 -10 76 100 10 sand 0")
    A("fill 77 100 -1 107 100 1 sandstone 1")
    A("fill 82 100 -14 106 100 14 sand 1")
    A("# Howling Sands camp: campfire, Sandsage Nara's pavilion (teal/orange awning), Hakim's stall")
    A("setblock 66 100 4 campfire 0")
    A("setblock 64 101 4 log 2")
    A("setblock 68 101 4 log 2")
    for x, z in ((61, -7), (67, -7), (61, -2), (67, -2)):
        A("fill %d 101 %d %d 102 %d sandstone 2" % (x, z, x, z))
        A("setblock %d 103 %d glowstone 0" % (x, z))
    A("fill 60 103 -8 68 103 -1 sandstone 0")
    A("fill 61 104 -7 67 104 -4 wool 1")
    A("fill 61 104 -3 67 104 -2 wool 4")
    for x, z in ((70, 1), (75, 1), (70, 6), (75, 6)):
        A("fill %d 101 %d %d 102 %d sandstone 2" % (x, z, x, z))
    A("setblock 70 103 1 glowstone 0")
    A("setblock 75 103 6 glowstone 0")
    A("fill 69 103 0 76 103 7 wool 4")
    A("fill 71 101 3 74 101 3 sandstone 1")
    A("setblock 72 102 3 wool 1")
    A("# Wastes: sandstone outcrops (cover for the skitters)")
    for x, z in ((84, -12), (95, -12), (90, 11), (103, -10)):
        A("fill %d 101 %d %d 101 %d sandstone 0" % (x, z, x + 1, z + 1))
    A("setblock 86 101 -12 sandstone 1")
    A("setblock 100 101 11 sandstone 1")
    A("# Dune Arena: sandstone floor, red-sandstone centre, pillars, and the sealed Sun Gate at x=108")
    A("fill 108 100 -10 124 100 10 sandstone 1")
    A("fill 114 100 -2 118 100 2 red_sandstone 2")
    A("fill 108 101 -2 108 102 -2 sandstone 2")
    A("fill 108 101 2 108 102 2 sandstone 2")
    A("fill 108 103 -2 108 103 2 sandstone 2")
    A("fill 108 101 -1 108 102 1 sandstone 2")
    for x, z in ((110, -8), (110, 8), (122, -8), (122, 8)):
        A("fill %d 101 %d %d 104 %d sandstone 0" % (x, z, x, z))
        A("setblock %d 104 %d glowstone 0" % (x, z))
    for x, z in ((112, 0), (120, 0)):
        A("setblock %d 100 %d glowstone 0" % (x, z))
    A("")
    A("# Invisible Grove Core (holds mob counts + boss state), the three zone-1 NPCs, zone-2 NPCs and zone-2 mobs")
    A("summon orbis:core 0 101 5")
    A("summon orbis:elder -5 101 -5")
    A("summon orbis:trork_deserter 5 101 -4")
    A("summon orbis:kweebec_scout 0 101 -9")
    A("summon orbis:sandsage_nara 64 101 -4")
    A("summon orbis:dune_trader 72 101 2")
    A("# Howling Sands population: 5 Sand Skitters, 2 Dune Brutes, 2 Dune Nomads")
    for x, z in ((84, -8), (90, -3), (87, 8), (96, 11), (100, -11)):
        A("summon orbis:sand_skitter %d 101 %d" % (x, z))
    for x, z in ((100, 4), (102, -6)):
        A("summon orbis:dune_brute %d 101 %d" % (x, z))
    for x, z in ((80, -9), (82, 9)):
        A("summon orbis:dune_nomad %d 101 %d" % (x, z))
    A("# Grove population: 5 Trork Scouts, 2 Trork Brutes, 2 Wild Beasts, 2 Kweebec Guards")
    for x, z in ((-21, -6), (-22, 5), (-29, -8), (-30, 7), (-39, 0)):
        A("summon orbis:trork_scout %d 101 %d" % (x, z))
    for x, z in ((-43, -3), (-35, 3)):
        A("summon orbis:trork_brute %d 101 %d" % (x, z))
    for x, z in ((-38, -8), (-37, 8)):
        A("summon orbis:wild_beast %d 101 %d" % (x, z))
    for x, z in ((-27, -3), (-27, 3)):
        A("summon orbis:kweebec_guard %d 101 %d" % (x, z))
    A("# Passive wildlife: 3 Grove Rabbits and 2 Meadow Fowl in camp, 2 Sunscale Skinks in the grove")
    for x, z in ((-7, 7), (7, 7), (-12, 5)):
        A("summon orbis:grove_rabbit %d 101 %d" % (x, z))
    for x, z in ((4, 6), (-5, 4)):
        A("summon orbis:meadow_fowl %d 101 %d" % (x, z))
    for x, z in ((-18, 4), (-19, -5)):
        A("summon orbis:sunscale_skink %d 101 %d" % (x, z))
    A("# Initialise the Grove Core scores (5 scouts / 2 brutes / 2 wild beasts / 7 critters, no boss;")
    A("# zone 2: 5 skitters / 2 brutes / 2 nomads, gate closed, Wyrm asleep. Counts equal prev counts so no delta payout)")
    core_init = {
        "o_cs": 5, "o_ps": 5, "o_cb": 2, "o_pb": 2, "o_cboss": 0, "o_ds": 0, "o_db": 0,
        "o_breq": 0, "o_bact": 0, "o_adds": 0, "o_addcd": 100, "o_slow": 4,
        "o_wb": 2, "o_pw": 2, "o_dw": 0, "o_cc": 7, "o_pc": 7, "o_dc": 0,
        "o_dq": 0, "o_zp": 0, "o_zks": 5, "o_zps": 5, "o_zb": 2, "o_zn": 2,
        "o_zds": 0, "o_zw": 0, "o_zwst": 0,
    }
    for obj, val in core_init.items():
        A("scoreboard players set @e[type=orbis:core] %s %d" % (obj, val))
    A("")
    A("# Player setup: new players get the starter kit; existing players keep their progress")
    A("scoreboard players add @s o_on 0")
    A("# v1.1 -> v1.2 update: create missing zone-2 scores with 0 (existing scores are never reset)")
    for obj in ("o_zq", "o_zsh", "o_zfw", "o_z2", "o_zws", "o_zwc", "o_zkc", "o_ws"):
        A("scoreboard players add @s %s 0" % obj)
    newp = "execute @s[scores={o_on=0}] ~ ~ ~ "
    init_vals = [("o_quest", 1), ("o_coins", 20), ("o_tokens", 0), ("o_shards", 0), ("o_combat", 1),
                 ("o_cxp", 0), ("o_mining", 1), ("o_mxp", 0), ("o_cdslash", 0), ("o_cdslam", 0),
                 ("o_cdboon", 0), ("o_cdmine", 0), ("o_hud", 0), ("o_prompt", 0),
                 ("o_hunt", 0), ("o_hk", 0),
                 ("o_zq", 0), ("o_zsh", 0), ("o_zfw", 0), ("o_z2", 0), ("o_zws", 0),
                 ("o_zwc", 0), ("o_zkc", 0), ("o_ws", 0)]
    for obj, val in init_vals:
        A(newp + "scoreboard players set @s %s %d" % (obj, val))
    A(newp + "tag @s add orbis_skill_slash")
    A(newp + "replaceitem entity @s slot.weapon.mainhand 0 diamond_sword 1 0")
    A(newp + "enchant @s unbreaking 3")
    A(newp + "give @s stone_pickaxe 1 0")
    A(newp + "give @s bread 4 0")
    A(newp + "give @s book 1 0")
    A(newp + "scoreboard players set @s o_seen 1")
    A("scoreboard players set @s o_on 1")
    A("tp @s 0 101 7 180 0")
    A("title @s title §2Emerald Grove")
    A("title @s subtitle §7Zone 1 - Orbis")
    A("tellraw @s " + rt("§6§lWelcome to Orbis Grove!\n",
                         "§fYour §bOrbis Blade§f, a pickaxe, a §dGrove Guide §fbook and §e20 coins §fare yours.\n",
                         "§7Quest 1: talk to §eElder Kweebec §7by the campfire. The §aKweebec Scout §7has a hunting side quest.\n",
                         "§6Zone 2 - Howling Sands: §ftalk to the §bSands Wayfinder §7at the grove gate (west, x -12), or type §a/function grove/travel/sands§f. Return with §a/function grove/travel/camp§f.\n",
                         "§7The actionbar shows coins, levels and your current task. Type §a/function grove/menu§7 for stats and help.\n",
                         btn("§b[Menu]", "/function grove/menu"), " ",
                         btn("§d[Field Guide]", "/function grove/guide"), " ",
                         btn("§b[Skills]", "/function grove/skills")))
    A("playsound random.levelup @s ~ ~ ~ 1 1.1")
    return s


# ---------------------------------------------------------------------------
# Menu / guide / camp / skills
# ---------------------------------------------------------------------------

def menu_fn():
    m = []
    A = m.append
    A("tellraw @s " + rt(sep("§6§lOrbis Grove")))
    A("tellraw @s " + rt("§eCoins: §f", sc("o_coins"), " §8| §eTokens: §f", sc("o_tokens"),
                         " §8| §6Ember Shards: §f", sc("o_shards")))
    A("tellraw @s " + rt("§cCombat Lv §f", sc("o_combat"), " §8(§7", sc("o_cxp"), "§7/5 XP) §8| §bMining Lv §f",
                         sc("o_mining"), " §8(§7", sc("o_mxp"), "§7/4 XP)"))
    A("tellraw @s " + rt("§7Started: §f", sc("o_on"), " §8| §7Quest step: §f", sc("o_quest"),
                         " §8| §6Sands step: §f", sc("o_zq"), " §8| §6Sun Shards: §f", sc("o_zsh")))
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7You have not started the adventure yet. ",
                                                     btn("§a[Begin Adventure]", "/function grove/start"))))
    quests = {
        1: rt("§6Quest 1: §fTalk to §eElder Kweebec §fby the campfire."),
        2: rt("§6Quest 2: §fSlay all §c5 Trork Scouts §fin the western grove."),
        3: rt("§6Quest 3: §fGather §68 Ember Shards§f (you have §e", sc("o_shards"), "§f/8)."),
        4: rt("§6Quest 4: §fEnter the §cSunken Hall §feast of camp, across the bridge."),
        5: rt("§6Quest 5: §fDefeat §4Varthen, Grove Warden§f in the Sunken Hall!"),
        6: rt("§aQuest complete: §fthe Emerald Grove is saved! Varthen has fallen."),
    }
    for q, line in quests.items():
        A(ex1("@s[scores={o_on=1,o_quest=%d}]" % q, "tellraw @s " + line))
    A("tellraw @s " + rt("§7Tip: §f", btn("§b[Skills]", "/function grove/skills"), " ",
                         btn("§d[Field Guide]", "/function grove/guide"), " ",
                         btn("§a[Return to Camp]", "/function grove/camp"), " ",
                         btn("§6[Travel: Howling Sands]", "/function grove/travel/sands"), " ",
                         btn("§e[NPC: Elder]", "/function grove/npc/elder"), " ",
                         btn("§6[Shop]", "/function grove/npc/shop")))
    A("tellraw @s " + rt("§6Zone 2 - Howling Sands: §7talk to the §6Sands Wayfinder §7at the grove gate (west, x -12, z -3), then explore the desert camp. ",
                         btn("§6[Travel: Howling Sands]", "/function grove/travel/sands"), " ",
                         btn("§d[Field Guide]", "/function grove/guide")))
    return m


def guide_fn():
    g = []
    A = g.append
    A("tellraw @s " + rt(sep("§6§lOrbis Field Guide")))
    A("tellraw @s " + rt("§eStory: §fThe Emerald Grove of Orbis is waking. Elder Kweebec needs a Warden: cull the Trork warband, gather Ember Shards, enter the Sunken Hall and defeat Varthen, the Grove Warden."))
    A("tellraw @s " + rt("§eQuest chain (zone 1):\n§f1) Talk to §eElder Kweebec§f (green roof, left of the campfire).\n§f2) Slay §c5 Trork Scouts§f in the western grove.\n§f3) Gather §68 Ember Shards§f - Scouts carry 1, Brutes carry 2.\n§f4) Enter the §cSunken Hall§f east of camp, across the bridge.\n§f5) Defeat §4Varthen, Grove Warden§f. Reward: coins, tokens, §fWarden's Edge§f (named sword)."))
    A("tellraw @s " + rt("§6Zone 2 - Howling Sands (desert, east of the grove):§r §fTalk to the §6Sands Wayfinder §fat the grove gate (west, x -12, z -3) or tap ",
                         btn("§6[Travel: Howling Sands]", "/function grove/travel/sands"),
                         " §7(/function grove/travel/sands). Return with ", btn("§a[Return to Camp]", "/function grove/travel/camp"), " §7(/function grove/travel/camp)."))
    A("tellraw @s " + rt("§6Howling Sands chain (camp at Howling Sands, NPCs Sandsage Nara and Dune Trader Hakim):\n§f1) §eNara§f: accept, slay the §c5 Sand Skitters§f in the wastes, return and turn in (coins + Combat XP).\n§f2) Gather §68 Sun Shards§f - each Sand Skitter pays one. Ask Nara to §6[send more skitters]§f, then turn in for the §6Sun Key§f.\n§f3) Walk to the §6Sun Gate§f at the Dune Arena (east) with the Sun Key: the gate opens and §eThe Dune Wyrm§f awakens.\n§f4) Defeat the Wyrm, then report to Nara: one-time first-kill reward, weaker repeat reward. §7Her [Re-arm] button lets you fight it again."))
    A("tellraw @s " + rt("§6Howling Sands shop (Hakim, prices above zone 1): §fSandreaver §7(tier-3 blade, 240 coins)§f, Sunstring Bow §7(150 coins + 32 arrows)§f, Dunehide Chestguard §7(armor piece, 140)§f, Duneberry Tonic §7(desert tonic, 35)§f, Wyrmfang §7(3 Wyrm Scales + 100 coins, upgrade)§f. §7Dune Nomads in the wastes barter: 3 Sun Shards for 25 coins (/function grove/sands/trade)."))
    A("tellraw @s " + rt("§eControls: §fMove with the left stick or pad and look with the right side of the screen. Tap or hold to mine and attack. Chat buttons run commands for you - tap §a[Talk to Elder]§7, §6[Shop]§7, §a[Talk to Scout]§7 or a skill button, or type the command shown in gray. No key binds or mods are needed."))
    A("tellraw @s " + rt("§eWhere to go (camp hub at 0, 101, 7):\n§f• §eElder Kweebec§f - green canopy, left of the campfire (-5, -5). Main quest.\n§f• §cTrork Deserter§f - spruce roof with red cloth, right of the campfire (5, -4). Shop and token forge.\n§f• §aKweebec Scout§f - white watch post, north of the campfire (0, -9). Repeatable hunting quest.\n§f• §6Ember Vein§f - glowing boulder south-west of camp (-10, 9). Mine it for coins and Mining XP.\n§f• §aEmerald Grove§f - west gate (x -14). Trork and Wild Beasts live there.\n§f• §cSunken Hall§f - east across the bridge (x 20+). Varthen waits inside."))
    A("tellraw @s " + rt("§eGrove Guide: §fYou get the §dGrove Guide§f book at the start. It holds no pages on 1.18.12, so read the guide here: type §a/function grove/guide§f any time or tap ", btn("§d[Read Grove Guide]", "/function grove/guide"), "§f. Lost it? The Trork Deserter gives a free spare."))
    A("tellraw @s " + rt("§eCamp life: §fGrove Rabbits, Meadow Fowl and Sunscale Skinks live around camp and the grove. They drop Emerald Coins plus §fCottontail Pelts§7, §fGrove Plumes§7 and §fSpeckled Eggs§7. The §aKweebec Scout §fgives a repeatable hunt: slay §c3 Wild Beasts§f for §e25 coins§f and §c3 Combat XP§f, then return to him to turn it in."))
    A("tellraw @s " + rt("§eFor sale (Trork Deserter): §fOrbis Blade §7(80)§f, Groveborn Blade §7(120, tier 2)§f, Trork Club §7(60)§f, Kweebec Charm §7(80)§f, Golden Apple §7(15)§f, Cooked Beef x4 §7(8)§f, Grove Stew §7(20, heals)§f, Swiftroot Bite §7(15, Speed II 30 s)§f, Campfire Kit §7(25)§f. Tokens temper blades. Coins come from quests, the Ember Vein, wildlife and hunts."))
    A("tellraw @s " + rt("§eSkills: §fOrbis Slash §7(Orbis Blade, free)§f, §6Trork Slam §7(Trork Club)§f, §aNature's Boon §7(Kweebec Charm)§f. Each has a cooldown and a chat button. Combat XP comes from Trork, Wild Beasts and hunts; Mining XP comes from the Ember Vein."))
    A("tellraw @s " + rt("§eCommands: §f/function grove/start, /function grove/menu, /function grove/guide, /function grove/skills, /function grove/npc/elder, /function grove/npc/shop, /function grove/npc/scout, /function grove/mine, /function grove/camp, /function grove/restock, /function grove/reset. Skills: /function grove/skills/slash, /function grove/skills/slam, /function grove/skills/boon. Zone 2: /function grove/travel/sands, /function grove/travel/camp, /function grove/npc/wayfinder, /function grove/sands/npc/nara, /function grove/sands/npc/hakim, /function grove/sands/trade."))
    A("tellraw @s " + rt("§eGood to know: §7Minecraft 1.18.12 has no boss bar command, so Varthen's banner is on the actionbar. If you fall or get stuck, run §f/function grove/start§7 - your quest, coins, gear and levels are kept."))
    A("tellraw @s " + rt(btn("§a[Menu]", "/function grove/menu"), " ", btn("§b[Skills]", "/function grove/skills"),
                         " ", btn("§a[Return to Camp]", "/function grove/camp")))
    return g


def camp_fn():
    return [
        ex1("@s[scores={o_on=1}]", "tp @s 0 101 7 180 0"),
        ex1("@s[scores={o_on=1}]", "tellraw @s " + rt("§7You return to the camp.")),
        ex1("@s[scores={o_on=1}]", "playsound random.orb @s ~ ~ ~ 1 1.2"),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
    ]


def skills_fn():
    return [
        "tellraw @s " + rt(sep("§6§lSkills"), "\n§7Tap a skill or type its command. Cooldowns apply."),
        "tellraw @s " + rt(btn("§b[Orbis Slash]", "/function grove/skills/slash"),
                           " §7- Instant Damage II burst in 6 blocks, 7 s cooldown §8(Orbis Blade, starter)"),
        "tellraw @s " + rt(btn("§6[Trork Slam]", "/function grove/skills/slam"),
                           " §7- Instant Damage III burst in 5 blocks + Resistance, 12 s cooldown §8(Trork Club, shop)"),
        "tellraw @s " + rt(btn("§a[Nature's Boon]", "/function grove/skills/boon"),
                           " §7- heal + regeneration + absorption, 20 s cooldown §8(Kweebec Charm, shop)"),
        "tellraw @s " + rt("§7Commands: §f/function grove/skills/slash §7| §f/function grove/skills/slam §7| §f/function grove/skills/boon\n",
                           btn("§e[Menu]", "/function grove/menu"), " ", btn("§d[Field Guide]", "/function grove/guide")),
    ]


def _skill_fn(tag, cd_obj, cd_ticks, locked_msg, recharge_msg, cast_cmd, cast_lines, ok_msg):
    """Build a player-run skill function. State checks come first; cooldown is set last."""
    lines = []
    A = lines.append
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")))
    A(ex1("@s[tag=!%s,scores={o_on=1}]" % tag, "tellraw @s " + rt(locked_msg)))
    A(ex1("@s[tag=%s,scores={o_on=1,%s=1..}]" % (tag, cd_obj), "tellraw @s " + rt(recharge_msg)))
    ok = "@s[tag=%s,scores={o_on=1,%s=..0}]" % (tag, cd_obj)
    for cmd in cast_cmd:
        A(ex1(ok, cmd))
    A(ex1(ok, "tellraw @s " + rt(ok_msg)))
    A(ex1(ok, "scoreboard players set @s %s %d" % (cd_obj, cd_ticks)))
    return lines


def slash_fn():
    return _skill_fn(
        "orbis_skill_slash", "o_cdslash", 140,
        "§cYou have not learned Orbis Slash yet.",
        "§7Orbis Slash is still recharging.",
        ["effect @e[family=monster,r=6] instant_damage 1 1 true",
         "particle minecraft:critical_hit_emitter ~ ~1 ~",
         "playsound mob.ravager.bite @s ~ ~ ~ 1 1.2"],
        None, "§b>> §fOrbis Slash! §7(Instant Damage II to monsters within 6 blocks)")


def slam_fn():
    return _skill_fn(
        "orbis_skill_slam", "o_cdslam", 240,
        "§cYou have not learned Trork Slam. §7Buy the §6Trork Club §7from the Trork Deserter (60 coins).",
        "§7Trork Slam is still recharging.",
        ["effect @e[family=monster,r=5] instant_damage 1 2 true",
         "effect @s resistance 4 0 true",
         "particle minecraft:explosion_manual ~ ~ ~",
         "playsound mob.ravager.roar @s ~ ~ ~ 1 1.3"],
        None, "§6>> §fTrork Slam! §7(Instant Damage III in 5 blocks + brief Resistance)")


def boon_fn():
    return _skill_fn(
        "orbis_skill_boon", "o_cdboon", 400,
        "§cYou have not learned Nature's Boon. §7Buy the §aKweebec Charm §7from the Trork Deserter (80 coins).",
        "§7Nature's Boon is still recharging.",
        ["effect @s instant_health 1 1 true",
         "effect @s regeneration 6 1 true",
         "effect @s absorption 12 1 true",
         "particle minecraft:heart_particle ~ ~1 ~",
         "playsound note.pling @s ~ ~ ~ 1 1.4"],
        None, "§a>> §fNature's Boon! §7(Wounds healed, regeneration and absorption granted)")


def mine_fn():
    near = "@s[x=-10,y=101,z=9,r=4,scores={o_on=1,"
    return [
        ex1(near + "o_cdmine=1..}]", "tellraw @s " + rt("§7The Ember Vein is cooling down...")),
        ex1(near + "o_cdmine=..0}]", "scoreboard players add @s o_mxp 1"),
        ex1(near + "o_cdmine=..0}]", "scoreboard players add @s o_coins 2"),
        ex1(near + "o_cdmine=..0}]", "particle minecraft:critical_hit_emitter ~ ~1 ~"),
        ex1(near + "o_cdmine=..0}]", "playsound dig.stone @s ~ ~ ~ 1 1.1"),
        ex1(near + "o_cdmine=..0}]", "tellraw @s " + rt("§6>> §fYou strike the Ember Vein: §e+2 coins§7, §b+1 Mining XP§7.")),
        ex1(near + "o_cdmine=..0}]", "scoreboard players set @s o_cdmine 30"),
        ex1("@s[scores={o_on=1,o_cdmine=..0},x=-10,y=101,z=9,rm=5]",
            "tellraw @s " + rt("§cStand next to the glowing Ember Vein boulder at the south-west of camp.")),
    ]
