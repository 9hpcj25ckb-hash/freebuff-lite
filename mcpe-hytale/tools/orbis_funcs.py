"""Orbis Grove - Bedrock 1.18.12 function (.mcfunction) generators.

Only pre-1.19.50 syntax is used:
  * old execute:        execute <selector> <x> <y> <z> <command>
  * dummy scoreboards, tags, tellraw/titleraw, title actionbar
  * no hasitem (1.18.30+), no /bossbar (Java only), no new execute (1.19.50+)
"""
import json


# ---------------------------------------------------------------------------
# Rawtext / button helpers
# ---------------------------------------------------------------------------

def sc(obj):
    return ("score", obj)


def rt(*parts):
    out = []
    for p in parts:
        if isinstance(p, dict):
            out.append(p)
        elif isinstance(p, tuple) and p[0] == "score":
            out.append({"score": {"name": "*", "objective": p[1]}})
        else:
            out.append({"text": p})
    return json.dumps({"rawtext": out}, ensure_ascii=False, separators=(",", ":"))


def btn(label, cmd):
    return {"text": label, "clickEvent": {"action": "run_command", "value": cmd}}


def ex1(sel, cmd):
    return "execute %s ~ ~ ~ %s" % (sel, cmd)


def core(conds, cmd):
    c = "o_slow=4" + ((", %s" % conds).replace(", ", ",") if conds else "")
    return "execute @e[type=orbis:core,scores={%s}] ~ ~ ~ %s" % (c, cmd)


def sep(title):
    return "§8§m----------§r %s §r§8§m----------" % title


def obj_add_lines():
    from orbis_defs import OBJECTIVES
    return ["scoreboard objectives add %s dummy" % o for o in OBJECTIVES]


# ---------------------------------------------------------------------------
# tick.mcfunction
# ---------------------------------------------------------------------------

HUD_PREFIX = ["§8[§eCoins ", sc("o_coins"), "§8 | §cCombat ", sc("o_combat"),
              "§8 | §bMining ", sc("o_mining"), "§8] "]
HUD_TEXT = {
    1: ["§a> §fSpeak with §eElder Kweebec §7by the campfire."],
    2: ["§a> §fSlay all §c5 Trork Scouts §fin the western grove."],
    3: ["§a> §fEmber Shards: §e", sc("o_shards"), "§f/8 §7- Trork Brutes carry two each."],
    4: ["§a> §fEnter the §cSunken Hall §feast of camp (follow the bridge)."],
    5: ["§a> §fDefeat §4Varthen, Grove Warden§f!"],
    6: ["§a* §fGrove saved! §7Type §f/function grove/menu§7 for skills and stats."],
}
HUNT_HUD = ["§a> §fWild Beast hunt: §e", sc("o_hk"), "§f/3 slain §7- report to §aKweebec Scout§7."]

# v1.2 Howling Sands (zone 2) HUD lines - shown only while a player is inside zone 2 (o_z2=1)
# and no hunt is active (o_hunt=0). They are emitted by grove/sands/tick, which sleeps unless o_zp=1.
HUD_Z2_PREFIX = HUD_PREFIX + ["§8[§6Sands§8] "]
HUD_Z2_TEXT = {
    1: ["§a> §fSlay the §c5 Sand Skitters §fin the Howling Sands, then report to §eSandsage Nara§f."],
    2: ["§a> §fSun Shards: §e", sc("o_zsh"), "§f/8 §7- Sand Skitters carry one each. Ask Nara for more skitters."],
    3: ["§a> §fOpen the §6Sun Gate §fat the Dune Arena (east, along the sandstone road)."],
}
HUD_Z2_BOSS = ["§6> §fDefeat §eThe Dune Wyrm §fat the Dune Arena!"]
HUD_Z2_DEAD = ["§a> §fThe Dune Wyrm has fallen - report to §eSandsage Nara§f!"]
HUD_Z2_DONE = ["§a* §fHowling Sands saved! §7Ask Nara to fight the Wyrm again, or trade with Hakim."]
HUD_Z2_BANNER = "§6[BOSS] §eThe Dune Wyrm §8- §fSlay the Wyrm to save the Howling Sands!"

# v1 had 124 command lines in tick.mcfunction. v1.1 and v1.2 must stay at or under that.
TICK_LINE_BUDGET = 124
TICK_EVERY_TICK_BUDGET = 51   # v1.3 every-tick count; v1.4 must not go above it

# Sun Gate trigger position: quest step 3 players who walk up to the Sun Gate wake the Wyrm.
SANDS_GATE_TRIGGER = "@a[scores={o_on=1,o_zq=3},x=106,y=101,z=0,r=5]"


def tick_fn():
    """v1.4 grove/tick: at most 124 command lines (see TICK_LINE_BUDGET) and every-tick lines at or
    under v1.3's 51 (see TICK_EVERY_TICK_BUDGET).

    Sleep gates: ONE slow-gated line calls grove/gates, which computes per-player o_z2 / o_z3 / o_dg
    (position checks for Howling Sands, Borea and the Sunken Hall) and core o_zp / o_z3p / o_dgp, then
    calls grove/sands/tick, grove/borea/tick and grove/dungeon/tick only for an occupied region.
    Zone 2, zone 3 and the dungeon never wake each other. When nothing is occupied, zero zone lines run.
    v1.4 Deepworks: ONE more slow-gated line calls grove/deep/tick (ore mining, perk unlocks,
    achievements, workbench prompt) on the same 1-of-4-tick clock. It never runs every tick.
    """
    t = []
    A = t.append
    A("# Orbis Grove v1.4 - main tick function (runs every game tick)")
    A("# Line budget: keep this file at or under 124 command lines, and every-tick lines at or under v1.3's 51.")
    A("scoreboard objectives add o_on dummy")
    A("scoreboard objectives add o_seen dummy")
    A("# Join tracking: adding 0 creates missing scores and leaves existing ones unchanged")
    A("scoreboard players add @a o_seen 0")
    A("scoreboard players add @a o_on 0")
    A("")
    A("# First-join guide: short, shown once to players who have not started yet")
    welcome = rt("§6§lORBIS GROVE §r§7- Emerald Grove + Howling Sands + Borea\n",
                 "§fSave the grove, then cross to §6Howling Sands§f (zone 2) or §bBorea§f (zone 3): talk to the §bSands Wayfinder§f at the grove gate (west, x -12), or type §a/function grove/travel/sands§f / §a/function grove/travel/borea§f.\n",
                 "§7Borea holds the frost mobs, Yrsa's Frost Key quest and trader Skadi. The reworked §bSunken Hall§7 dungeon (zone 1) has 5 rooms: side chests, a key room, then 3 arena waves and Varthen.\n",
                 "§7v1.4 §bDeepworks§7: mine Duskiron, Gildstone and Starstone in the 3-layer mine under the Grove, craft gear at the camp §6Workbench§7, unlock §dskill perks§7 and earn §e10 achievements§7 (\n§a/function grove/craft§7, §a/function grove/achievements§7).\n",
                 "§7Tap ", btn("§a[Begin Adventure]", "/function grove/start"),
                 " §7or type §a/function grove/start§7. ",
                 btn("§b[Field Guide]", "/function grove/guide"))
    A(ex1("@a[scores={o_on=0,o_seen=0}]", "tellraw @s " + welcome))
    A(ex1("@a[scores={o_on=0,o_seen=0}]", "scoreboard players set @s o_seen 1"))
    A("")
    A("# Per-player timers: skills, mining, prompt delay and HUD refresh")
    for obj in ("o_cdslash", "o_cdslam", "o_cdboon", "o_cdmine", "o_cdrend", "o_prompt", "o_hud"):
        A("scoreboard players remove @a[scores={o_on=1}] %s 1" % obj)
    A("")
    A("# Rescue players who wander far away from the Emerald Grove (zone-2/zone-3 players have o_z2=1 or o_z3=1)")
    A(ex1("@a[scores={o_on=1,o_z2=0,o_z3=0},x=0,y=101,z=0,rm=72]", "tp @s 0 101 7 180 0"))
    A("")
    A("# Slow clock on the Grove Core: the slow block below runs once every 4 game ticks")
    A("scoreboard players remove @e[type=orbis:core] o_slow 1")
    A("execute @e[type=orbis:core,scores={o_slow=..0}] ~ ~ ~ scoreboard players set @s o_slow 4")
    A("")
    A("# --- SLOW BLOCK (1 of every 4 ticks): caps, counts, quest credit, boss ---")
    A("# @s inside this block is the Grove Core; only small entity sets are scanned")
    A(core("", "scoreboard players set @s o_cs 0"))
    A(core("", "execute @e[type=orbis:trork_scout] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cs 1"))
    A(core("", "scoreboard players set @s o_cb 0"))
    A(core("", "execute @e[type=orbis:trork_brute] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cb 1"))
    A(core("", "scoreboard players set @s o_wb 0"))
    A(core("", "execute @e[type=orbis:wild_beast] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_wb 1"))
    A(core("", "scoreboard players set @s o_cc 0"))
    A(core("", "execute @e[family=critter] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cc 1"))
    A("# Entity caps: Trork Scouts 6, Trork Brutes 3, Wild Beasts 6 (c=1 kills the one nearest the core)")
    A("# Boss adds are capped at 4 by o_adds. Wildlife is only placed by grove/start (which clears family=orbis first), so it cannot pile up.")
    A(core("o_cs=7..", "kill @e[type=orbis:trork_scout,c=1]"))
    A(core("o_cb=4..", "kill @e[type=orbis:trork_brute,c=1]"))
    A(core("o_wb=7..", "kill @e[type=orbis:wild_beast,c=1]"))
    A("# Deltas: how many Trork Scouts / Brutes / Wild Beasts died since the last slow tick")
    A(core("", "scoreboard players operation @s o_ds = @s o_ps"))
    A(core("", "scoreboard players operation @s o_ds -= @s o_cs"))
    A(core("", "scoreboard players operation @s o_db = @s o_pb"))
    A(core("", "scoreboard players operation @s o_db -= @s o_cb"))
    A(core("", "scoreboard players operation @s o_dw = @s o_pw"))
    A(core("", "scoreboard players operation @s o_dw -= @s o_wb"))
    A("# One reward delta o_dq = scouts x1 + brutes x2 (one Ember Shard and one Combat XP per point, quest 1-3 only)")
    A(core("", "scoreboard players operation @s o_dq = @s o_ds"))
    A(core("", "scoreboard players operation @s o_dq += @s o_db"))
    A(core("", "scoreboard players operation @s o_dq += @s o_db"))
    cred = "@a[scores={o_on=1,o_quest=1..3}]"
    A(core("o_dq=1..", "scoreboard players operation %s o_shards += @s o_dq" % cred))
    A(core("o_dq=1..", "scoreboard players operation %s o_cxp += @s o_dq" % cred))
    A("# Scout hunting quest: every Wild Beast kill counts for players on an active hunt (up to 3)")
    A(core("o_dw=1..", "scoreboard players operation @a[scores={o_on=1,o_hunt=1,o_hk=..2}] o_hk += @s o_dw"))
    A("# Camp wildlife: every critter killed pays +1 coin to each started player (it also drops Emerald Coins and forage goods)")
    A(core("", "scoreboard players operation @s o_dc = @s o_pc"))
    A(core("", "scoreboard players operation @s o_dc -= @s o_cc"))
    A(core("o_dc=1..", "scoreboard players operation @a[scores={o_on=1}] o_coins += @s o_dc"))
    A(core("", "scoreboard players operation @s o_pc = @s o_cc"))
    A(core("", "scoreboard players operation @s o_ps = @s o_cs"))
    A(core("", "scoreboard players operation @s o_pb = @s o_cb"))
    A(core("", "scoreboard players operation @s o_pw = @s o_wb"))
    A("")
    A("# Quest 2 -> 3: all Trork Scouts in the grove are slain (boss not active)")
    q2c = "o_cs=0,o_bact=0"
    q2 = "execute @a[scores={o_on=1,o_quest=2}] ~ ~ ~ "
    A(core(q2c, q2 + "tellraw @s " + rt("§a[Quest complete] §fThe grove's Trork Scouts are slain! §75 scouts fell. §e+30 coins\n§7New objective: collect §68 Ember Shards§7. Trork Brutes carry two each - hunt them in the western grove.")))
    A(core(q2c, q2 + "scoreboard players add @s o_coins 30"))
    A(core(q2c, q2 + "scoreboard players set @s o_quest 3"))
    A("")
    A("# --- SLEEP GATES (slow-gated): zone 2 (Howling Sands), zone 3 (Borea) and the Sunken Hall dungeon ---")
    A("# grove/gates recomputes per-player o_z2 / o_z3 / o_dg from position checks, sets core o_zp / o_z3p / o_dgp, then calls")
    A("# grove/sands/tick, grove/borea/tick and grove/dungeon/tick only for an occupied region. One occupied zone never wakes another.")
    A(core("", "function grove/gates"))
    A("# v1.4 Deepworks slow tick (ore mining, perk unlocks, achievements, workbench prompt): ONE slow-gated line,")
    A("# same 1-of-4-tick clock as gates. grove/deep/tick never runs every tick and never wakes the gates.")
    A(core("", "function grove/deep/tick"))
    A("")
    A("# Quest 3 -> 4: 8 Ember Shards collected")
    q3 = "@a[scores={o_on=1,o_quest=3,o_shards=8..}]"
    A(ex1(q3, "tellraw @s " + rt("§a[Quest complete] §fYou carry §68 Ember Shards§f - the Sunken Hall's seal can be broken.\n§eRewards: §6+30 coins§7, §d+2 tokens\n§7New objective: enter the §cSunken Hall§7 to the east, across the bridge.")))
    A(ex1(q3, "scoreboard players add @s o_tokens 2"))
    A(ex1(q3, "scoreboard players add @s o_coins 30"))
    A(ex1(q3, "scoreboard players set @s o_quest 4"))
    A("")
    A("# Quest 4 -> 5: player reaches the hall entrance (the reworked 5-room dungeon runs from grove/dungeon/tick; Varthen now guards the arena)")
    trig4 = "@a[scores={o_on=1,o_quest=4},x=25,y=101,z=0,r=4]"
    A(ex1(trig4, "tellraw @s " + rt("§4The Sunken Hall seal breaks! §fCold air pours out. Clear the two side rooms and the key room (west wing) for the §bFrost Key§f, then open the arena door: §b3 waves§f rise before §4Varthen§f wakes.\n§7Tip: the dungeon sleeps when everyone leaves or falls; your key and chest flags stay.")))
    A(ex1(trig4, "scoreboard players set @s o_quest 5"))
    A("")
    A("# Combat level up: 5 Combat XP per level")
    cx = "@a[scores={o_on=1,o_cxp=5..}]"
    A(ex1(cx, "scoreboard players add @s o_combat 1"))
    A(ex1(cx, "tellraw @s " + rt("§c[Combat Level Up] §fYour Combat level is now §c", sc("o_combat"), "§f.\n§7Keep fighting Trork, beasts and the desert mobs to grow stronger.")))
    A(ex1(cx, "scoreboard players remove @s o_cxp 5"))
    A("# Mining level up: 4 Mining XP per level")
    mx = "@a[scores={o_on=1,o_mxp=4..}]"
    A(ex1(mx, "scoreboard players add @s o_mining 1"))
    A(ex1(mx, "tellraw @s " + rt("§b[Mining Level Up] §fYour Mining level is now §b", sc("o_mining"), "§f.\n§7The Ember Vein yields coins and Mining XP.")))
    A(ex1(mx, "scoreboard players remove @s o_mxp 4"))
    A("")
    A("# HUD actionbar (refreshed every 10 ticks for started players in zone 1: o_z2=0).")
    A("# The hunt line overrides the quest step while a hunt is active; zone-2 HUD lines live in grove/sands/tick and skip while o_hunt=1.")
    for q in range(1, 7):
        sel = "@a[scores={o_on=1,o_hud=..0,o_z2=0,o_z3=0,o_dg=0,o_quest=%d}]" % q
        A(ex1(sel, "titleraw @s actionbar " + rt(*(HUD_PREFIX + HUD_TEXT[q]))))
    A(ex1("@a[scores={o_on=1,o_hud=..0,o_hunt=1}]", "titleraw @s actionbar " + rt(*(HUD_PREFIX + HUNT_HUD))))
    A("# Boss banner (1.18.12 has no boss bar command): refreshed with the HUD while Varthen lives (zone 1 players only)")
    A("execute @e[type=orbis:varthen] ~ ~ ~ execute @a[scores={o_on=1,o_hud=..0,o_z2=0,o_z3=0,o_dg=0},r=40] ~ ~ ~ title @s actionbar §4[BOSS] §cVarthen, Grove Warden §8- §fSlay the Warden to save the grove!")
    A("scoreboard players set @a[scores={o_on=1,o_hud=..0}] o_hud 10")
    A("")
    A("# Proximity prompts (repeat every 8 s while a started player stands nearby)")
    prompts = [
        ("@a[scores={o_on=1,o_prompt=..0},x=-5,y=101,z=-5,r=3]",
         rt("§eElder Kweebec §7stands by the fire. ", btn("§a[Talk to Elder]", "/function grove/npc/elder"), " ",
            btn("§b[Menu]", "/function grove/menu"), " §8(/function grove/npc/elder)")),
        ("@a[scores={o_on=1,o_prompt=..0},x=5,y=101,z=-4,r=3]",
         rt("§cTrork Deserter §7guards his wares. ", btn("§6[Shop]", "/function grove/npc/shop"),
            " §8(/function grove/npc/shop)")),
        ("@a[scores={o_on=1,o_prompt=..0},x=0,y=101,z=-9,r=3]",
         rt("§aKweebec Scout §7watches the treeline. ", btn("§a[Talk to Scout]", "/function grove/npc/scout"),
            " §8(/function grove/npc/scout)")),
        ("@a[scores={o_on=1,o_prompt=..0},x=-12,y=101,z=-3,r=3]",
         rt("§6Sands Wayfinder §7marks the road to §eHowling Sands§7 (zone 2) and §bBorea§7 (zone 3). ",
            btn("§6[Travel: Howling Sands]", "/function grove/travel/sands"), " ",
            btn("§b[Travel: Borea]", "/function grove/travel/borea"), " ",
            btn("§d[Field Guide]", "/function grove/guide"), " §8(/function grove/travel/sands)")),
    ]
    for sel, msg in prompts:
        A(ex1(sel, "tellraw @s " + msg))
        A(ex1(sel, "scoreboard players set @s o_prompt 160"))
    A("")
    A("# Zone prompts: Emerald Grove (west) - enter / leave by tag")
    zin = "@a[scores={o_on=1},x=-30,y=101,z=0,r=16,tag=!orbis_in_grove]"
    grove_msg = rt("§cMonsters roam the Emerald Grove! §7Skills: ",
                   btn("§b[Orbis Slash]", "/function grove/skills/slash"), " ",
                   btn("§6[Trork Slam]", "/function grove/skills/slam"), " ",
                   btn("§a[Boons]", "/function grove/skills/boon"), " ",
                   btn("§e[Menu]", "/function grove/menu"),
                   " §8(/function grove/skills)")
    A(ex1(zin, "tellraw @s " + grove_msg))
    A("tag %s add orbis_in_grove" % zin)
    A("tag @a[scores={o_on=1},tag=orbis_in_grove,x=-30,y=101,z=0,rm=18] remove orbis_in_grove")
    A("")
    A("# Zone prompts: the Sunken Hall (east)")
    din = "@a[scores={o_on=1},x=34,y=101,z=0,r=19,tag=!orbis_in_dungeon]"
    A(ex1(din, "tellraw @s " + rt("§4The Sunken Hall§7. Cold stone and old bones. ",
                                   btn("§b[Skills]", "/function grove/skills"), " ",
                                   btn("§e[Menu]", "/function grove/menu"),
                                   " §8(/function grove/skills)")))
    A("tag %s add orbis_in_dungeon" % din)
    A("tag @a[scores={o_on=1},tag=orbis_in_dungeon,x=34,y=101,z=0,rm=21] remove orbis_in_dungeon")
    return t


# ---------------------------------------------------------------------------
# grove/sands/tick.mcfunction  (zone 2 slow tick - sleeps unless a player is inside zone 2)
# ---------------------------------------------------------------------------

def sands_tick_fn():
    """Zone-2 slow tick. Only called from grove/tick's gated line:
       execute @e[type=orbis:core,scores={o_slow=4,o_zp=1}] ~ ~ ~ function grove/sands/tick
    so it runs 1 of 4 ticks and only while o_zp=1 (a started player is inside zone 2).
    Executor @s is the Grove Core. Zero lines run when zone 2 is empty.
    """
    t = []
    A = t.append
    A("# Orbis Grove v1.2 - Howling Sands slow tick (zone 2). Runs ONLY when a player is inside zone 2 (o_zp=1), 1 of 4 ticks.")
    A("# Executor @s is the Grove Core. The zone-2 gate (o_z2 / o_zp) is computed in grove/tick.")
    A("# ---- Zone-2 mob counts (reset + count) ----")
    A("scoreboard players set @s o_zks 0")
    A("execute @e[type=orbis:sand_skitter] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_zks 1")
    A("scoreboard players set @s o_zb 0")
    A("execute @e[type=orbis:dune_brute] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_zb 1")
    A("scoreboard players set @s o_zn 0")
    A("execute @e[type=orbis:dune_nomad] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_zn 1")
    A("# ---- Caps and culls: 6 Sand Skitters, 4 Dune Brutes, 4 Dune Nomads (c=1 kills the one nearest the core) ----")
    A("execute @s[scores={o_zks=7..}] ~ ~ ~ kill @e[type=orbis:sand_skitter,c=1]")
    A("execute @s[scores={o_zks=7..}] ~ ~ ~ scoreboard players remove @s o_zks 1")
    A("execute @s[scores={o_zb=5..}] ~ ~ ~ kill @e[type=orbis:dune_brute,c=1]")
    A("execute @s[scores={o_zb=5..}] ~ ~ ~ scoreboard players remove @s o_zb 1")
    A("execute @s[scores={o_zn=5..}] ~ ~ ~ kill @e[type=orbis:dune_nomad,c=1]")
    A("execute @s[scores={o_zn=5..}] ~ ~ ~ scoreboard players remove @s o_zn 1")
    A("# ---- Sun Shard credit: every Sand Skitter killed pays +1 Sun Shard to players on zone-2 quest step 2 ----")
    A("scoreboard players operation @s o_zds = @s o_zps")
    A("scoreboard players operation @s o_zds -= @s o_zks")
    A("execute @s[scores={o_zds=1..}] ~ ~ ~ scoreboard players operation @a[scores={o_on=1,o_z2=1,o_zq=2}] o_zsh += @s o_zds")
    A("# v1.4 achievements: mark a zone-2 visit (o_vz2) and count skitter kills toward o_kills (First Blood)")
    A("scoreboard players set @a[scores={o_on=1,o_z2=1}] o_vz2 1")
    A("execute @s[scores={o_zds=1..}] ~ ~ ~ scoreboard players operation @a[scores={o_on=1,o_z2=1}] o_kills += @s o_zds")
    A("scoreboard players operation @s o_zps = @s o_zks")
    A("# ---- The Dune Wyrm count ----")
    A("scoreboard players set @s o_zw 0")
    A("execute @e[type=orbis:sand_wyrm] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_zw 1")
    A("# ---- Dune Wyrm defeat (state 1 -> 2): announce, clear arena skitters, mark quest-4 players ----")
    wd = "o_zwst=1,o_zw=0"
    A("execute @s[scores={%s}] ~ ~ ~ title @a[scores={o_on=1,o_zq=4}] title §aVictory! §6The Dune Wyrm is slain!" % wd)
    A("execute @s[scores={%s}] ~ ~ ~ tellraw @a[scores={o_on=1,o_zq=4}] %s" % (wd, rt("§a[Howling Sands] §fThe Dune Wyrm has fallen! Report to §eSandsage Nara §fat the Howling Sands camp to claim your reward.")))
    A("execute @s[scores={%s}] ~ ~ ~ kill @e[type=orbis:sand_skitter,x=116,y=101,z=0,r=22]" % wd)
    A("execute @s[scores={%s}] ~ ~ ~ scoreboard players set @a[scores={o_on=1,o_zq=4}] o_zws 2" % wd)
    A("execute @s[scores={%s}] ~ ~ ~ scoreboard players set @s o_zwst 2" % wd)
    A("# ---- Dune Wyrm AoE: every 28 slow ticks (~5.6 s) it slams the ground (damage in a 5-block radius) ----")
    A("scoreboard players remove @e[type=orbis:sand_wyrm] o_aoecd 1")
    wa = "@e[type=orbis:sand_wyrm,scores={o_aoecd=..0}]"
    A(ex1(wa, "tellraw @a[r=16] " + rt("§6The Dune Wyrm slams the ground! §7Step back from the 5-block burst!")))
    A(ex1(wa, "playsound mob.ravager.roar @a[r=24] ~ ~ ~ 1 0.8"))
    A(ex1(wa, "effect @a[r=5] instant_damage 1 0 true"))
    A(ex1(wa, "particle minecraft:explosion_manual ~ ~1 ~"))
    A(ex1(wa, "particle minecraft:basic_flame_particle ~1 ~1 ~"))
    A(ex1(wa, "scoreboard players set @s o_aoecd 28"))
    A("# ---- Sun Gate trigger: quest step 3 players who walk up to the Sun Gate open it and wake the Wyrm ----")
    A("execute @e[type=orbis:core,scores={o_zwst=0,o_zw=0}] ~ ~ ~ execute %s ~ ~ ~ function grove/sands/gate" % SANDS_GATE_TRIGGER)
    A("# ---- Zone-2 HUD: refreshed on every active slow tick (5x/s). Skipped while a hunt is active (hunt line wins); boss banner overrides while the Wyrm lives. ----")
    for q in (1, 2, 3):
        sel = "@a[scores={o_on=1,o_z2=1,o_hunt=0,o_zq=%d}]" % q
        A(ex1(sel, "titleraw @s actionbar " + rt(*(HUD_Z2_PREFIX + HUD_Z2_TEXT[q]))))
    A(ex1("@a[scores={o_on=1,o_z2=1,o_hunt=0,o_zq=4,o_zws=..1}]", "titleraw @s actionbar " + rt(*(HUD_Z2_PREFIX + HUD_Z2_BOSS))))
    A(ex1("@a[scores={o_on=1,o_z2=1,o_hunt=0,o_zq=4,o_zws=2}]", "titleraw @s actionbar " + rt(*(HUD_Z2_PREFIX + HUD_Z2_DEAD))))
    A(ex1("@a[scores={o_on=1,o_z2=1,o_hunt=0,o_zq=5}]", "titleraw @s actionbar " + rt(*(HUD_Z2_PREFIX + HUD_Z2_DONE))))
    A("# Boss banner for The Dune Wyrm (no /bossbar in 1.18.12): actionbar while it lives and no hunt is active")
    A("execute @e[type=orbis:sand_wyrm] ~ ~ ~ execute @a[scores={o_on=1,o_hunt=0},r=40] ~ ~ ~ title @s actionbar " + HUD_Z2_BANNER)
    return t
