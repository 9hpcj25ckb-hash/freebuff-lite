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
    c = "o_slow=4" + ((",%s" % conds) if conds else "")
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

# v1 had 124 command lines in tick.mcfunction. v1.1 must stay at or under that.
TICK_LINE_BUDGET = 124


def tick_fn():
    t = []
    A = t.append
    A("# Orbis Grove v1.1 - main tick function (runs every game tick)")
    A("# Line budget: keep this file at or under 124 command lines (same as v1).")
    A("scoreboard objectives add o_on dummy")
    A("scoreboard objectives add o_seen dummy")
    A("# Join tracking: adding 0 creates missing scores and leaves existing ones unchanged")
    A("scoreboard players add @a o_seen 0")
    A("scoreboard players add @a o_on 0")
    A("")
    A("# First-join guide: short, shown once to players who have not started yet")
    welcome = rt("§6§lORBIS GROVE §r§7- Emerald Grove\n",
                 "§fSave the grove with §eElder Kweebec §fand the camp.\n",
                 "§7Tap ", btn("§a[Begin Adventure]", "/function grove/start"),
                 " §7or type §a/function grove/start§7. ",
                 btn("§b[Field Guide]", "/function grove/guide"))
    A(ex1("@a[scores={o_on=0,o_seen=0}]", "tellraw @s " + welcome))
    A(ex1("@a[scores={o_on=0,o_seen=0}]", "scoreboard players set @s o_seen 1"))
    A("")
    A("# Per-player timers: skills, mining, prompt delay and HUD refresh")
    for obj in ("o_cdslash", "o_cdslam", "o_cdboon", "o_cdmine", "o_prompt", "o_hud"):
        A("scoreboard players remove @a[scores={o_on=1}] %s 1" % obj)
    A("")
    A("# Rescue players who wander far away from the Emerald Grove")
    A(ex1("@a[scores={o_on=1},x=0,y=101,z=0,rm=72]", "tp @s 0 101 7 180 0"))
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
    A(core("", "scoreboard players set @s o_cboss 0"))
    A(core("", "execute @e[type=orbis:varthen] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cboss 1"))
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
    A("# Credit Ember Shards and Combat XP: scout = 1 shard / 1 XP, brute = 2 shards / 2 XP")
    cred = "@a[scores={o_on=1,o_quest=1..3}]"
    for cond, src, obj, n in (("o_ds=1..", "o_ds", "o_shards", 1), ("o_ds=1..", "o_ds", "o_cxp", 1),
                              ("o_db=1..", "o_db", "o_shards", 2), ("o_db=1..", "o_db", "o_cxp", 2)):
        for _ in range(n):
            A(core(cond, "scoreboard players operation %s %s += @s %s" % (cred, obj, src)))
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
    A("# Boss adds: every 14 s (70 slow ticks x 4 game ticks) Varthen summons 2 Trork Scouts (cap: 4 adds)")
    A(core("", "scoreboard players remove @s o_addcd 1"))
    addc = "o_bact=1,o_addcd=..0,o_adds=..2"
    A(core(addc, "summon orbis:trork_scout 33 101 -9"))
    A(core(addc, "summon orbis:trork_scout 33 101 9"))
    A(core(addc, "scoreboard players add @s o_adds 2"))
    A(core("o_bact=1,o_addcd=..0", "scoreboard players set @s o_addcd 70"))
    A("")
    A("# Boss defeated: rewards for every player on quest 5 (named weapon + coins + tokens)")
    bd = "o_bact=1,o_cboss=0"
    p5 = "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ "
    A(core(bd, p5 + "title @s title §aVictory! §6Varthen has fallen!"))
    A(core(bd, p5 + "tellraw @s " + rt("§a[Quest complete] §fVarthen, Grove Warden has fallen - the Emerald Grove is saved!\n§eRewards: §6+120 coins§7, §d+3 tokens§7, §fWarden's Edge §7(named sword in your main hand, enchanted), §c+3 Combat XP\n",
                                       btn("§b[Skills]", "/function grove/skills"), " ", btn("§e[Menu]", "/function grove/menu"))))
    A(core(bd, p5 + "playsound random.levelup @s ~ ~ ~ 1 1.0"))
    A(core(bd, p5 + "scoreboard players add @s o_coins 120"))
    A(core(bd, p5 + "scoreboard players add @s o_tokens 3"))
    A(core(bd, p5 + "scoreboard players add @s o_cxp 3"))
    A(core(bd, p5 + "replaceitem entity @s slot.weapon.mainhand 0 netherite_sword 1 0"))
    A(core(bd, p5 + "enchant @s unbreaking 3"))
    A(core(bd, p5 + "enchant @s sharpness 2"))
    A(core(bd, p5 + "scoreboard players set @s o_quest 6"))
    A(core(bd, "kill @e[type=orbis:trork_scout,x=40,y=101,z=0,r=22]"))
    A(core(bd, "scoreboard players set @s o_adds 0"))
    A(core(bd, "scoreboard players set @s o_bact 0"))
    A("")
    A("# Quest 3 -> 4: 8 Ember Shards collected")
    q3 = "@a[scores={o_on=1,o_quest=3,o_shards=8..}]"
    A(ex1(q3, "tellraw @s " + rt("§a[Quest complete] §fYou carry §68 Ember Shards§f - the Sunken Hall's seal can be broken.\n§eRewards: §6+30 coins§7, §d+2 tokens\n§7New objective: enter the §cSunken Hall§7 to the east, across the bridge.")))
    A(ex1(q3, "playsound random.levelup @s ~ ~ ~ 1 1.2"))
    A(ex1(q3, "scoreboard players add @s o_tokens 2"))
    A(ex1(q3, "scoreboard players add @s o_coins 30"))
    A(ex1(q3, "scoreboard players set @s o_quest 4"))
    A("")
    A("# Quest 4 -> 5: player reaches the hall trigger in front of the sealed gate")
    trig4 = "@a[scores={o_on=1,o_quest=4},x=25,y=101,z=0,r=4]"
    A(ex1(trig4, "scoreboard players set @e[type=orbis:core] o_breq 1"))
    A(ex1(trig4, "tellraw @s " + rt("§4The seal shatters! §fThe cracked gate opens and §4Varthen, Grove Warden §fawakens in the arena ahead.\n§7Tip: step away when he slams the ground, and use your skills!")))
    A(ex1(trig4, "playsound mob.wither.spawn @s ~ ~ ~ 1 0.8"))
    A(ex1(trig4, "scoreboard players set @s o_quest 5"))
    A("# Quest 5 re-arm: if the boss is not active and a quest-5 player enters the hall, re-summon him")
    A("execute @e[type=orbis:core,scores={o_bact=0}] ~ ~ ~ execute @a[scores={o_on=1,o_quest=5},x=25,y=101,z=0,r=5] ~ ~ ~ scoreboard players set @e[type=orbis:core] o_breq 1")
    A("")
    A("# Boss request: open the sealed gate and summon Varthen")
    req = "@e[type=orbis:core,scores={o_breq=1,o_bact=0}]"
    A(ex1(req, "fill 30 101 -1 30 102 1 air"))
    A(ex1(req, "summon orbis:varthen 40 101 0"))
    A(ex1(req, "scoreboard players set @e[type=orbis:varthen] o_aoecd 100"))
    A(ex1(req, "execute @e[type=orbis:varthen] ~ ~ ~ title @a[r=32] title §4Varthen, Grove Warden §7- the Grove Warden awakens"))
    A(ex1(req, "scoreboard players set @s o_adds 0"))
    A(ex1(req, "scoreboard players set @s o_addcd 70"))
    A(ex1(req, "scoreboard players set @s o_bact 1"))
    A("# Clear the request flag only after the boss is marked active")
    A(ex1("@e[type=orbis:core,scores={o_breq=1,o_bact=1}]", "scoreboard players set @s o_breq 0"))
    A("")
    A("# Boss AoE: every 7 s Varthen slams the ground (damage in a 5-block radius)")
    A("scoreboard players remove @e[type=orbis:varthen] o_aoecd 1")
    aoe = "@e[type=orbis:varthen,scores={o_aoecd=..0}]"
    A(ex1(aoe, "tellraw @a[r=16] " + rt("§4Varthen slams the ground! §7Step back from the 5-block burst!")))
    A(ex1(aoe, "playsound mob.ravager.roar @a[r=24] ~ ~ ~ 1 0.9"))
    A(ex1(aoe, "effect @a[r=5] instant_damage 1 0 true"))
    A(ex1(aoe, "particle minecraft:explosion_manual ~ ~1 ~"))
    A(ex1(aoe, "particle minecraft:basic_flame_particle ~1 ~1 ~"))
    A(ex1(aoe, "particle minecraft:basic_flame_particle ~-1 ~1 ~"))
    A(ex1(aoe, "scoreboard players set @s o_aoecd 140"))
    A("")
    A("# Combat level up: 5 Combat XP per level")
    cx = "@a[scores={o_on=1,o_cxp=5..}]"
    A(ex1(cx, "scoreboard players add @s o_combat 1"))
    A(ex1(cx, "tellraw @s " + rt("§c[Combat Level Up] §fYour Combat level is now §c", sc("o_combat"), "§f.\n§7Keep fighting Trork and beasts to grow stronger.")))
    A(ex1(cx, "playsound random.levelup @s ~ ~ ~ 1 1.4"))
    A(ex1(cx, "scoreboard players remove @s o_cxp 5"))
    A("# Mining level up: 4 Mining XP per level")
    mx = "@a[scores={o_on=1,o_mxp=4..}]"
    A(ex1(mx, "scoreboard players add @s o_mining 1"))
    A(ex1(mx, "tellraw @s " + rt("§b[Mining Level Up] §fYour Mining level is now §b", sc("o_mining"), "§f.\n§7The Ember Vein yields coins and Mining XP.")))
    A(ex1(mx, "playsound random.levelup @s ~ ~ ~ 1 1.4"))
    A(ex1(mx, "scoreboard players remove @s o_mxp 4"))
    A("")
    A("# HUD actionbar (refreshed every 10 ticks for started players). The hunt line overrides the quest step while a hunt is active.")
    for q in range(1, 7):
        sel = "@a[scores={o_on=1,o_hud=..0,o_quest=%d}]" % q
        A(ex1(sel, "titleraw @s actionbar " + rt(*(HUD_PREFIX + HUD_TEXT[q]))))
    A(ex1("@a[scores={o_on=1,o_hud=..0,o_hunt=1}]", "titleraw @s actionbar " + rt(*(HUD_PREFIX + HUNT_HUD))))
    A("# Boss banner (1.18.12 has no boss bar command): refreshed with the HUD while Varthen lives")
    A("execute @e[type=orbis:varthen] ~ ~ ~ execute @a[scores={o_on=1,o_hud=..0},r=40] ~ ~ ~ title @s actionbar §4[BOSS] §cVarthen, Grove Warden §8- §fSlay the Warden to save the grove!")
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
