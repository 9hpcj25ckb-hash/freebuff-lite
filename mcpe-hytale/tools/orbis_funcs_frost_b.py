"""Orbis Grove v1.3 - Frostvault part B: Skadi shop, Snow Strider barter, Frost Rend, dungeon door + tick."""
from orbis_funcs import rt, btn, ex1, sep, sc
from orbis_funcs_frost_a import *  # noqa: F401,F403
from orbis_funcs_frost_a import (HUD_DG_PREFIX, HUD_DG_KEY, HUD_DG_DOOR, HUD_DG_WAVE, HUD_DG_BOSS,
                                 HUD_DG_CHEST, _spend, _not_enough)  # noqa: F401


def shop_blade_fn():
    return _spend("o_coins", 320,
                  _not_enough("coins", "§bRimecleaver", 320, "o_coins"),
                  ["replaceitem entity @s slot.weapon.mainhand 0 netherite_axe 1 0",
                   "enchant @s unbreaking 3",
                   "enchant @s sharpness 3",
                   "tag @s add orbis_skill_rend",
                   "tellraw @s " + rt("§aPurchased §bRimecleaver§a! §7Tier-4 frost blade in your main hand (Unbreaking III + Sharpness III). Unlocked skill: §bFrost Rend§7 (shatters Ice Warden shields). It replaces your previous main-hand item.\n",
                                      btn("§b[Skills]", "/function grove/skills")),
                   "playsound random.anvil_land @s ~ ~ ~ 1 1.0"])


def shop_greaves_fn():
    return _spend("o_coins", 180,
                  _not_enough("coins", "§eFrostguard Leggings", 180, "o_coins"),
                  ["replaceitem entity @s slot.armor.legs 0 iron_leggings 1 0",
                   "tellraw @s " + rt("§aPurchased §eFrostguard Leggings§a! §7They are now in your legs armor slot (replaces your previous leggings)."),
                   "playsound random.orb @s ~ ~ ~ 1 1.2"])


def shop_tonic_fn():
    return _spend("o_coins", 45,
                  _not_enough("coins", "§dFrostberry Tonic", 45, "o_coins"),
                  ["give @s sweet_berries 1 0",
                   "effect @s regeneration 8 1 true",
                   "effect @s resistance 30 0 true",
                   "tellraw @s " + rt("§aPurchased §dFrostberry Tonic§a! §7Regeneration II for 8 s + Resistance for 30 s, and one berry goes into your inventory."),
                   "playsound note.pling @s ~ ~ ~ 1 1.25"])


def shop_light_fn():
    return _spend("o_coins", 60,
                  _not_enough("coins", "§6Frostlight Lantern Kit", 60, "o_coins"),
                  ["give @s lantern 4 0",
                   "give @s torch 16 0",
                   "tellraw @s " + rt("§aPurchased §6Frostlight Lantern Kit§a! §74 Frostlight Lanterns and 16 torches go into your inventory. Place them in the dark Sunken Hall rooms."),
                   "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_heartstone_fn():
    ok = "@s[scores={o_on=1,o_coins=150..,o_wh=2..}]"
    flag = "@s[scores={o_on=1,o_wkc=1}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        "scoreboard players set @s o_wkc 0",
        ex1("@s[scores={o_on=1,o_wh=..1}]", "tellraw @s " + rt("§cNot enough Warden's Hearts. §7The §aHeartstone§7 needs §e2 Warden's Hearts + 150 coins§7 - you have §e", sc("o_wh"), "§7. Defeat Varthen in the Sunken Hall to earn Warden's Hearts.")),
        ex1("@s[scores={o_on=1,o_wh=2..,o_coins=..149}]", "tellraw @s " + rt("§cNot enough coins. §7The §aHeartstone§7 needs §e2 Warden's Hearts + 150 coins§7 - you have §e", sc("o_coins"), "§7 coins.")),
        ex1(ok, "give @s emerald 1 0"),
        ex1(ok, "tellraw @s " + rt("§aCut a §aHeartstone§a from two Warden's Hearts! §7One Heartstone goes into your inventory.")),
        ex1(ok, "playsound random.anvil_land @s ~ ~ ~ 1 1.1"),
        ex1(ok, "scoreboard players set @s o_wkc 1"),
        ex1("@s[scores={o_on=1,o_wkc=1,o_coins=150..}]", "scoreboard players remove @s o_coins 150"),
        ex1(flag, "scoreboard players remove @s o_wh 2"),
        ex1(flag, "scoreboard players set @s o_wkc 0"),
    ]


# ---------------------------------------------------------------------------
# Snow Strider barter (neutral ice creature in Borea; stand within 6 blocks)
# ---------------------------------------------------------------------------
def trade_fn():
    return [
        "tag @a[tag=orbis_strider_near] remove orbis_strider_near",
        "execute @e[type=orbis:snow_strider,r=6,c=1] ~ ~ ~ tag @a[r=6,tag=!orbis_strider_near] add orbis_strider_near",
        "tellraw @s " + rt(sep("§bSnow Strider")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1},tag=!orbis_strider_near]", "tellraw @s " + rt("§bSnow Strider: §7No Snow Strider nearby. Find one roaming the Borea wastes (north of camp) and stand within 6 blocks.")),
        ex1("@s[scores={o_on=1},tag=orbis_strider_near]", "tellraw @s " + rt("§bSnow Strider: §f\"Motes for coin, traveler?\" §7Barter: §b3 Frost Motes -> 40 coins§7. Frost Motes: §e", sc("o_fm"), "§7.\n",
                                                                                 btn("§b[Barter: 3 Frost Motes -> 40 coins]", "/function grove/borea/trade/motes"), " ",
                                                                                 btn("§a[Return to Grove Camp]", "/function grove/travel/camp"))),
        "tag @a[tag=orbis_strider_near] remove orbis_strider_near",
    ]


def trade_motes_fn():
    ok = "@s[scores={o_on=1,o_fm=3..},tag=orbis_strider_near]"
    return [
        "tag @a[tag=orbis_strider_near] remove orbis_strider_near",
        "execute @e[type=orbis:snow_strider,r=6,c=1] ~ ~ ~ tag @a[r=6,tag=!orbis_strider_near] add orbis_strider_near",
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1},tag=!orbis_strider_near]", "tellraw @s " + rt("§bSnow Strider: §7Stand within 6 blocks of a Snow Strider in Borea to barter.")),
        ex1("@s[scores={o_on=1,o_fm=..2},tag=orbis_strider_near]", "tellraw @s " + rt("§bSnow Strider: §f\"Three Frost Motes, friend.\" §7You have §e", sc("o_fm"), "§7 Frost Motes.")),
        ex1(ok, "scoreboard players add @s o_coins 40"),
        ex1(ok, "tellraw @s " + rt("§a[Barter complete] §b-3 Frost Motes§7, §6+40 coins§7. The Snow Strider hums and vanishes into the snow.")),
        ex1(ok, "playsound mob.villager.yes @s ~ ~ ~ 1 1.1"),
        ex1(ok, "scoreboard players remove @s o_fm 3"),
        "tag @a[tag=orbis_strider_near] remove orbis_strider_near",
    ]


# ---------------------------------------------------------------------------
# Frost Rend skill (unlocked by the tier-4 blade Rimecleaver)
# ---------------------------------------------------------------------------
def rend_fn():
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[tag=!orbis_skill_rend,scores={o_on=1}]", "tellraw @s " + rt("§cYou have not learned Frost Rend. §7Buy the §bRimecleaver §7from §bFrost Trader Skadi §7in Borea (320 coins).")),
        ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=1..}]", "tellraw @s " + rt("§7Frost Rend is still recharging.")),
        ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0}]", "effect @e[type=orbis:ice_warden,r=6] instant_damage 1 1 true"),
        ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0}]", "execute @e[type=orbis:ice_warden,r=6,tag=!orbis_shbroken] ~ ~ ~ tag @s add orbis_shbroken"),
        ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0}]", "particle minecraft:critical_hit_emitter ~ ~1 ~"),
        ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0}]", "playsound mob.ravager.bite @s ~ ~ ~ 1 1.1"),
        ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0}]", "tellraw @s " + rt("§b>> §fFrost Rend! §7(Instant Damage II to ice wardens within 6 blocks; their frost shields shatter)")),
        ex1("@s[tag=orbis_skill_rend,scores={o_on=1,o_cdrend=..0}]", "scoreboard players set @s o_cdrend 200"),
    ]


# ---------------------------------------------------------------------------
# grove/dungeon/door - player-run: open the arena door (needs the Frost Key)
# ---------------------------------------------------------------------------
def dungeon_door_fn():
    near = "x=28,y=101,z=0,r=5"
    return [
        "tellraw @s " + rt(sep("§bSunken Hall - Arena Door")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        "scoreboard players operation @s o_dgc = @e[type=orbis:core] o_door",
        ex1("@s[scores={o_on=1},%s,rm=5]" % near, "tellraw @s " + rt("§7Stand up at the frozen arena door in the key room (west wall of the hall) to try it.")),
        ex1("@s[scores={o_on=1,o_dgc=1},%s]" % near, "tellraw @s " + rt("§bThe arena door already stands open. §7Step through and face the three waves.")),
        ex1("@s[scores={o_on=1,o_fkey=0,o_dgc=0},%s]" % near, "tellraw @s " + rt("§cThe arena door is frozen shut. §fYou do not have the §bFrost Key§f.\n§7Get it two ways: clear the guardians in this key room, or finish §bFrostsage Yrsa's§7 chain in §bBorea§7 (zone 3, north: 5 Frost Leapers, 8 Frost Motes).")),
        ex1("@s[scores={o_on=1,o_fkey=1,o_dgc=0},%s]" % near, "execute @e[type=orbis:core,scores={o_door=0}] ~ ~ ~ fill 30 101 -1 30 102 1 air"),
        ex1("@s[scores={o_on=1,o_fkey=1,o_dgc=0},%s]" % near, "execute @e[type=orbis:core] ~ ~ ~ scoreboard players set @s o_door 1"),
        ex1("@s[scores={o_on=1,o_fkey=1,o_dgc=0},%s]" % near, "tellraw @s " + rt("§bThe Frost Key turns and the frozen arena door grinds open!§f\n§7The arena wakes: §b3 waves§7 of frost adds guard Varthen. Wave 1 approaches...")),
        ex1("@s[scores={o_on=1,o_fkey=1,o_dgc=0},%s]" % near, "playsound raid.horn @s ~ ~ ~ 1 1.0"),
    ]


# ---------------------------------------------------------------------------
# grove/dungeon/tick - Sunken Hall dungeon slow tick (only while o_dgp=1, 1 of 4 ticks)
# ---------------------------------------------------------------------------
def dungeon_tick_fn():
    t = []
    A = t.append
    A("# Orbis Grove v1.3 - Sunken Hall dungeon slow tick. Runs ONLY while a player is inside the hall (o_dgp=1), 1 of 4 ticks.")
    A("# Executor @s is the Grove Core. Work: room packs, key room, 3 arena waves, Varthen, final chest, HUD.")
    A("# ---- Counts (dungeon mobs carry tag orbis_dg; arena wave adds also carry orbis_dadd; room packs: orbis_dp1/dp2/dkey) ----")
    A("scoreboard players set @s o_cboss 0")
    A("execute @e[type=orbis:varthen] ~ ~ ~ scoreboard players add @e[type=orbis:core] o_cboss 1")
    for obj, sel in (("o_dl", "@e[type=orbis:frost_leaper,tag=orbis_dadd]"),
                     ("o_di", "@e[type=orbis:ice_warden,tag=orbis_dadd]"),
                     ("o_dpl", "@e[type=orbis:frost_leaper,tag=orbis_dg]"),
                     ("o_dpi", "@e[type=orbis:ice_warden,tag=orbis_dg]"),
                     ("o_dk", "@e[tag=orbis_dkey]"),
                     ("o_p1", "@e[tag=orbis_dp1]"),
                     ("o_p2", "@e[tag=orbis_dp2]")):
        A("scoreboard players set @s %s 0" % obj)
        A("execute %s ~ ~ ~ scoreboard players add @e[type=orbis:core] %s 1" % (sel, obj))
    A("# ---- Hard caps: arena adds max 4 leapers + 3 wardens; whole dungeon max 10 leapers + 6 wardens (cull one per slow tick) ----")
    for obj, n, sel in (("o_dl", 5, "@e[type=orbis:frost_leaper,tag=orbis_dadd,c=1]"),
                        ("o_di", 4, "@e[type=orbis:ice_warden,tag=orbis_dadd,c=1]"),
                        ("o_dpl", 11, "@e[type=orbis:frost_leaper,tag=orbis_dg,c=1]"),
                        ("o_dpi", 7, "@e[type=orbis:ice_warden,tag=orbis_dg,c=1]")):
        A("execute @s[scores={%s=%d..}] ~ ~ ~ kill %s" % (obj, n, sel))
        A("execute @s[scores={%s=%d..}] ~ ~ ~ scoreboard players remove @s %s 1" % (obj, n, obj))
    A("# ---- Key room: key guardians dead (o_dk=0) while the dungeon is active -> players inside without the key get the Frost Key ----")
    kd = "execute @s[scores={o_dgact=1,o_dk=0}] ~ ~ ~ "
    A(kd + "title @a[scores={o_on=1,o_dg=1}] title §bFrost Key!")
    A(kd + "tellraw @a[scores={o_on=1,o_dg=1,o_fkey=0}] " + rt("§b[Sunken Hall] §fThe key-room guardians fall - a §bFrost Key§f drops into your hands!\n§7Approach the frozen arena door (east wall of this room) and type §a/function grove/dungeon/door§7 or tap a prompt there."))
    A(kd + "give @a[scores={o_on=1,o_dg=1,o_fkey=0}] iron_nugget 1 0")
    A(kd + "playsound random.levelup @a[scores={o_on=1,o_dg=1,o_fkey=0}] ~ ~ ~ 1 1.2")
    A(kd + "scoreboard players set @a[scores={o_on=1,o_dg=1,o_fkey=0}] o_fkey 1")
    A("# ---- Side-room chests: pack dead (o_p1=0 / o_p2=0), player at the chest, flag 0 -> one-time reward per player ----")
    for flag, cnt, x, z, label in (("o_dc1", "o_p1", 22, -11, "north"), ("o_dc2", "o_p2", 22, 11, "south")):
        cs = "@a[scores={o_on=1,o_dg=1,%s=0},x=%d,y=101,z=%d,r=3]" % (flag, x, z)
        c = "execute @s[scores={%s=0}] ~ ~ ~ " % cnt
        A(c + "tellraw %s %s" % (cs, rt("§b[%s side room] §fThe pack is slain - the chest is yours. §e+25 coins, +1 Combat XP, +2 Frost Motes§f, plus a Golden Apple and 2 Frost Mote items." % label)))
        A(c + "scoreboard players add %s o_coins 25" % cs)
        A(c + "scoreboard players add %s o_cxp 1" % cs)
        A(c + "give %s golden_apple 1 0" % cs)
        A(c + "give %s snowball 2 0" % cs)
        A(c + "playsound random.orb %s ~ ~ ~ 1 1.2" % cs)
        A(c + "scoreboard players set %s %s 1" % (cs, flag))
    A("# ---- Varthen boss defeat (o_bact=1 and no Varthen alive): quest-5 reward, Warden's Heart for everyone in the hall, final chest appears ----")
    bd = "execute @s[scores={o_bact=1,o_cboss=0}] ~ ~ ~ "
    p5 = "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ "
    A(bd + "title @a[scores={o_on=1,o_quest=5}] title §aVictory! §6Varthen has fallen!")
    A(bd + "tellraw @a[scores={o_on=1,o_quest=5}] " + rt("§a[Quest complete] §fVarthen, Grove Warden has fallen - the Emerald Grove is saved!\n§eRewards: §6+120 coins§7, §d+3 tokens§7, §fWarden's Edge §7(named sword in your main hand, enchanted), §c+3 Combat XP§7, §c+1 Warden's Heart\n§bThe final reward chest has appeared at the east end of the arena.\n",
                                                            btn("§b[Skills]", "/function grove/skills"), " ", btn("§e[Menu]", "/function grove/menu")))
    A(bd + "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ scoreboard players add @s o_coins 120")
    A(bd + "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ scoreboard players add @s o_tokens 3")
    A(bd + "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ scoreboard players add @s o_cxp 3")
    A(bd + "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ replaceitem entity @s slot.weapon.mainhand 0 netherite_sword 1 0")
    A(bd + "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ enchant @s unbreaking 3")
    A(bd + "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ enchant @s sharpness 2")
    A(bd + "execute @a[scores={o_on=1,o_quest=5}] ~ ~ ~ scoreboard players set @s o_quest 6")
    A(bd + "scoreboard players add @a[scores={o_on=1,o_dg=1}] o_wh 1")
    A(bd + "kill @e[tag=orbis_dadd]")
    A(bd + "kill @e[type=orbis:trork_scout,x=40,y=101,z=0,r=22]")
    A(bd + "setblock 44 101 0 chest")
    A(bd + "particle minecraft:totem_particle 44 102 0")
    A(bd + "playsound random.levelup @a[scores={o_on=1,o_dg=1}] ~ ~ ~ 1 0.9")
    A(bd + "scoreboard players set @s o_dwv 5")
    A(bd + "scoreboard players set @s o_adds 0")
    A(bd + "scoreboard players set @s o_bact 0")
    A("# ---- Final reward chest (o_dwv=5, player at the chest): repeat claim first, then first clear; any claim re-arms the arena ----")
    ch = "x=44,y=101,z=0,r=3"
    rsel = "@a[scores={o_on=1,o_dg=1,o_dfc=1},%s]" % ch
    fsel = "@a[scores={o_on=1,o_dg=1,o_dfc=0},%s]" % ch
    c5 = "execute @s[scores={o_dwv=5}] ~ ~ ~ "
    A(c5 + "tellraw %s %s" % (rsel, rt("§b[Final chest - repeat clear] §e+35 coins, +1 Combat XP§f, 1 Frost Mote item. The one-time first-clear reward was already yours.")))
    A(c5 + "scoreboard players add %s o_coins 35" % rsel)
    A(c5 + "scoreboard players add %s o_cxp 1" % rsel)
    A(c5 + "give %s snowball 1 0" % rsel)
    A(c5 + "playsound random.orb %s ~ ~ ~ 1 1.2" % rsel)
    A(c5 + "tellraw %s %s" % (fsel, rt("§b[Final chest - first clear!] §e+100 coins, +2 tokens, +2 Combat XP§f, 2 Frost Mote items, a Golden Apple and 1 Warden's Heart. Repeat clears pay less.")))
    A(c5 + "scoreboard players add %s o_coins 100" % fsel)
    A(c5 + "scoreboard players add %s o_tokens 2" % fsel)
    A(c5 + "scoreboard players add %s o_cxp 2" % fsel)
    A(c5 + "scoreboard players add %s o_wh 1" % fsel)
    A(c5 + "give %s snowball 2 0" % fsel)
    A(c5 + "give %s golden_apple 1 0" % fsel)
    A(c5 + "playsound random.levelup %s ~ ~ ~ 1 1.1" % fsel)
    A(c5 + "scoreboard players set %s o_dfc 1" % fsel)
    A("# Any player at the chest while o_dwv=5 has just been paid: re-arm the arena (o_dwv 0, chest removed, wave 1 follows)")
    A("execute @a[scores={o_on=1,o_dg=1},%s] ~ ~ ~ execute @e[type=orbis:core,scores={o_dwv=5}] ~ ~ ~ scoreboard players set @s o_dwv 0" % ch)
    A("execute @a[scores={o_on=1,o_dg=1},%s] ~ ~ ~ execute @e[type=orbis:core,scores={o_dwv=0,o_door=1}] ~ ~ ~ setblock 44 101 0 air" % ch)
    A("# ---- Arena waves (one step per slow tick, highest state first so a fresh wave is only counted next tick) ----")
    A("# Boss wake: wave 3 cleared -> Varthen awakens")
    wake = "execute @s[scores={o_dgact=1,o_dwv=3,o_bact=0,o_dl=0,o_di=0}] ~ ~ ~ "
    A(wake + "summon orbis:varthen 40 101 0")
    A(wake + "scoreboard players set @e[type=orbis:varthen] o_aoecd 25")
    A(wake + "execute @e[type=orbis:varthen] ~ ~ ~ title @a[scores={o_on=1},r=34] title §4Varthen, Grove Warden §7- the Grove Warden awakens!")
    A(wake + "title @a[scores={o_on=1,o_dg=1}] subtitle §7Wave 3 cleared - step back from his slam")
    A(wake + "tellraw @a[scores={o_on=1,o_dg=1}] " + rt("§4Varthen awakens! §fThe arena waves are broken. Step back when he slams the ground, and use your skills!"))
    A(wake + "playsound raid.horn @a[scores={o_on=1,o_dg=1}] ~ ~ ~ 1 0.9")
    A(wake + "scoreboard players set @s o_adds 0")
    A(wake + "scoreboard players set @s o_addcd 70")
    A(wake + "scoreboard players set @s o_bact 1")
    A("execute @s[scores={o_dgact=1,o_dwv=3,o_bact=1}] ~ ~ ~ scoreboard players set @s o_dwv 4")
    waves = [
        (2, 3, 2, "Wave 3/3: 2 Frost Leapers and 2 Ice Wardens!", ["orbis:frost_leaper 35 101 -8", "orbis:frost_leaper 35 101 8", "orbis:ice_warden 43 101 -6", "orbis:ice_warden 43 101 6"]),
        (1, 2, 1, "Wave 2/3: 2 Frost Leapers and an Ice Warden!", ["orbis:frost_leaper 36 101 -6", "orbis:frost_leaper 36 101 6", "orbis:ice_warden 42 101 0"]),
    ]
    for cur, nxt, alive, msg, mobs in waves:
        w = "execute @s[scores={o_dgact=1,o_dwv=%d,o_dl=0,o_di=0}] ~ ~ ~ " % cur
        for m in mobs:
            A(w + "summon " + m)
        A(w + "execute @e[x=34,y=101,z=0,r=22,tag=!orbis_dg] ~ ~ ~ tag @s add orbis_dadd")
        A(w + "execute @e[x=34,y=101,z=0,r=22,tag=!orbis_dg] ~ ~ ~ tag @s add orbis_dg")
        A(w + "tellraw @a[scores={o_on=1,o_dg=1}] " + rt("§b[Sunken Hall] §f" + msg))
        A(w + "playsound mob.wither.spawn @a[scores={o_on=1,o_dg=1}] ~ ~ ~ 1 1.4")
        A(w + "scoreboard players set @s o_dwv %d" % nxt)
    w1 = "execute @s[scores={o_dgact=1,o_door=1,o_dwv=0}] ~ ~ ~ "
    for m in ("orbis:frost_leaper 36 101 -6", "orbis:frost_leaper 36 101 6", "orbis:frost_leaper 40 101 0"):
        A(w1 + "summon " + m)
    A(w1 + "execute @e[x=34,y=101,z=0,r=22,tag=!orbis_dg] ~ ~ ~ tag @s add orbis_dadd")
    A(w1 + "execute @e[x=34,y=101,z=0,r=22,tag=!orbis_dg] ~ ~ ~ tag @s add orbis_dg")
    A(w1 + "tellraw @a[scores={o_on=1,o_dg=1}] " + rt("§b[Sunken Hall] §fWave 1/3: 3 Frost Leapers rush the arena!"))
    A(w1 + "playsound mob.wither.spawn @a[scores={o_on=1,o_dg=1}] ~ ~ ~ 1 1.6")
    A(w1 + "scoreboard players set @s o_dwv 1")
    A("# ---- Varthen fight: ground slam every 35 slow ticks (~7 s), 2 Trork Scout adds every 70 slow ticks (max 4) ----")
    A("scoreboard players remove @e[type=orbis:varthen] o_aoecd 1")
    aoe = "@e[type=orbis:varthen,scores={o_aoecd=..0}]"
    A(ex1(aoe, "tellraw @a[r=16] " + rt("§4Varthen slams the ground! §7Step back from the 5-block burst!")))
    A(ex1(aoe, "playsound mob.ravager.roar @a[r=24] ~ ~ ~ 1 0.9"))
    A(ex1(aoe, "effect @a[r=5] instant_damage 1 0 true"))
    A(ex1(aoe, "particle minecraft:explosion_manual ~ ~1 ~"))
    A(ex1(aoe, "scoreboard players set @s o_aoecd 35"))
    A("scoreboard players remove @s o_addcd 1")
    addc = "execute @s[scores={o_bact=1,o_addcd=..0,o_adds=..2}] ~ ~ ~ "
    A(addc + "summon orbis:trork_scout 33 101 -9")
    A(addc + "summon orbis:trork_scout 33 101 9")
    A("execute @s[scores={o_bact=1,o_addcd=..0,o_adds=..2}] ~ ~ ~ scoreboard players add @s o_adds 2")
    A("execute @s[scores={o_bact=1,o_addcd=..0}] ~ ~ ~ scoreboard players set @s o_addcd 70")
    A("# ---- Dungeon HUD: one actionbar line for players inside (o_dg=1); zone-1 quest HUD skips o_dg=1, hunt line wins ----")
    A("scoreboard players operation @a[scores={o_on=1,o_dg=1}] o_dwk = @e[type=orbis:core] o_dwv")
    dg = "@a[scores={o_on=1,o_dg=1,o_hunt=0"
    A(ex1(dg + ",o_fkey=0}]", "titleraw @s actionbar " + rt(*(HUD_DG_PREFIX + HUD_DG_KEY))))
    A("execute @s[scores={o_door=0}] ~ ~ ~ titleraw %s,o_fkey=1}] actionbar %s" % (dg, rt(*(HUD_DG_PREFIX + HUD_DG_DOOR))))
    A("execute @s[scores={o_door=1,o_bact=0,o_dwv=1..3}] ~ ~ ~ titleraw %s}] actionbar %s" % (dg, rt(*(HUD_DG_PREFIX + HUD_DG_WAVE))))
    A("execute @s[scores={o_bact=1}] ~ ~ ~ titleraw %s}] actionbar %s" % (dg, rt(*(HUD_DG_PREFIX + HUD_DG_BOSS))))
    A("execute @s[scores={o_dwv=5}] ~ ~ ~ titleraw %s}] actionbar %s" % (dg, rt(*(HUD_DG_PREFIX + HUD_DG_CHEST))))
    A("# Door prompt (8 s timer): tells the player the command/button in the key room")
    pr = "@a[x=28,y=101,z=0,r=5,scores={o_on=1,o_dg=1,o_prompt=..0}]"
    A(ex1(pr, "tellraw @s " + rt("§bThe frozen arena door. ", btn("§b[Open the Arena Door]", "/function grove/dungeon/door"), " §8(/function grove/dungeon/door)")))
    A(ex1(pr, "scoreboard players set @s o_prompt 160"))
    A("# ---- Activation (last): first dungeon tick with a player inside spawns the room packs; o_dgact=1 marks the dungeon live ----")
    act = "execute @s[scores={o_dgact=0}] ~ ~ ~ "
    for m in ("orbis:frost_leaper 22 101 -9", "orbis:frost_leaper 23 101 -12", "orbis:ice_warden 21 101 -10",
              "orbis:frost_leaper 22 101 9", "orbis:frost_leaper 23 101 12", "orbis:ice_warden 21 101 10",
              "orbis:frost_leaper 28 101 -3", "orbis:frost_leaper 28 101 3", "orbis:ice_warden 29 101 0"):
        A(act + "summon " + m)
    A(act + "execute @e[x=34,y=101,z=0,r=22] ~ ~ ~ tag @s add orbis_dg")
    A(act + "execute @e[x=22,y=101,z=-9,r=6,tag=orbis_dg] ~ ~ ~ tag @s add orbis_dp1")
    A(act + "execute @e[x=22,y=101,z=9,r=6,tag=orbis_dg] ~ ~ ~ tag @s add orbis_dp2")
    A(act + "execute @e[x=28,y=101,z=0,r=5,tag=orbis_dg] ~ ~ ~ tag @s add orbis_dkey")
    A(act + "tellraw @a[scores={o_on=1,o_dg=1}] " + rt("§b[Sunken Hall] §fCold stone and old bones. Two side rooms hold packs and a chest each; the guardians in the key room (west wing) drop the §bFrost Key§f. Then open the arena door."))
    A(act + "scoreboard players set @s o_dgact 1")
    return t


def build_frost_functions():
    return {
        "grove/gates": gates_fn(),
        "grove/borea/tick": borea_tick_fn(),
        "grove/travel/borea": travel_borea_fn(),
        "grove/borea/npc/yrsa": yrsa_fn(),
        "grove/borea/npc/yrsa_accept": yrsa_accept_fn(),
        "grove/borea/npc/yrsa_step1": yrsa_step1_fn(),
        "grove/borea/npc/yrsa_step2": yrsa_step2_fn(),
        "grove/borea/npc/yrsa_leapers": yrsa_leapers_fn(),
        "grove/borea/npc/skadi": skadi_fn(),
        "grove/borea/shop/blade": shop_blade_fn(),
        "grove/borea/shop/greaves": shop_greaves_fn(),
        "grove/borea/shop/tonic": shop_tonic_fn(),
        "grove/borea/shop/light": shop_light_fn(),
        "grove/borea/shop/heartstone": shop_heartstone_fn(),
        "grove/borea/trade": trade_fn(),
        "grove/borea/trade/motes": trade_motes_fn(),
        "grove/skills/rend": rend_fn(),
        "grove/dungeon/door": dungeon_door_fn(),
        "grove/dungeon/tick": dungeon_tick_fn(),
    }
