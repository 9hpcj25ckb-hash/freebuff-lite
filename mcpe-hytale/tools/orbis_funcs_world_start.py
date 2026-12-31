"""Orbis Grove - start.mcfunction generator (part 2a of 3)."""
from orbis_funcs import rt, btn, ex1, sep, sc, obj_add_lines
from orbis_funcs_deep import mine_build_lines, NEW_SCORES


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
    for x, z in ((-11, -11), (11, -11), (-11, 11), (-8, 12)):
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
    A("fill 39 100 -1 41 100 1 packed_ice 0")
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
    A("# v1.3 dungeon rework - 5 rooms: entrance (20..25), north + south side rooms (z -13..-5 / 5..13), key room (27..29), arena (31..47)")
    A("# Wall x=26 with doorway to the key room (z -1..1)")
    A("fill 26 101 -13 26 106 13 stonebrick 0")
    A("fill 26 101 -1 26 102 1 air")
    A("# North side room: wall z=-4 with doorway at x 22..23")
    A("fill 20 101 -4 25 106 -4 stonebrick 0")
    A("fill 22 101 -4 23 102 -4 air")
    A("# South side room: wall z=4 with doorway at x 22..23")
    A("fill 20 101 4 25 106 4 stonebrick 0")
    A("fill 22 101 4 23 102 4 air")
    A("# Side-room chests (claimed once per player after the room pack dies) and interior glowstone at y=106")
    A("setblock 22 101 -11 chest 0")
    A("setblock 22 101 11 chest 0")
    for x, z in ((22, -9), (22, 9), (28, 0), (36, 0), (44, 0)):
        A("setblock %d 106 %d glowstone 0" % (x, z))
    A("")
    s.extend(mine_build_lines())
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
    A("# --- Zone 3: BOREA (cold highland north of the Grove, x -24..24, z -74..-32, walk y=101; gate sphere centre 0,101,-52 r=34) ---")
    A("# Clear the two build volumes, lay snow, packed-ice road (x -1..1) and camp plaza")
    A("fill -24 100 -74 0 110 -32 air")
    A("fill 1 100 -74 24 110 -32 air")
    A("fill -24 100 -74 24 100 -32 snow 0")
    A("fill -1 100 -74 1 100 -32 packed_ice 0")
    A("fill -8 100 -42 8 100 -34 packed_ice 0")
    A("# Frozen pond, stone outcrops with snow caps.")
    A("fill 12 100 -66 18 100 -60 ice 0")
    for x, z in ((-18, -70), (-12, -48), (-20, -36), (10, -64), (18, -36)):
        A("fill %d 101 %d %d 102 %d stone 0" % (x, z, x + 1, z + 1))
        A("setblock %d 102 %d stone 0" % (x, z))
        A("setblock %d 103 %d snow_layer 0" % (x, z))
    for x, z in ((-22, -54), (-21, -66), (22, -48)):
        A("fill %d 101 %d %d 104 %d packed_ice 0" % (x, z, x, z))
    A("# Rim walls: 2-high packed ice around all four edges of Borea")
    A("fill -24 101 -74 24 102 -74 packed_ice 0")
    A("fill -24 101 -32 24 102 -32 packed_ice 0")
    A("fill -24 101 -73 -24 102 -33 packed_ice 0")
    A("fill 24 101 -73 24 102 -33 packed_ice 0")
    A("# Snow spruces (trunk y=101..104, canopy y=105..107)")
    for x, z in ((-20, -50), (-19, -40), (-18, -68), (18, -56), (21, -70), (14, -42)):
        A("fill %d 101 %d %d 104 %d log 1" % (x, z, x, z))
        A("fill %d 105 %d %d 105 %d leaves 1" % (x - 2, z - 2, x + 2, z + 2))
        A("fill %d 106 %d %d 106 %d leaves 1" % (x - 1, z - 1, x + 1, z + 1))
        A("setblock %d 107 %d leaves 1" % (x, z))
    A("# Borea camp: campfire at (0,-38), entrance waystones, Yrsa's blue tent (west) and Skadi's ice-blue awning (east)")
    A("setblock 0 100 -38 campfire 0")
    A("setblock -2 101 -38 log 1")
    A("setblock 2 101 -38 log 1")
    A("fill -3 101 -34 -3 102 -34 packed_ice 0")
    A("fill 3 101 -34 3 102 -34 packed_ice 0")
    for x, z in ((-7, -43), (-1, -43), (-7, -37), (-1, -37)):
        A("fill %d 101 %d %d 102 %d log 1" % (x, z, x, z))
    A("fill -8 103 -44 0 103 -36 wool 11")
    A("fill -8 103 -43 0 103 -43 wool 0")
    for x, z in ((2, -43), (8, -43), (2, -37), (8, -37)):
        A("fill %d 101 %d %d 102 %d log 1" % (x, z, x, z))
    A("fill 1 103 -44 9 103 -36 wool 12")
    A("fill 1 103 -43 9 103 -43 wool 0")
    A("fill 2 101 -38 6 101 -38 planks 1")
    A("setblock 4 102 -38 packed_ice 0")
    A("# Borea NPCs: Frostsage Yrsa (quests) west, Frost Trader Skadi (shop) east")
    A("summon orbis:frostsage_yrsa -4 101 -40")
    A("summon orbis:frost_trader 4 101 -40")
    A("# Borea population: 5 Frost Leapers, 2 Ice Wardens, 2 Snow Striders (all inside the gate sphere)")
    for x, z in ((-12, -56), (10, -58), (-6, -66), (14, -68), (2, -71)):
        A("summon orbis:frost_leaper %d 101 %d" % (x, z))
    for x, z in ((-16, -64), (16, -54)):
        A("summon orbis:ice_warden %d 101 %d" % (x, z))
    for x, z in ((-14, -46), (12, -44)):
        A("summon orbis:snow_strider %d 101 %d" % (x, z))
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
        # v1.3: zone 3 (Borea) + Sunken Hall dungeon state
        "o_z3p": 0, "o_zfl": 5, "o_zfp": 5, "o_zfd": 0, "o_ziw": 2, "o_zss": 2,
        "o_dgp": 0, "o_door": 0, "o_dwv": 0, "o_dgact": 0, "o_dl": 0, "o_di": 0,
        "o_dpl": 0, "o_dpi": 0, "o_dk": 0, "o_p1": 0, "o_p2": 0,
    }
    for obj, val in core_init.items():
        A("scoreboard players set @e[type=orbis:core] %s %d" % (obj, val))
    A("")
    A("# Player setup: new players get the starter kit; existing players keep their progress")
    A("scoreboard players add @s o_on 0")
    A("# v1.1 -> v1.2 update: create missing zone-2 scores with 0 (existing scores are never reset)")
    for obj in ("o_zq", "o_zsh", "o_zfw", "o_z2", "o_zws", "o_zwc", "o_zkc", "o_ws"):
        A("scoreboard players add @s %s 0" % obj)
    A("# v1.2 -> v1.3 update: create missing zone-3 and dungeon scores with 0 (existing scores are never reset)")
    for obj in ("o_z3q", "o_fm", "o_fkey", "o_z3", "o_z3c", "o_wh", "o_cdrend", "o_wkc", "o_dgc",
                "o_dg", "o_dfc", "o_dc1", "o_dc2", "o_dwk"):
        A("scoreboard players add @s %s 0" % obj)
    A("# v1.3 -> v1.4 update: create missing Deepworks scores with 0 (existing scores are never reset)")
    for obj in NEW_SCORES:
        A("scoreboard players add @s %s 0" % obj)
    newp = "execute @s[scores={o_on=0}] ~ ~ ~ "
    init_vals = [("o_quest", 1), ("o_coins", 20), ("o_tokens", 0), ("o_shards", 0), ("o_combat", 1),
                 ("o_cxp", 0), ("o_mining", 1), ("o_mxp", 0), ("o_cdslash", 0), ("o_cdslam", 0),
                 ("o_cdboon", 0), ("o_cdmine", 0), ("o_hud", 0), ("o_prompt", 0),
                 ("o_hunt", 0), ("o_hk", 0),
                 ("o_zq", 0), ("o_zsh", 0), ("o_zfw", 0), ("o_z2", 0), ("o_zws", 0),
                 ("o_zwc", 0), ("o_zkc", 0), ("o_ws", 0),
                 ("o_z3q", 0), ("o_fm", 0), ("o_fkey", 0), ("o_z3", 0), ("o_z3c", 0), ("o_wh", 0),
                 ("o_cdrend", 0), ("o_wkc", 0), ("o_dgc", 0), ("o_dg", 0), ("o_dfc", 0),
                 ("o_dc1", 0), ("o_dc2", 0), ("o_dwk", 0),
                 ("o_dusk", 0), ("o_gild", 0), ("o_star", 0), ("o_mined", 0), ("o_orn", 0), ("o_orncd", 0),
                 ("o_crf", 0), ("o_craft", 0), ("o_tier", 1), ("o_trades", 0), ("o_lightkit", 0), ("o_deepglow", 0),
                 ("o_sl", 0), ("o_sm", 0), ("o_bn", 0), ("o_rd", 0),
                 ("o_pk1", 0), ("o_pk2", 0), ("o_pk3", 0), ("o_pk4", 0), ("o_pk5", 0), ("o_pk6", 0), ("o_pk7", 0), ("o_pk8", 0),
                 ("o_kills", 0), ("o_vz2", 0), ("o_vz3", 0), ("o_acnt", 0),
                 ("o_a1", 0), ("o_a2", 0), ("o_a3", 0), ("o_a4", 0), ("o_a5", 0), ("o_a6", 0), ("o_a7", 0), ("o_a8", 0),
                 ("o_a9", 0), ("o_a10", 0)]
    for obj, val in init_vals:
        A(newp + "scoreboard players set @s %s %d" % (obj, val))
    A("# v1.4 tier backfill: finished players (quest 6) hold the tier-4 Warden's Edge; everyone else starts at tier 1")
    A("execute @s[scores={o_tier=..0,o_quest=..5}] ~ ~ ~ scoreboard players set @s o_tier 1")
    A("execute @s[scores={o_tier=..3,o_quest=6}] ~ ~ ~ scoreboard players set @s o_tier 4")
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
                         "§bZone 3 - Borea: §fagain the §bSands Wayfinder §7(pick §b[Travel: Borea]§f) or §a/function grove/travel/borea§f. §7Frostsage Yrsa's 3-step chain forges the §bFrost Key§f; Frost Trader Skadi sells frost gear.\n",
                         "§bSunken Hall rework: §f5 rooms east of camp - two side rooms with packs and chests, a key room, then the arena door (needs the §bFrost Key§f), §b3 waves§f and Varthen. The final chest pays a §bone-time first-clear bonus§f and smaller repeat rewards.\n",
                         "§bDeepworks (v1.4): §fmine ore in the 3-layer mine under the Grove (stair at §f10 101 10..12§b), craft at the §6Workbench§f in camp (12 101 8), unlock §d2 perks per skill§f and earn §e10 achievements§f. Open §a/function grove/craft§f or §a/function grove/guide§f.\n",
                         "§7The actionbar shows coins, levels and your current task. Type §a/function grove/menu§7 for stats and help.\n",
                         btn("§b[Menu]", "/function grove/menu"), " ",
                         btn("§d[Field Guide]", "/function grove/guide"), " ",
                         btn("§b[Skills]", "/function grove/skills")))
    A("playsound random.levelup @s ~ ~ ~ 1 1.1")
    return s


# ---------------------------------------------------------------------------
# Menu / guide / camp / skills
# ---------------------------------------------------------------------------
