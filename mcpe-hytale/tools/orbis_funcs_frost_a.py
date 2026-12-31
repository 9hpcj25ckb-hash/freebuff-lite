"""Orbis Grove v1.3 - Frostvault (zone 3 Borea + Sunken Hall dungeon) function generators.

Sleep gates live in grove/gates (called from ONE slow-gated line in grove/tick):
  * grove/sands/tick   - zone 2, only when o_zp=1
  * grove/borea/tick   - zone 3, only when o_z3p=1
  * grove/dungeon/tick - Sunken Hall, only when o_dgp=1
No zone wakes another: o_z2 / o_z3 / o_dg are separate per-player flags.
"""
from orbis_funcs import rt, btn, ex1, sep, sc, HUD_PREFIX, SANDS_GATE_TRIGGER

# Borea region (zone 3 sleep gate): sphere centre (0,101,-52), radius 34; built area x -24..24, z -74..-32.
BOREA_CHECK = "@a[scores={o_on=1},x=0,y=101,z=-52,r=34]"
# Sunken Hall (dungeon sleep gate): sphere centre (34,101,0), radius 22 (hall x 20..48, z -14..14).
DUNGEON_CHECK = "@a[scores={o_on=1},x=34,y=101,z=0,r=22]"

# HUD lines for zone 3 (written by grove/borea/tick only for players with o_z3=1, never while a hunt is active)
HUD_Z3_PREFIX = HUD_PREFIX + ["§8[§bBorea§8] "]
HUD_Z3_TEXT = {
    1: ["§a> §fSlay the §b5 Frost Leapers §fin Borea, then report to §eFrostsage Yrsa§f."],
    2: ["§a> §fFrost Motes: §e", sc("o_fm"), "§f/8 §7- Frost Leapers carry one each. Ask Yrsa for more leapers."],
    3: ["§a> §fFrost Key forged! §fEnter the §bSunken Hall §f(zone 1, east of camp) and open the arena door."],
}
# HUD lines for the dungeon (written by grove/dungeon/tick only for players with o_dg=1, never while a hunt is active)
HUD_DG_PREFIX = HUD_PREFIX + ["§8[§bFrostvault§8] "]
HUD_DG_KEY = ["§a> §fSunken Hall: §bclear the key room §7(west wing)§f to claim the §bFrost Key§f."]
HUD_DG_DOOR = ["§a> §fSunken Hall: §bopen the arena door §7(/function grove/dungeon/door)§f."]
HUD_DG_WAVE = ["§8[§bWave ", sc("o_dwk"), "/3§8] §a> §fSlay the arena adds!"]
HUD_DG_BOSS = ["§4> §fDefeat §4Varthen, Grove Warden§f! §7Step back from his slam."]
HUD_DG_CHEST = ["§a> §fVarthen has fallen! §bOpen the final chest §fat the east end of the arena."]


# ---------------------------------------------------------------------------
# grove/gates - sleep gates for zone 2, zone 3 and the dungeon (1 of 4 ticks)
# ---------------------------------------------------------------------------
def gates_fn():
    g = []
    A = g.append
    A("# Orbis Grove v1.3 - sleep gates for zone 2 (o_z2/o_zp), zone 3 (o_z3/o_z3p) and the Sunken Hall (o_dg/o_dgp).")
    A("# Called from the ONE slow-gated line in grove/tick: execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/gates")
    A("# Executor @s is the Grove Core. Position checks only; each zone tick below runs only when its own flag is 1.")
    A("# Zone 2: Howling Sands, centre (86,101,0), radius 38")
    A("execute @a[scores={o_on=1}] ~ ~ ~ scoreboard players set @s o_z2 0")
    A("scoreboard players set @a[scores={o_on=1},x=86,y=101,z=0,r=38] o_z2 1")
    A("# Zone 3: Borea, centre (0,101,-52), radius 34")
    A("execute @a[scores={o_on=1}] ~ ~ ~ scoreboard players set @s o_z3 0")
    A("scoreboard players set @a[scores={o_on=1},x=0,y=101,z=-52,r=34] o_z3 1")
    A("# Dungeon: Sunken Hall, centre (34,101,0), radius 22")
    A("execute @a[scores={o_on=1}] ~ ~ ~ scoreboard players set @s o_dg 0")
    A("scoreboard players set @a[scores={o_on=1},x=34,y=101,z=0,r=22] o_dg 1")
    A("# Occupancy flags on the Grove Core")
    A("scoreboard players set @s o_zp 0")
    A("scoreboard players set @s o_z3p 0")
    A("scoreboard players set @s o_dgp 0")
    A("execute @a[scores={o_on=1,o_z2=1}] ~ ~ ~ scoreboard players set @e[type=orbis:core] o_zp 1")
    A("execute @a[scores={o_on=1,o_z3=1}] ~ ~ ~ scoreboard players set @e[type=orbis:core] o_z3p 1")
    A("execute @a[scores={o_on=1,o_dg=1}] ~ ~ ~ scoreboard players set @e[type=orbis:core] o_dgp 1")
    A("# Dungeon leave/death cleanup: no player inside -> clear dungeon mobs, re-arm the waves, keep key + chest flags")
    A("execute @s[scores={o_dgp=0,o_dgact=1}] ~ ~ ~ kill @e[tag=orbis_dg]")
    A("execute @s[scores={o_dgp=0,o_dgact=1}] ~ ~ ~ kill @e[type=orbis:varthen]")
    A("execute @s[scores={o_dgp=0,o_dgact=1}] ~ ~ ~ kill @e[type=orbis:trork_scout,x=40,y=101,z=0,r=22]")
    A("execute @s[scores={o_dgp=0,o_dgact=1}] ~ ~ ~ scoreboard players set @s o_dwv 0")
    A("execute @s[scores={o_dgp=0,o_dgact=1}] ~ ~ ~ scoreboard players set @s o_bact 0")
    A("execute @s[scores={o_dgp=0,o_dgact=1}] ~ ~ ~ scoreboard players set @s o_adds 0")
    A("execute @s[scores={o_dgp=0,o_dgact=1}] ~ ~ ~ scoreboard players set @s o_dgact 0")
    A("# Zone ticks: zone 2, zone 3 and the dungeon never wake each other")
    A("execute @s[scores={o_zp=1}] ~ ~ ~ function grove/sands/tick")
    A("execute @s[scores={o_z3p=1}] ~ ~ ~ function grove/borea/tick")
    A("execute @s[scores={o_dgp=1}] ~ ~ ~ function grove/dungeon/tick")
    return g


# ---------------------------------------------------------------------------
# grove/borea/tick - zone-3 slow tick (only while o_z3p=1, 1 of 4 ticks)
# ---------------------------------------------------------------------------
def borea_tick_fn():
    t = []
    A = t.append
    A("# Orbis Grove v1.3 - Borea slow tick (zone 3). Runs ONLY while a player is inside Borea (o_z3p=1), 1 of 4 ticks.")
    A("# Executor @s is the Grove Core. Borea region: x -24..24, z -74..-32 (inside the gate sphere x=0,y=101,z=-52,r=34).")
    A("# ---- Zone-3 mob counts (inside Borea only; dungeon frost mobs are counted by grove/dungeon/tick) ----")
    A("scoreboard players set @s o_zfl 0")
    A("execute @e[type=orbis:frost_leaper,x=0,y=101,z=-52,r=34] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_zfl 1")
    A("scoreboard players set @s o_ziw 0")
    A("execute @e[type=orbis:ice_warden,x=0,y=101,z=-52,r=34] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_ziw 1")
    A("scoreboard players set @s o_zss 0")
    A("execute @e[type=orbis:snow_strider,x=0,y=101,z=-52,r=34] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_zss 1")
    A("# ---- Caps and culls: 6 Frost Leapers, 4 Ice Wardens, 4 Snow Striders (one cull per slow tick) ----")
    A("execute @s[scores={o_zfl=7..}] ~ ~ ~ kill @e[type=orbis:frost_leaper,x=0,y=101,z=-52,r=34,c=1]")
    A("execute @s[scores={o_zfl=7..}] ~ ~ ~ scoreboard players remove @s o_zfl 1")
    A("execute @s[scores={o_ziw=5..}] ~ ~ ~ kill @e[type=orbis:ice_warden,x=0,y=101,z=-52,r=34,c=1]")
    A("execute @s[scores={o_ziw=5..}] ~ ~ ~ scoreboard players remove @s o_ziw 1")
    A("execute @s[scores={o_zss=5..}] ~ ~ ~ kill @e[type=orbis:snow_strider,x=0,y=101,z=-52,r=34,c=1]")
    A("execute @s[scores={o_zss=5..}] ~ ~ ~ scoreboard players remove @s o_zss 1")
    A("# ---- Ice Warden shield: Resistance III while the shield is unbroken (tag orbis_shbroken = shattered by Frost Rend) ----")
    A("effect @e[type=orbis:ice_warden,tag=!orbis_shbroken] resistance 8 2 true")
    A("# ---- Frost Mote credit: each Frost Leaper killed in Borea pays +1 Frost Mote to players in Borea on zone-3 step 2 ----")
    A("scoreboard players operation @s o_zfd = @s o_zfp")
    A("scoreboard players operation @s o_zfd -= @s o_zfl")
    A("execute @s[scores={o_zfd=1..}] ~ ~ ~ scoreboard players operation @a[scores={o_on=1,o_z3=1,o_z3q=2}] o_fm += @s o_zfd")
    A("# v1.4 achievements: mark a zone-3 visit (o_vz3) and count leaper kills toward o_kills (First Blood)")
    A("scoreboard players set @a[scores={o_on=1,o_z3=1}] o_vz3 1")
    A("execute @s[scores={o_zfd=1..}] ~ ~ ~ scoreboard players operation @a[scores={o_on=1,o_z3=1}] o_kills += @s o_zfd")
    A("scoreboard players operation @s o_zfp = @s o_zfl")
    A("# ---- Zone-3 HUD: only for players in Borea (o_z3=1); skipped while a hunt is active (hunt line wins) ----")
    for q in (1, 2, 3):
        sel = "@a[scores={o_on=1,o_z3=1,o_hunt=0,o_z3q=%d}]" % q
        A(ex1(sel, "titleraw @s actionbar " + rt(*(HUD_Z3_PREFIX + HUD_Z3_TEXT[q]))))
    return t


# ---------------------------------------------------------------------------
# Travel: Borea + updated return
# ---------------------------------------------------------------------------
Z3_SCORES = ("o_z3q", "o_fm", "o_fkey", "o_z3", "o_z3c", "o_wh", "o_cdrend", "o_wkc", "o_dgc",
             "o_dg", "o_dfc", "o_dc1", "o_dc2", "o_dwk")


def travel_borea_fn():
    lines = []
    A = lines.append
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")))
    for obj in Z3_SCORES:
        A(ex1("@s[scores={o_on=1}]", "scoreboard players add @s %s 0" % obj))
    ok = "@s[scores={o_on=1}]"
    A(ex1(ok, "tp @s 0 101 -36 180 0"))
    A(ex1(ok, "scoreboard players set @s o_z2 0"))
    A(ex1(ok, "scoreboard players set @s o_z3 1"))
    A(ex1(ok, "title @s title §bBorea"))
    A(ex1(ok, "title @s subtitle §7Zone 3 - Frostvault highlands"))
    A(ex1(ok, "tellraw @s " + rt("§bWelcome to §fBorea§b (zone 3)! §fFrostsage Yrsa (blue tent, west of the campfire) gives the zone-3 quest; Frost Trader Skadi (fur awning, east) sells frost gear. Frost Leapers, Ice Wardens and friendly Snow Striders roam the northern wastes. The §bFrost Key§f opens the reworked §bSunken Hall §f(zone 1): three waves, then Varthen. Return with §a/function grove/travel/camp§f.")))
    A(ex1(ok, "playsound random.orb @s ~ ~ ~ 1 1.1"))
    return lines


# ---------------------------------------------------------------------------
# Frostsage Yrsa (zone-3 quest giver, 3-step chain -> Frost Key)
# ---------------------------------------------------------------------------
def yrsa_fn():
    n = []
    A = n.append
    A("tellraw @s " + rt(sep("§bFrostsage Yrsa")))
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fThe frost wakes, traveler. Begin your journey first. ",
                                                  btn("§a[Begin Adventure]", "/function grove/start"))))
    A("scoreboard players operation @s o_z3c = @e[type=orbis:core] o_zfl")
    A(ex1("@s[scores={o_on=1,o_z3q=0}]", "tellraw @s " + rt("§bFrostsage Yrsa: §f§cFrost Leapers§f overrun the Borea wastes north of camp. Slay §b5§f of them, then return to me.\n§7Quest 1 of 3: Clear the Frost Highlands.\n",
                                                            btn("§a[Accept: Clear the Frost Highlands]", "/function grove/borea/npc/yrsa_accept"))))
    A(ex1("@s[scores={o_on=1,o_z3q=1,o_z3c=0}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fThe five Frost Leapers are fallen - well struck! Claim your reward.\n",
                                                                     btn("§a[Turn in: 45 coins + 3 Combat XP]", "/function grove/borea/npc/yrsa_step1"))))
    A(ex1("@s[scores={o_on=1,o_z3q=1,o_z3c=1..}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fFrost Leapers still roam Borea: §c", sc("o_z3c"), "§f left. Slay them all, then return.")))
    A(ex1("@s[scores={o_on=1,o_z3q=2}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fBring me §b8 Frost Motes§f to forge the §bFrost Key§f. Every Frost Leaper carries one Frost Mote.\n§7Frost Motes: §e", sc("o_fm"), "§7/8\n",
                                                               btn("§a[Turn in: 8 Frost Motes -> Frost Key]", "/function grove/borea/npc/yrsa_step2"), " ",
                                                               btn("§b[Call more leapers]", "/function grove/borea/npc/yrsa_leapers"))))
    A(ex1("@s[scores={o_on=1,o_z3q=3}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fYou hold the §bFrost Key§f. Travel to the §bSunken Hall§f (zone 1, east of the grove camp across the bridge), clear the key room if you wish, and open the arena door: three waves, then §4Varthen§f. Your first clear of the final chest pays far more.")))
    A("tellraw @s " + rt(btn("§6[Frost Trader Skadi]", "/function grove/borea/npc/skadi"), " ",
                         btn("§a[Return to Grove Camp]", "/function grove/travel/camp"), " ",
                         btn("§e[Menu]", "/function grove/menu")))
    return n


def yrsa_accept_fn():
    ok = "@s[scores={o_on=1,o_z3q=0}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1,o_z3q=1..}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fYou already carry the Borea quest. Keep going!")),
        ex1(ok, "tellraw @s " + rt("§a[Quest accepted] §fClear the Frost Highlands: slay the §b5 Frost Leapers§f in the wastes north of camp, then report to §bFrostsage Yrsa§f.\n§7Reward: §e45 coins§7, §c3 Combat XP§7. Progress shows on the actionbar.")),
        ex1(ok, "playsound random.levelup @s ~ ~ ~ 1 1.2"),
        ex1(ok, "scoreboard players set @s o_z3q 1"),
    ]


def yrsa_step1_fn():
    ok = "@s[scores={o_on=1,o_z3q=1,o_z3c=0}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        "scoreboard players operation @s o_z3c = @e[type=orbis:core] o_zfl",
        ex1("@s[scores={o_on=1,o_z3q=0}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fTalk to me and accept the quest first.")),
        ex1("@s[scores={o_on=1,o_z3q=2..}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fThat step is already done.")),
        ex1("@s[scores={o_on=1,o_z3q=1,o_z3c=1..}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fNot yet. Frost Leapers still roam Borea: §c", sc("o_z3c"), "§f left.")),
        ex1(ok, "scoreboard players add @s o_coins 45"),
        ex1(ok, "scoreboard players add @s o_cxp 3"),
        ex1(ok, "tellraw @s " + rt("§a[Quest complete] §fThe five Frost Leapers are slain! §eRewards: +45 coins, +3 Combat XP§f.\n§7New objective: collect §b8 Frost Motes§7. Each Frost Leaper carries one - ask me to call more leapers when few remain.\n",
                                   btn("§b[Frostsage Yrsa]", "/function grove/borea/npc/yrsa"))),
        ex1(ok, "playsound random.levelup @s ~ ~ ~ 1 1.3"),
        ex1(ok, "scoreboard players set @s o_z3q 2"),
    ]


def yrsa_leapers_fn():
    ok = "@s[scores={o_on=1,o_z3q=2,o_z3c=..2}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        "scoreboard players operation @s o_z3c = @e[type=orbis:core] o_zfl",
        ex1("@s[scores={o_on=1,o_z3q=0..1}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fFinish the five leapers first; then I will call more for the Frost Motes.")),
        ex1("@s[scores={o_on=1,o_z3q=3..}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fYou no longer need leapers for the Frost Key.")),
        ex1("@s[scores={o_on=1,o_z3q=2,o_z3c=3..}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fFrost Leapers still roam Borea: §c", sc("o_z3c"), "§f left. Slay them first - I call more when two or fewer remain.")),
        ex1(ok, "summon orbis:frost_leaper 0 101 -64"),
        ex1(ok, "summon orbis:frost_leaper -10 101 -66"),
        ex1(ok, "summon orbis:frost_leaper 12 101 -68"),
        ex1(ok, "tellraw @s " + rt("§bFrostsage Yrsa: §fI whistle §c3 Frost Leapers§f out of the snow north of camp. Each one carries a §bFrost Mote§f.")),
        ex1(ok, "particle minecraft:basic_smoke_particle 0 101 -66"),
        ex1(ok, "playsound mob.villager.yes @s ~ ~ ~ 1 1"),
    ]


def yrsa_step2_fn():
    ok = "@s[scores={o_on=1,o_z3q=2,o_fm=8..}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1,o_z3q=0..1}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fFinish the first step before turning in Frost Motes.")),
        ex1("@s[scores={o_on=1,o_z3q=3..}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fThe Frost Key is already forged.")),
        ex1("@s[scores={o_on=1,o_z3q=2,o_fm=..7}]", "tellraw @s " + rt("§bFrostsage Yrsa: §fNot yet. Frost Motes: §e", sc("o_fm"), "§f/8.")),
        ex1(ok, "scoreboard players add @s o_coins 70"),
        ex1(ok, "scoreboard players add @s o_cxp 4"),
        ex1(ok, "give @s iron_nugget 1 0"),
        ex1(ok, "tellraw @s " + rt("§a[Quest complete] §fEight Frost Motes forged into the §bFrost Key§f! §eRewards: +70 coins, +4 Combat XP, Frost Key§f.\n§7New objective: enter the §bSunken Hall§7 (zone 1, east of the grove camp) and open the frozen arena door. Three waves guard Varthen.\n",
                                   btn("§b[Frostsage Yrsa]", "/function grove/borea/npc/yrsa"))),
        ex1(ok, "playsound random.levelup @s ~ ~ ~ 1 1.35"),
        ex1(ok, "scoreboard players set @s o_fkey 1"),
        ex1(ok, "scoreboard players set @s o_z3q 3"),
        ex1("@s[scores={o_on=1,o_z3q=3,o_fm=8..}]", "scoreboard players remove @s o_fm 8"),
    ]


# ---------------------------------------------------------------------------
# Frost Trader Skadi (zone-3 goods, priced above zone 2)
# ---------------------------------------------------------------------------
def skadi_fn():
    return [
        "tellraw @s " + rt(sep("§bFrost Trader Skadi")),
        "tellraw @s " + rt("§7\"Frost steel, frost prices.\" §8| §eCoins: §f", sc("o_coins"), " §8| §bFrost Motes: §f", sc("o_fm"),
                           " §8| §cWarden's Hearts: §f", sc("o_wh")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§bFrost Trader Skadi: §7Come back when you have started an adventure. ",
                                                       btn("§a[Begin Adventure]", "/function grove/start"))),
        "tellraw @s " + rt(btn("§b[Rimecleaver - 320 coins]", "/function grove/borea/shop/blade"), " ",
                           btn("§e[Frostguard Leggings - 180 coins]", "/function grove/borea/shop/greaves")),
        "tellraw @s " + rt(btn("§d[Frostberry Tonic - 45 coins]", "/function grove/borea/shop/tonic"), " ",
                           btn("§6[Frostlight Lantern Kit - 60 coins]", "/function grove/borea/shop/light")),
        "tellraw @s " + rt(btn("§a[Heartstone - 2 Warden's Hearts + 150 coins]", "/function grove/borea/shop/heartstone"), " ",
                           btn("§e[Menu]", "/function grove/menu")),
        "tellraw @s " + rt("§7Zone-3 prices are above zone 2. Rimecleaver (tier-4 blade) unlocks the §bFrost Rend§f skill that shatters Ice Warden shields. Frostguard Leggings fill your legs slot. Frostberry Tonic works the moment you buy it. Frostlight Lantern Kit gives 4 lanterns + 16 torches for the dark Sunken Hall. Heartstone is cut from Warden's Hearts (dropped by Varthen).\n",
                           btn("§b[Frostsage Yrsa]", "/function grove/borea/npc/yrsa"), " ",
                           btn("§a[Return to Grove Camp]", "/function grove/travel/camp")),
    ]


def _spend(obj, cost, err, body):
    bad = "@s[scores={o_on=1,%s=..%d}]" % (obj, cost - 1)
    ok = "@s[scores={o_on=1,%s=%d..}]" % (obj, cost)
    lines = [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1(bad, "tellraw @s " + rt(err)),
    ]
    for b in body:
        lines.append(ex1(ok, b))
    lines.append(ex1(ok, "scoreboard players add @s o_trades 1"))
    lines.append(ex1(ok, "scoreboard players remove @s %s %d" % (obj, cost)))
    return lines


def _not_enough(obj_name, label, cost, have_obj):
    return rt("§cNot enough %s. §7The %s§7 costs §e%d %s§7 - you have §e" % (obj_name, label, cost, obj_name),
              sc(have_obj), "§7.")
