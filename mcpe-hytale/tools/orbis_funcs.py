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
    c = "o_slow=4" + (("," + conds) if conds else "")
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


def tick_fn():
    t = []
    A = t.append
    A("# Orbis Grove - main tick function (runs every game tick)")
    A("# These two objectives let the first-join guide work even before /function grove/start is run")
    A("scoreboard objectives add o_on dummy")
    A("scoreboard objectives add o_seen dummy")
    A("# Join tracking: adding 0 creates missing scores and leaves existing ones unchanged")
    A("scoreboard players add @a o_seen 0")
    A("scoreboard players add @a o_on 0")
    A("")
    A("# First-join guide: shown once to players who have not started the addon yet")
    welcome = rt("§6§lORBIS GROVE §r§7- Zone 1: Emerald Grove\n",
                 "§fA Hytale-inspired adventure for Minecraft Bedrock 1.18.12.\n",
                 "§7Tap §a[Begin Adventure]§7, or type §a/function grove/start\n",
                 btn("§a[Begin Adventure]", "/function grove/start"), " ",
                 btn("§b[Field Guide]", "/function grove/guide"))
    A(ex1("@a[scores={o_on=0,o_seen=0}]", "tellraw @s " + welcome))
    A(ex1("@a[scores={o_on=0,o_seen=0}]", "playsound random.orb @s ~ ~ ~ 1 1"))
    A(ex1("@a[scores={o_on=0,o_seen=0}]", "scoreboard players set @s o_seen 1"))
    A("")
    A("# Per-player cooldown timers (decrement every tick, floor is negative which is fine)")
    for obj in ("o_cdslash", "o_cdslam", "o_cdboon", "o_cdmine", "o_prompt", "o_hud"):
        A("scoreboard players remove @a[scores={o_on=1}] %s 1" % obj)
    A("")
    A("# Rescue players who wander far away from the Emerald Grove")
    far = "@a[scores={o_on=1},x=0,y=101,z=0,rm=72]"
    A(ex1(far, "tp @s 0 101 7 180 0"))
    A(ex1(far, "tellraw @s " + rt("§7The grove's magic pulls you back to camp.")))
    A("")
    A("# Slow clock on the Grove Core: runs the block below once every 4 game ticks (5 times a second)")
    A("scoreboard players remove @e[type=orbis:core] o_slow 1")
    A("execute @e[type=orbis:core,scores={o_slow=..0}] ~ ~ ~ scoreboard players set @e[type=orbis:core] o_slow 4")
    A("")
    A("# --- SLOW BLOCK: mob counts, quest credit, boss logic ---")
    A(core("", "scoreboard players set @e[type=orbis:core] o_cs 0"))
    A(core("", "execute @e[type=orbis:trork_scout] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cs 1"))
    A(core("", "scoreboard players set @e[type=orbis:core] o_cb 0"))
    A(core("", "execute @e[type=orbis:trork_brute] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cb 1"))
    A(core("", "scoreboard players set @e[type=orbis:core] o_cboss 0"))
    A(core("", "execute @e[type=orbis:varthen] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cboss 1"))
    A("# Deltas: how many Trork Scouts / Brutes died since the last slow tick")
    A(core("", "scoreboard players operation @e[type=orbis:core] o_ds = @e[type=orbis:core] o_ps"))
    A(core("", "scoreboard players operation @e[type=orbis:core] o_ds -= @e[type=orbis:core] o_cs"))
    A(core("", "scoreboard players operation @e[type=orbis:core] o_db = @e[type=orbis:core] o_pb"))
    A(core("", "scoreboard players operation @e[type=orbis:core] o_db -= @e[type=orbis:core] o_cb"))
    A("# Credit Ember Shards and Combat XP: scout = 1 shard / 1 XP, brute = 2 shards / 2 XP")
    cred = "@a[scores={o_on=1,o_quest=1..3}]"
    for cond, src, obj, n in (("o_ds=1..", "o_ds", "o_shards", 1), ("o_ds=1..", "o_ds", "o_cxp", 1),
                              ("o_db=1..", "o_db", "o_shards", 2), ("o_db=1..", "o_db", "o_cxp", 2)):
        for _ in range(n):
            A(core(cond, "scoreboard players operation %s %s += @e[type=orbis:core] %s" % (cred, obj, src)))
    A(core("", "scoreboard players operation @e[type=orbis:core] o_ps = @e[type=orbis:core] o_cs"))
    A(core("", "scoreboard players operation @e[type=orbis:core] o_pb = @e[type=orbis:core] o_cb"))
    A("")
    A("# Quest 2 -> 3: all Trork Scouts in the grove are slain (boss not active)")
    q2c = "o_cs=0,o_bact=0"
    q2 = "execute @a[scores={o_on=1,o_quest=2}] ~ ~ ~ "
    A(core(q2c, q2 + "tellraw @s " + rt("§a[Quest complete] §fThe grove's Trork Scouts are slain! §75 scouts fell. §e+30 coins\n§7New objective: collect §68 Ember Shards§7. Trork Brutes carry two each - hunt them in the western grove.")))
    A(core(q2c, q2 + "playsound random.levelup @s ~ ~ ~ 1 1.2"))
    A(core(q2c, q2 + "particle minecraft:totem_particle ~ ~1 ~"))
    A(core(q2c, q2 + "scoreboard players add @s o_coins 30"))
    A(core(q2c, q2 + "scoreboard players set @s o_quest 3"))
    A("")
    A("# Boss adds: every 14 s (70 slow ticks x 4 game ticks) Varthen summons 2 Trork Scouts (cap: 4 adds)")
    A(core("", "scoreboard players remove @e[type=orbis:core] o_addcd 1"))
    addc = "o_bact=1,o_addcd=..0,o_adds=..2"
    A(core(addc, "summon orbis:trork_scout 33 101 -9"))
    A(core(addc, "summon orbis:trork_scout 33 101 9"))
    A(core(addc, "scoreboard players add @e[type=orbis:core] o_adds 2"))
    A(core("o_bact=1,o_addcd=..0", "scoreboard players set @e[type=orbis:core] o_addcd 70"))
    A("")
    A("# Boss defeated: rewards for every player on quest 5 (named weapon + coins + tokens)")
    bd = "o_bact=1,o_cboss=0"
    p5 = "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ "
    A(core(bd, p5 + "title @s title §aVictory!"))
    A(core(bd, p5 + "title @s subtitle §6Varthen has fallen!"))
    A(core(bd, p5 + "tellraw @s " + rt("§a[Quest complete] §fVarthen, Grove Warden has fallen - the Emerald Grove is saved!\n§eRewards: §6+120 coins§7, §d+3 tokens§7, §fWarden's Edge §7(named sword in your main hand, enchanted), §c+3 Combat XP\n", btn("§b[Skills]", "/function grove/skills"), " ", btn("§e[Menu]", "/function grove/menu"))))
    A(core(bd, p5 + "playsound random.levelup @s ~ ~ ~ 1 1.0"))
    A(core(bd, p5 + "particle minecraft:totem_particle ~ ~1 ~"))
    A(core(bd, p5 + "scoreboard players add @s o_coins 120"))
    A(core(bd, p5 + "scoreboard players add @s o_tokens 3"))
    A(core(bd, p5 + "scoreboard players add @s o_cxp 3"))
    A(core(bd, p5 + "replaceitem entity @s slot.weapon.mainhand 0 netherite_sword 1 0"))
    A(core(bd, p5 + "enchant @s unbreaking 3"))
    A(core(bd, p5 + "enchant @s sharpness 2"))
    A(core(bd, p5 + "scoreboard players set @s o_quest 6"))
    A(core(bd, "kill @e[type=orbis:trork_scout,x=40,y=101,z=0,r=22]"))
    A(core(bd, "scoreboard players set @e[type=orbis:core] o_adds 0"))
    A(core(bd, "scoreboard players set @e[type=orbis:core] o_bact 0"))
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
    A(ex1(trig4, "title @s title §4The Sunken Hall"))
    A(ex1(trig4, "title @s subtitle §7Something stirs beyond the sealed gate..."))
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
    A(ex1(req, "execute @e[type=orbis:varthen] ~ ~ ~ title @a[r=32] title §4Varthen, Grove Warden"))
    A(ex1(req, "execute @e[type=orbis:varthen] ~ ~ ~ title @a[r=32] subtitle §7The Grove Warden awakens"))
    A(ex1(req, "execute @e[type=orbis:varthen] ~ ~ ~ playsound mob.wither.spawn @a[r=32] ~ ~ ~ 1 0.7"))
    A(ex1(req, "scoreboard players set @e[type=orbis:core] o_adds 0"))
    A(ex1(req, "scoreboard players set @e[type=orbis:core] o_addcd 70"))
    A(ex1(req, "scoreboard players set @e[type=orbis:core] o_bact 1"))
    A("# Clear the request flag only after the boss is marked active")
    A(ex1("@e[type=orbis:core,scores={o_breq=1,o_bact=1}]", "scoreboard players set @e[type=orbis:core] o_breq 0"))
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
    A(ex1(aoe, "particle minecraft:basic_flame_particle ~ ~1 ~1"))
    A(ex1(aoe, "particle minecraft:basic_flame_particle ~ ~1 ~-1"))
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
    A("# HUD actionbar (refreshed every 10 ticks for started players)")
    for q in range(1, 7):
        sel = "@a[scores={o_on=1,o_hud=..0,o_quest=%d}]" % q
        A(ex1(sel, "titleraw @s actionbar " + rt(*(HUD_PREFIX + HUD_TEXT[q]))))
    A("scoreboard players set @a[scores={o_on=1,o_hud=..0}] o_hud 10")
    A("")
    A("# Boss banner (1.18.12 has no boss bar command - shown on the actionbar while Varthen lives)")
    A("execute @e[type=orbis:varthen] ~ ~ ~ title @a[r=40] actionbar §4[BOSS] §cVarthen, Grove Warden §8- §fSlay the Warden to save the grove!")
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
        ("@a[scores={o_on=1,o_prompt=..0},x=-10,y=101,z=9,r=4]",
         rt("§6The Ember Vein §7glows in the boulder. ", btn("§e[Mine Ember Vein]", "/function grove/mine"),
            " §8(/function grove/mine)")),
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
    A(ex1(zin, "playsound note.pling @s ~ ~ ~ 1 1.2"))
    A("tag %s add orbis_in_grove" % zin)
    A("tag @a[scores={o_on=1},tag=orbis_in_grove,x=-30,y=101,z=0,rm=18] remove orbis_in_grove")
    A("")
    A("# Zone prompts: the Sunken Hall (east)")
    din = "@a[scores={o_on=1},x=34,y=101,z=0,r=19,tag=!orbis_in_dungeon]"
    A(ex1(din, "tellraw @s " + rt("§4The Sunken Hall§7. Cold stone and old bones. ",
                                   btn("§b[Skills]", "/function grove/skills"), " ",
                                   btn("§e[Menu]", "/function grove/menu"),
                                   " §8(/function grove/skills)")))
    A(ex1(din, "playsound note.pling @s ~ ~ ~ 1 0.8"))
    A("tag %s add orbis_in_dungeon" % din)
    A("tag @a[scores={o_on=1},tag=orbis_in_dungeon,x=34,y=101,z=0,rm=21] remove orbis_in_dungeon")
    return t
