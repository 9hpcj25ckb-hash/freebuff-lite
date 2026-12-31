"""Orbis Grove v1.2 - Howling Sands (zone 2) function generators.

All functions here are player-run (/function or chat buttons) except:
  * grove/sands/tick  - zone-2 slow tick, called ONLY from grove/tick's gated line
                        (o_slow=4 AND o_zp=1), so it sleeps unless a player is in zone 2
  * grove/sands/gate  - called only from grove/sands/tick's Sun Gate trigger (also asleep)
"""
from orbis_funcs import rt, btn, ex1, sep, sc, HUD_PREFIX


# ---------------------------------------------------------------------------
# Travel + waypoint NPC
# ---------------------------------------------------------------------------
Z2_SCORES = ("o_zq", "o_zsh", "o_zfw", "o_z2", "o_zws", "o_zwc", "o_zkc", "o_ws")


def travel_sands_fn():
    lines = []
    A = lines.append
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")))
    for obj in Z2_SCORES:
        A(ex1("@s[scores={o_on=1}]", "scoreboard players add @s %s 0" % obj))
    ok = "@s[scores={o_on=1}]"
    A(ex1(ok, "tp @s 66 101 0 -90 0"))
    A(ex1(ok, "scoreboard players set @s o_z2 1"))
    A(ex1(ok, "scoreboard players set @s o_z3 0"))
    A(ex1(ok, "scoreboard players set @s o_dg 0"))
    A(ex1(ok, "title @s title §6Howling Sands"))
    A(ex1(ok, "title @s subtitle §7Zone 2 - Howling Sands camp"))
    A(ex1(ok, "tellraw @s " + rt("§6Welcome to §eHowling Sands§6 (zone 2)! §fSandsage Nara (teal pavilion, left of the campfire) gives the zone-2 quest. Dune Trader Hakim (yellow awning) sells desert gear. The wastes and the Dune Arena lie east. Return with §a/function grove/travel/camp§f.")))
    A(ex1(ok, "playsound random.orb @s ~ ~ ~ 1 1.1"))
    return lines


def travel_camp_fn():
    ok = "@s[scores={o_on=1}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1(ok, "scoreboard players set @s o_z2 0"),
        ex1(ok, "scoreboard players set @s o_z3 0"),
        ex1(ok, "scoreboard players set @s o_dg 0"),
        ex1(ok, "tp @s 0 101 7 180 0"),
        ex1(ok, "tellraw @s " + rt("§7You return to the Emerald Grove camp.")),
        ex1(ok, "playsound random.orb @s ~ ~ ~ 1 1.2"),
    ]


def wayfinder_fn():
    return [
        "tellraw @s " + rt(sep("§6Sands Wayfinder")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§6Sands Wayfinder: §fBegin your journey first, traveler. ",
                                                       btn("§a[Begin Adventure]", "/function grove/start"))),
        ex1("@s[scores={o_on=1}]", "tellraw @s " + rt("§6Sands Wayfinder: §fThe desert of §eHowling Sands§f (zone 2) lies east. I keep the waystone at the grove gate - one step and you stand in the Howling Sands camp.\n§7There: §eSandsage Nara§7 (quests), §bDune Trader Hakim§7 (zone-2 gear), Sand Skitters, Dune Brutes, friendly Dune Nomads and the §6Dune Wyrm§7.\n",
                                                       btn("§6[Travel: Howling Sands]", "/function grove/travel/sands"), " ",
                                                       btn("§b[Travel: Borea]", "/function grove/travel/borea"), " ",
                                                       btn("§b[Field Guide]", "/function grove/guide"))),
        ex1("@s[scores={o_on=1}]", "tellraw @s " + rt("§bSands Wayfinder: §fNorth of the grove lies §bBorea§f (zone 3), a frozen highland of Frost Leapers, shielded Ice Wardens and friendly Snow Striders. §bFrostsage Yrsa§f gives the Frost Key quest and §bFrost Trader Skadi§f sells frost gear; the §bSunken Hall§f awaits beyond.\n",
                                                       btn("§b[Travel: Borea]", "/function grove/travel/borea"))),
        "tellraw @s " + rt(btn("§d[Field Guide]", "/function grove/guide"), " ",
                           btn("§a[Return to Camp]", "/function grove/travel/camp"), " ",
                           btn("§e[Menu]", "/function grove/menu")),
    ]


# ---------------------------------------------------------------------------
# Sun Gate (called from grove/sands/tick trigger with @s = the quest-3 player)
# ---------------------------------------------------------------------------
def gate_fn():
    sel = "@s[scores={o_on=1,o_zq=3},x=106,y=101,z=0,r=6]"
    lines = [
        ex1(sel, "fill 108 101 -1 108 102 1 air"),
        ex1(sel, "summon orbis:sand_wyrm 116 101 0"),
        ex1(sel, "scoreboard players set @e[type=orbis:sand_wyrm] o_aoecd 30"),
        ex1(sel, "execute @e[type=orbis:sand_wyrm] ~ ~ ~ title @a[r=34] title §6The Dune Wyrm awakens!"),
        ex1(sel, "execute @e[type=orbis:sand_wyrm] ~ ~ ~ title @a[r=34] subtitle §7Howling Sands boss - step back from its slam"),
        ex1(sel, "summon orbis:sand_skitter 119 101 4"),
        ex1(sel, "summon orbis:sand_skitter 119 101 -4"),
        ex1(sel, "scoreboard players set @e[type=orbis:core] o_zwst 1"),
        ex1(sel, "tellraw @s " + rt("§6The Sun Gate opens! §fThe §eDune Wyrm§f rises from the Dune Arena. §7It slams the ground around it - step back when it roars, then strike. Report to §eSandsage Nara§7 after the kill.")),
        ex1(sel, "playsound raid.horn @s ~ ~ ~ 1 0.9"),
        ex1(sel, "scoreboard players set @s o_zws 0"),
        ex1(sel, "scoreboard players set @s o_zq 4"),
    ]
    return lines


# ---------------------------------------------------------------------------
# Sandsage Nara (zone-2 quest giver, 3-step chain + boss turn-in)
# ---------------------------------------------------------------------------
def nara_fn():
    n = []
    A = n.append
    A("tellraw @s " + rt(sep("§eSandsage Nara")))
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§eSandsage Nara: §fThe desert wakes, traveler. Begin your journey first. ",
                                                     btn("§a[Begin Adventure]", "/function grove/start"))))
    # live copy of the Sand Skitter count so the dialog can show progress
    A("scoreboard players operation @s o_zkc = @e[type=orbis:core] o_zks")
    A(ex1("@s[scores={o_on=1,o_zq=0}]", "tellraw @s " + rt("§eSandsage Nara: §fThe §cSand Skitters§f swarm the Howling Sands wastes east of camp. Slay §c5§f of them, then return to me.\n§7Quest 1 of 3: Cleanse the Howling Sands.\n",
                                                           btn("§a[Accept: Cleanse the Howling Sands]", "/function grove/sands/npc/nara_accept"))))
    A(ex1("@s[scores={o_on=1,o_zq=1,o_zkc=0}]", "tellraw @s " + rt("§eSandsage Nara: §fThe five Sand Skitters are slain - well struck! Claim your reward.\n",
                                                                    btn("§a[Turn in: 40 coins + 3 Combat XP]", "/function grove/sands/npc/nara_step1"))))
    A(ex1("@s[scores={o_on=1,o_zq=1,o_zkc=1..}]", "tellraw @s " + rt("§eSandsage Nara: §fSand Skitters still roam the wastes: §c", sc("o_zkc"), "§f left. Slay them all, then return.")))
    A(ex1("@s[scores={o_on=1,o_zq=2}]", "tellraw @s " + rt("§eSandsage Nara: §fBring me §68 Sun Shards§f for the §6Sun Key§f. Every Sand Skitter pays one Sun Shard.\n§7Sun Shards: §e", sc("o_zsh"), "§7/8\n",
                                                               btn("§a[Turn in: 8 Sun Shards -> Sun Key]", "/function grove/sands/npc/nara_step2"), " ",
                                                               btn("§6[Send more skitters]", "/function grove/sands/npc/nara_skitters"))))
    A(ex1("@s[scores={o_on=1,o_zq=3}]", "tellraw @s " + rt("§eSandsage Nara: §fYou hold the §6Sun Key§f. Follow the sandstone road east to the §6Dune Arena§f and step up to the §6Sun Gate§f. The gate will open and the §eDune Wyrm§f will wake.\n§7Quest 3 of 3: open the Sun Gate and defeat the Dune Wyrm.")))
    A(ex1("@s[scores={o_on=1,o_zq=4,o_zws=2}]", "tellraw @s " + rt("§eSandsage Nara: §fThe §eDune Wyrm§f has fallen! Claim your reward - the first kill pays far more.\n",
                                                                  btn("§a[Claim Wyrm reward]", "/function grove/sands/npc/nara_turnin"), " ",
                                                                  btn("§6[Re-arm the Sun Gate]", "/function grove/sands/npc/nara_rearm"))))
    A(ex1("@s[scores={o_on=1,o_zq=4,o_zws=..1}]", "tellraw @s " + rt("§eSandsage Nara: §fThe §eDune Wyrm§f still lives at the Dune Arena! Step back from its slam and strike back.\n",
                                                                    btn("§6[Re-arm the Sun Gate]", "/function grove/sands/npc/nara_rearm"))))
    A(ex1("@s[scores={o_on=1,o_zq=5}]", "tellraw @s " + rt("§eSandsage Nara: §aThe Howling Sands are safe because of you.§f The Dune Wyrm sleeps again. Want to fight it once more? The first reward was yours; each repeat kill pays a smaller purse.\n",
                                                           btn("§6[Challenge the Wyrm again]", "/function grove/sands/npc/nara_rearm"), " ",
                                                           btn("§a[Trader Hakim]", "/function grove/sands/npc/hakim"))))
    A("tellraw @s " + rt(btn("§b[Dune Trader Hakim]", "/function grove/sands/npc/hakim"), " ",
                         btn("§a[Return to Grove Camp]", "/function grove/travel/camp"), " ",
                         btn("§e[Menu]", "/function grove/menu")))
    return n


def nara_accept_fn():
    ok = "@s[scores={o_on=1,o_zq=0}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1,o_zq=1..}]", "tellraw @s " + rt("§eSandsage Nara: §fYou already carry the desert quest. Keep going!")),
        ex1(ok, "tellraw @s " + rt("§a[Quest accepted] §fCleanse the Howling Sands: slay the §c5 Sand Skitters§f in the wastes east of camp, then report to §eSandsage Nara§f.\n§7Reward: §e40 coins§7, §c3 Combat XP§7. Progress shows on the actionbar.")),
        ex1(ok, "playsound random.levelup @s ~ ~ ~ 1 1.2"),
        ex1(ok, "scoreboard players set @s o_zq 1"),
    ]


def nara_step1_fn():
    ok = "@s[scores={o_on=1,o_zq=1,o_zkc=0}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        "scoreboard players operation @s o_zkc = @e[type=orbis:core] o_zks",
        ex1("@s[scores={o_on=1,o_zq=0}]", "tellraw @s " + rt("§eSandsage Nara: §fTalk to me and accept the quest first.")),
        ex1("@s[scores={o_on=1,o_zq=2..}]", "tellraw @s " + rt("§eSandsage Nara: §fThat step is already done.")),
        ex1("@s[scores={o_on=1,o_zq=1,o_zkc=1..}]", "tellraw @s " + rt("§eSandsage Nara: §fNot yet. Sand Skitters still roam the wastes: §c", sc("o_zkc"), "§f left.")),
        ex1(ok, "scoreboard players add @s o_coins 40"),
        ex1(ok, "scoreboard players add @s o_cxp 3"),
        ex1(ok, "tellraw @s " + rt("§a[Quest complete] §fThe five Sand Skitters are slain! §eRewards: +40 coins, +3 Combat XP§f.\n§7New objective: collect §68 Sun Shards§7. Each Sand Skitter pays one - ask me to send more skitters when the wastes are empty.\n",
                                   btn("§e[Sandsage Nara]", "/function grove/sands/npc/nara"))),
        ex1(ok, "playsound random.levelup @s ~ ~ ~ 1 1.3"),
        ex1(ok, "scoreboard players set @s o_zq 2"),
    ]


def nara_skitters_fn():
    ok = "@s[scores={o_on=1,o_zq=2,o_zkc=..2}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        "scoreboard players operation @s o_zkc = @e[type=orbis:core] o_zks",
        ex1("@s[scores={o_on=1,o_zq=0..1}]", "tellraw @s " + rt("§eSandsage Nara: §fFinish the five skitters first; then I will send more for the Sun Shards.")),
        ex1("@s[scores={o_on=1,o_zq=3..}]", "tellraw @s " + rt("§eSandsage Nara: §fYou no longer need skitters for the Sun Shards.")),
        ex1("@s[scores={o_on=1,o_zq=2,o_zkc=3..}]", "tellraw @s " + rt("§eSandsage Nara: §fSand Skitters still roam the wastes: §c", sc("o_zkc"), "§f left. Slay them first - I send more when two or fewer remain.")),
        ex1(ok, "summon orbis:sand_skitter 88 101 -10"),
        ex1(ok, "summon orbis:sand_skitter 92 101 6"),
        ex1(ok, "summon orbis:sand_skitter 98 101 -8"),
        ex1(ok, "tellraw @s " + rt("§eSandsage Nara: §fI call §c3 Sand Skitters§f out of the sand east of camp. Each one pays a §6Sun Shard§f.")),
        ex1(ok, "particle minecraft:basic_smoke_particle 92 101 -8"),
        ex1(ok, "playsound mob.villager.yes @s ~ ~ ~ 1 1"),
    ]


def nara_step2_fn():
    ok = "@s[scores={o_on=1,o_zq=2,o_zsh=8..}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1,o_zq=0..1}]", "tellraw @s " + rt("§eSandsage Nara: §fFinish the first step before turning in Sun Shards.")),
        ex1("@s[scores={o_on=1,o_zq=3..}]", "tellraw @s " + rt("§eSandsage Nara: §fThe Sun Key is already forged.")),
        ex1("@s[scores={o_on=1,o_zq=2,o_zsh=..7}]", "tellraw @s " + rt("§eSandsage Nara: §fNot yet. Sun Shards: §e", sc("o_zsh"), "§f/8.")),
        # rewards and messages first, then the 8 shards are taken, then the quest step flips (state changes last)
        ex1(ok, "scoreboard players add @s o_coins 60"),
        ex1(ok, "scoreboard players add @s o_cxp 4"),
        ex1(ok, "give @s blaze_rod 1 0"),
        ex1(ok, "tellraw @s " + rt("§a[Quest complete] §fEight Sun Shards forged into the §6Sun Key§f! §eRewards: +60 coins, +4 Combat XP, Sun Key§f.\n§7New objective: follow the sandstone road east to the §6Sun Gate§f at the Dune Arena and open it.\n",
                                   btn("§e[Sandsage Nara]", "/function grove/sands/npc/nara"))),
        ex1(ok, "playsound random.levelup @s ~ ~ ~ 1 1.35"),
        ex1(ok, "scoreboard players set @s o_zq 3"),
        ex1("@s[scores={o_on=1,o_zq=3,o_zsh=8..}]", "scoreboard players remove @s o_zsh 8"),
    ]


def nara_turnin_fn():
    first = "@s[scores={o_on=1,o_zq=4,o_zws=2,o_zfw=0}]"
    rep = "@s[scores={o_on=1,o_zq=4,o_zws=2,o_zfw=1}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1,o_zq=0..3}]", "tellraw @s " + rt("§eSandsage Nara: §fThere is no Wyrm reward to claim yet.")),
        ex1("@s[scores={o_on=1,o_zq=5}]", "tellraw @s " + rt("§eSandsage Nara: §fYou already claimed the Wyrm reward. Use §6[Challenge the Wyrm again]§f for a repeat kill.")),
        ex1("@s[scores={o_on=1,o_zq=4,o_zws=..1}]", "tellraw @s " + rt("§eSandsage Nara: §fThe §eDune Wyrm§f still lives - slay it at the Dune Arena first. If the arena is empty after a rebuild, use §6[Re-arm the Sun Gate]§f.")),
        # ---- first kill: one-time reward (o_zfw 0 -> 1, survives /function grove/start) ----
        ex1(first, "scoreboard players add @s o_coins 150"),
        ex1(first, "scoreboard players add @s o_tokens 3"),
        ex1(first, "scoreboard players add @s o_cxp 5"),
        ex1(first, "scoreboard players add @s o_ws 2"),
        ex1(first, "give @s prismarine_crystals 1 0"),
        ex1(first, "title @s title §6Wyrm Slain!"),
        ex1(first, "tellraw @s " + rt("§a[Howling Sands complete] §fThe Dune Wyrm is slain! §eFirst-kill rewards: +150 coins, +3 tokens, +5 Combat XP, +2 Wyrm Scales§f (+1 Wyrm Scale item in your inventory).\n§7Hakim can forge the §bWyrmfang§7 with 3 Wyrm Scales + 100 coins. Nara can re-arm the Sun Gate for repeat kills.\n",
                                     btn("§a[Dune Trader Hakim]", "/function grove/sands/npc/hakim"), " ",
                                     btn("§6[Challenge again]", "/function grove/sands/npc/nara_rearm"))),
        ex1(first, "playsound random.levelup @s ~ ~ ~ 1 0.9"),
        # ---- repeat kill: weaker, repeatable reward ----
        ex1(rep, "scoreboard players add @s o_coins 60"),
        ex1(rep, "scoreboard players add @s o_cxp 2"),
        ex1(rep, "scoreboard players add @s o_ws 1"),
        ex1(rep, "give @s prismarine_crystals 1 0"),
        ex1(rep, "tellraw @s " + rt("§a[Howling Sands] §fThe Dune Wyrm falls again! §eRepeat reward: +60 coins, +2 Combat XP, +1 Wyrm Scale§f (+1 Wyrm Scale item).\n§7The one-time first-kill reward cannot be claimed twice.")),
        ex1(rep, "playsound random.levelup @s ~ ~ ~ 1 1.1"),
        # ---- state changes last (each line only flips a field its own selector does not re-check) ----
        ex1(first, "scoreboard players set @e[type=orbis:core] o_zwst 0"),
        ex1(first, "scoreboard players set @s o_zfw 1"),
        ex1(first, "scoreboard players set @s o_zq 5"),
        ex1(rep, "scoreboard players set @e[type=orbis:core] o_zwst 0"),
        ex1(rep, "scoreboard players set @s o_zq 5"),
        ex1("@s[scores={o_on=1,o_zq=5,o_zws=2}]", "scoreboard players set @s o_zws 0"),
    ]


def nara_rearm_fn():
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        "scoreboard players operation @s o_zwc = @e[type=orbis:core] o_zw",
        ex1("@s[scores={o_on=1,o_zq=4,o_zws=0,o_zwc=0}]", "tellraw @s " + rt("§eSandsage Nara: §fThe Sun Gate has re-sealed. Travel to Howling Sands (§a/function grove/travel/sands§f) and walk east to the §6Sun Gate§f at the Dune Arena to wake the Wyrm again.")),
        ex1("@s[scores={o_on=1,o_zq=4,o_zws=0,o_zwc=0}]", "playsound note.pling @s ~ ~ ~ 1 1.2"),
        ex1("@s[scores={o_on=1,o_zq=4,o_zws=0,o_zwc=0}]", "scoreboard players set @s o_zq 3"),
        ex1("@s[scores={o_on=1,o_zq=4,o_zws=0,o_zwc=1..}]", "tellraw @s " + rt("§eSandsage Nara: §fThe Dune Wyrm still lives - finish this fight first.")),
        ex1("@s[scores={o_on=1,o_zq=4,o_zws=2}]", "tellraw @s " + rt("§eSandsage Nara: §fClaim your Wyrm reward from me first.")),
        ex1("@s[scores={o_on=1,o_zq=5,o_zwc=0}]", "tellraw @s " + rt("§eSandsage Nara: §fThe Sun Gate is re-armed. Travel to Howling Sands (§a/function grove/travel/sands§f) and walk to the §6Sun Gate§f at the Dune Arena (east) to challenge the Wyrm again. Repeat kills pay a smaller reward.")),
        ex1("@s[scores={o_on=1,o_zq=5,o_zwc=0}]", "playsound note.pling @s ~ ~ ~ 1 1.2"),
        ex1("@s[scores={o_on=1,o_zq=5,o_zwc=0}]", "scoreboard players set @s o_zq 3"),
        ex1("@s[scores={o_on=1,o_zq=5,o_zwc=1..}]", "tellraw @s " + rt("§eSandsage Nara: §fThe Wyrm still lives - finish this fight first.")),
        ex1("@s[scores={o_on=1,o_zq=0..3}]", "tellraw @s " + rt("§eSandsage Nara: §fNothing to re-arm yet - follow my quest steps first.")),
    ]


# ---------------------------------------------------------------------------
# Dune Trader Hakim (zone-2 goods, priced above zone 1)
# ---------------------------------------------------------------------------
def hakim_fn():
    return [
        "tellraw @s " + rt(sep("§6Dune Trader Hakim")),
        "tellraw @s " + rt("§7\"Desert steel, desert prices.\" §8| §eCoins: §f", sc("o_coins"), " §8| §6Sun Shards: §f", sc("o_zsh"),
                           " §8| §bWyrm Scales: §f", sc("o_ws")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§6Dune Trader Hakim: §7Come back when you have started an adventure. ",
                                                       btn("§a[Begin Adventure]", "/function grove/start"))),
        "tellraw @s " + rt(btn("§6[Sandreaver - 240 coins]", "/function grove/sands/shop/blade"), " ",
                           btn("§a[Sunstring Bow + 32 arrows - 150 coins]", "/function grove/sands/shop/bow")),
        "tellraw @s " + rt(btn("§e[Dunehide Chestguard - 140 coins]", "/function grove/sands/shop/armor"), " ",
                           btn("§d[Duneberry Tonic - 35 coins]", "/function grove/sands/shop/tonic")),
        "tellraw @s " + rt(btn("§b[Wyrmfang - 3 Wyrm Scales + 100 coins]", "/function grove/sands/shop/wyrmfang"), " ",
                           btn("§e[Menu]", "/function grove/menu")),
        "tellraw @s " + rt("§7Zone-2 prices are above zone 1. Sandreaver (tier-3 blade), Sunstring Bow (ranged, with arrows), Dunehide Chestguard (chest armor) and Wyrmfang (upgraded with Wyrm Scales from the Dune Wyrm) replace the matching slot. Duneberry Tonic works the moment you buy it.\\n",
                           btn("§e[Sandsage Nara]", "/function grove/sands/npc/nara"), " ",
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


def shop_blade_fn():
    return _spend("o_coins", 240,
                  _not_enough("coins", "§6Sandreaver", 240, "o_coins"),
                  ["replaceitem entity @s slot.weapon.mainhand 0 diamond_axe 1 0",
                   "enchant @s unbreaking 3",
                   "enchant @s sharpness 2",
                   "execute @s[scores={o_tier=..2}] ~ ~ ~ scoreboard players set @s o_tier 3",
                   "tellraw @s " + rt("§aPurchased §6Sandreaver§a! §7Tier-3 desert blade, now in your main hand (Unbreaking III + Sharpness II). It replaces your previous main-hand item."),
                   "playsound random.orb @s ~ ~ ~ 1 1.2"])


def shop_bow_fn():
    return _spend("o_coins", 150,
                  _not_enough("coins", "§aSunstring Bow", 150, "o_coins"),
                  ["replaceitem entity @s slot.weapon.mainhand 0 bow 1 0",
                   "enchant @s unbreaking 3",
                   "enchant @s power 2",
                   "enchant @s infinity 1",
                   "give @s arrow 32 0",
                   "tellraw @s " + rt("§aPurchased §aSunstring Bow§a! §7Ranged tool in your main hand (Unbreaking III + Power II + Infinity) and §e32 arrows§7 in your inventory. It replaces your previous main-hand item."),
                   "playsound random.orb @s ~ ~ ~ 1 1.2"])


def shop_armor_fn():
    return _spend("o_coins", 140,
                  _not_enough("coins", "§eDunehide Chestguard", 140, "o_coins"),
                  ["replaceitem entity @s slot.armor.chest 0 iron_chestplate 1 0",
                   "tellraw @s " + rt("§aPurchased §eDunehide Chestguard§a! §7It is now in your chest armor slot (replaces your previous chest piece). Pair it with a helmet, leggings and boots."),
                   "playsound random.orb @s ~ ~ ~ 1 1.2"])


def shop_tonic_fn():
    return _spend("o_coins", 35,
                  _not_enough("coins", "§dDuneberry Tonic", 35, "o_coins"),
                  ["give @s honey_bottle 1 0",
                   "effect @s regeneration 6 1 true",
                   "effect @s fire_resistance 30 0 true",
                   "tellraw @s " + rt("§aPurchased §dDuneberry Tonic§a! §7Regeneration II for 6 s + Fire Resistance for 30 s, and one bottle goes into your inventory."),
                   "playsound note.pling @s ~ ~ ~ 1 1.25"])


def shop_wyrmfang_fn():
    ok = "@s[scores={o_on=1,o_coins=100..,o_ws=3..}]"
    flag = "@s[scores={o_on=1,o_zwc=1}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        "scoreboard players set @s o_zwc 0",
        ex1("@s[scores={o_on=1,o_ws=..2}]", "tellraw @s " + rt("§cNot enough Wyrm Scales. §7The §bWyrmfang§7 needs §e3 Wyrm Scales + 100 coins§7 - you have §e", sc("o_ws"), "§7 Wyrm Scales. Slay the Dune Wyrm (or repeat it via Nara) to earn Wyrm Scales.")),
        ex1("@s[scores={o_on=1,o_ws=3..,o_coins=..99}]", "tellraw @s " + rt("§cNot enough coins. §7The §bWyrmfang§7 needs §e3 Wyrm Scales + 100 coins§7 - you have §e", sc("o_coins"), "§7 coins.")),
        ex1(ok, "replaceitem entity @s slot.weapon.mainhand 0 trident 1 0"),
        ex1(ok, "enchant @s unbreaking 3"),
        ex1(ok, "enchant @s sharpness 2"),
        ex1(ok, "tellraw @s " + rt("§dForged §bWyrmfang§d: a Wyrm-Scale glaive in your main hand (Unbreaking III + Sharpness II). It replaces your previous main-hand item.")),
        ex1(ok, "playsound random.anvil_land @s ~ ~ ~ 1 0.9"),
        ex1(ok, "scoreboard players set @s o_zwc 1"),
        ex1("@s[scores={o_on=1,o_zwc=1,o_coins=100..}]", "scoreboard players remove @s o_coins 100"),
        ex1(flag, "scoreboard players remove @s o_ws 3"),
        ex1("@s[scores={o_on=1,o_zwc=1}]", "scoreboard players add @s o_trades 1"),
        ex1(flag, "scoreboard players set @s o_zwc 0"),
    ]


# ---------------------------------------------------------------------------
# Dune Nomad barter (neutral tradeable desert mob; must stand within 6 blocks of a nomad)
# ---------------------------------------------------------------------------
def trade_fn():
    return [
        "tag @a[tag=orbis_nomad_near] remove orbis_nomad_near",
        "execute @e[type=orbis:dune_nomad,r=6,c=1] ~ ~ ~ tag @a[r=6,tag=!orbis_nomad_near] add orbis_nomad_near",
        "tellraw @s " + rt(sep("§eDune Nomad")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1},tag=!orbis_nomad_near]", "tellraw @s " + rt("§eDune Nomad: §7No Dune Nomad nearby. Find one wandering the Howling Sands wastes (near the camp edge) and stand within 6 blocks.")),
        ex1("@s[scores={o_on=1},tag=orbis_nomad_near]", "tellraw @s " + rt("§eDune Nomad: §f\"Shards for coin, traveler?\" §7Barter: §63 Sun Shards -> 25 coins§7. Sun Shards: §e", sc("o_zsh"), "§7.\n",
                                                                                 btn("§6[Barter: 3 Sun Shards -> 25 coins]", "/function grove/sands/trade/shards"), " ",
                                                                                 btn("§e[Sandsage Nara]", "/function grove/sands/npc/nara"), " ",
                                                                                 btn("§a[Return to Grove Camp]", "/function grove/travel/camp"))),
        "tag @a[tag=orbis_nomad_near] remove orbis_nomad_near",
    ]


def trade_shards_fn():
    ok = "@s[scores={o_on=1,o_zsh=3..},tag=orbis_nomad_near]"
    return [
        "tag @a[tag=orbis_nomad_near] remove orbis_nomad_near",
        "execute @e[type=orbis:dune_nomad,r=6,c=1] ~ ~ ~ tag @a[r=6,tag=!orbis_nomad_near] add orbis_nomad_near",
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1},tag=!orbis_nomad_near]", "tellraw @s " + rt("§eDune Nomad: §7Stand within 6 blocks of a Dune Nomad in the Howling Sands wastes to barter.")),
        ex1("@s[scores={o_on=1,o_zsh=..2},tag=orbis_nomad_near]", "tellraw @s " + rt("§eDune Nomad: §f\"Three Sun Shards, friend.\" §7You have §e", sc("o_zsh"), "§7 Sun Shards.")),
        ex1(ok, "scoreboard players add @s o_coins 25"),
        ex1(ok, "tellraw @s " + rt("§a[Barter complete] §e-3 Sun Shards§7, §6+25 coins§7. The Dune Nomad nods and melts back into the dunes.")),
        ex1(ok, "playsound mob.villager.yes @s ~ ~ ~ 1 1.1"),
        ex1(ok, "scoreboard players remove @s o_zsh 3"),
        "tag @a[tag=orbis_nomad_near] remove orbis_nomad_near",
    ]


def build_sands_functions():
    return {
        "grove/sands/gate": gate_fn(),
        "grove/travel/sands": travel_sands_fn(),
        "grove/travel/camp": travel_camp_fn(),
        "grove/npc/wayfinder": wayfinder_fn(),
        "grove/sands/npc/nara": nara_fn(),
        "grove/sands/npc/nara_accept": nara_accept_fn(),
        "grove/sands/npc/nara_step1": nara_step1_fn(),
        "grove/sands/npc/nara_step2": nara_step2_fn(),
        "grove/sands/npc/nara_skitters": nara_skitters_fn(),
        "grove/sands/npc/nara_turnin": nara_turnin_fn(),
        "grove/sands/npc/nara_rearm": nara_rearm_fn(),
        "grove/sands/npc/hakim": hakim_fn(),
        "grove/sands/shop/blade": shop_blade_fn(),
        "grove/sands/shop/bow": shop_bow_fn(),
        "grove/sands/shop/armor": shop_armor_fn(),
        "grove/sands/shop/tonic": shop_tonic_fn(),
        "grove/sands/shop/wyrmfang": shop_wyrmfang_fn(),
        "grove/sands/trade": trade_fn(),
        "grove/sands/trade/shards": trade_shards_fn(),
    }
