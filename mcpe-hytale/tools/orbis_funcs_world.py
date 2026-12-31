"""Orbis Grove - start, menu, guide, camp, skills and mining function generators (part 2 of 3).

Uses the rawtext/execute helpers from orbis_funcs.py.
"""
from orbis_funcs import rt, btn, ex1, sep, sc, obj_add_lines


# ---------------------------------------------------------------------------
# start.mcfunction
# ---------------------------------------------------------------------------

from orbis_funcs_world_start import start_fn  # noqa: F401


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
    A("tellraw @s " + rt("§bBorea step: §f", sc("o_z3q"), " §8| §bFrost Motes: §f", sc("o_fm"), " §8| §bFrost Key: §f", sc("o_fkey"),
                         " §8| §cWarden's Hearts: §f", sc("o_wh"), " §8| §6Dungeon wave: §f", sc("o_dwv")))
    A(ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7You have not started the adventure yet. ",
                                                     btn("§a[Begin Adventure]", "/function grove/start"))))
    quests = {
        1: rt("§6Quest 1: §fTalk to §eElder Kweebec §fby the campfire."),
        2: rt("§6Quest 2: §fSlay all §c5 Trork Scouts §fin the western grove."),
        3: rt("§6Quest 3: §fGather §68 Ember Shards§f (you have §e", sc("o_shards"), "§f/8)."),
        4: rt("§6Quest 4: §fEnter the §cSunken Hall §feast of camp, across the bridge (5 rooms: side chests, key room, arena)."),
        5: rt("§6Quest 5: §fClear the side rooms and key room, open the arena door with the §bFrost Key§f, beat §b3 waves§f and defeat §4Varthen§f!"),
        6: rt("§aQuest complete: §fthe Emerald Grove is saved! Varthen has fallen."),
    }
    for q, line in quests.items():
        A(ex1("@s[scores={o_on=1,o_quest=%d}]" % q, "tellraw @s " + line))
    A("tellraw @s " + rt("§7Tip: §f", btn("§b[Skills]", "/function grove/skills"), " ",
                         btn("§d[Field Guide]", "/function grove/guide"), " ",
                         btn("§a[Return to Camp]", "/function grove/camp"), " ",
                         btn("§6[Travel: Howling Sands]", "/function grove/travel/sands"), " ",
                         btn("§b[Travel: Borea]", "/function grove/travel/borea"), " ",
                         btn("§e[NPC: Elder]", "/function grove/npc/elder"), " ",
                         btn("§6[Shop]", "/function grove/npc/shop")))
    A("tellraw @s " + rt("§6Zone 2 - Howling Sands: §7talk to the §6Sands Wayfinder §7at the grove gate (west, x -12, z -3), then explore the desert camp. ",
                         btn("§6[Travel: Howling Sands]", "/function grove/travel/sands"), " ",
                         btn("§d[Field Guide]", "/function grove/guide")))
    A("tellraw @s " + rt("§bZone 3 - Borea: §7talk to the §bSands Wayfinder §7at the grove gate (west, x -12, z -3) and pick §b[Travel: Borea]§7, or type §a/function grove/travel/borea§7. §bFrostsage Yrsa§7 (quest chain -> Frost Key), §bFrost Trader Skadi§7 (frost gear), Frost Leapers, shielded Ice Wardens and friendly Snow Striders. ",
                         btn("§b[Travel: Borea]", "/function grove/travel/borea"), " ",
                         btn("§d[Field Guide]", "/function grove/guide")))
    A("tellraw @s " + rt("§cSunken Hall (zone 1 dungeon, reworked): §75 rooms - entrance, north and south side rooms (packs + one chest each), key room (Frost Key), arena door (needs the key), 3 waves, Varthen. Boss win opens the final chest: one-time first clear + smaller repeat reward. Mobs cap hard and clear when everyone leaves or falls."))
    return m


def guide_fn():
    g = []
    A = g.append
    A("tellraw @s " + rt(sep("§6§lOrbis Field Guide")))
    A("tellraw @s " + rt("§eStory: §fThe Emerald Grove of Orbis is waking. Elder Kweebec needs a Warden: cull the Trork warband, gather Ember Shards, enter the Sunken Hall and defeat Varthen, the Grove Warden."))
    A("tellraw @s " + rt("§eQuest chain (zone 1):\n§f1) Talk to §eElder Kweebec§f (green roof, left of the campfire).\n§f2) Slay §c5 Trork Scouts§f in the western grove.\n§f3) Gather §68 Ember Shards§f - Scouts carry 1, Brutes carry 2.\n§f4) Enter the §cSunken Hall§f east of camp, across the bridge.\n§f5) Defeat §4Varthen, Grove Warden§f. Reward: coins, tokens, §fWarden's Edge§f (named sword)."))
    A("tellraw @s " + rt("§eSunken Hall dungeon (zone 1, reworked in v1.3 - 5 rooms):\n§f1) §bEntrance§f: quest step 4 -> 5 happens at the hall door (25, 101, 0).\n§f2) §bNorth & south side rooms§f: a mob pack guards a chest each. Kill the pack, walk to the chest: +25 coins, +1 Combat XP, 2 Frost Mote items and a Golden Apple, once per player.\n§f3) §bKey room§f (west wing): 3 guardians. Kill them and the §bFrost Key§f drops to everyone inside without it (or finish Yrsa's chain in Borea).\n§f4) §bArena door§f: run §a/function grove/dungeon/door§f (or tap the prompt) at the door. Without the Frost Key it refuses with a clear message.\n§f5) §bArena§f: §b3 waves§f of capped adds (3 leapers, then 2 leapers + 1 warden, then 2 leapers + 2 wardens). The actionbar shows §b[Wave n/3]§f without covering your quest step.\n§f6) §bVarthen§f wakes after wave 3: ground slam every 7 s, 2 Trork Scout adds every 14 s (max 4). Defeat him: quest-5 reward (Warden's Edge, +120 coins, +3 tokens), +1 Warden's Heart, and the §bFinal chest§f appears at (44, 101, 0).\n§f7) §bFinal chest§f: first clear pays +100 coins, +2 tokens, +2 Combat XP, 2 Frost Mote items, a Golden Apple and 1 Warden's Heart; repeat clears pay +35 coins, +1 Combat XP and 1 Frost Mote item. Claiming re-arms the waves.\n§7Leaving the hall or death puts the dungeon to sleep: all dungeon mobs clear and the waves re-arm. Your key, chest and heart flags stay."))
    A("tellraw @s " + rt("§6Zone 2 - Howling Sands (desert, east of the grove):§r §fTalk to the §6Sands Wayfinder §fat the grove gate (west, x -12, z -3) or tap ",
                         btn("§6[Travel: Howling Sands]", "/function grove/travel/sands"),
                         " §7(/function grove/travel/sands). Return with ", btn("§a[Return to Camp]", "/function grove/travel/camp"), " §7(/function grove/travel/camp)."))
    A("tellraw @s " + rt("§6Howling Sands chain (camp at Howling Sands, NPCs Sandsage Nara and Dune Trader Hakim):\n§f1) §eNara§f: accept, slay the §c5 Sand Skitters§f in the wastes, return and turn in (coins + Combat XP).\n§f2) Gather §68 Sun Shards§f - each Sand Skitter pays one. Ask Nara to §6[send more skitters]§f, then turn in for the §6Sun Key§f.\n§f3) Walk to the §6Sun Gate§f at the Dune Arena (east) with the Sun Key: the gate opens and §eThe Dune Wyrm§f awakens.\n§f4) Defeat the Wyrm, then report to Nara: one-time first-kill reward, weaker repeat reward. §7Her [Re-arm] button lets you fight it again."))
    A("tellraw @s " + rt("§6Howling Sands shop (Hakim, prices above zone 1): §fSandreaver §7(tier-3 blade, 240 coins)§f, Sunstring Bow §7(150 coins + 32 arrows)§f, Dunehide Chestguard §7(armor piece, 140)§f, Duneberry Tonic §7(desert tonic, 35)§f, Wyrmfang §7(3 Wyrm Scales + 100 coins, upgrade)§f. §7Dune Nomads in the wastes barter: 3 Sun Shards for 25 coins (/function grove/sands/trade)."))
    A("tellraw @s " + rt("§bZone 3 - Borea (frozen highland north of the Grove; travel with the Sands Wayfinder's §b[Travel: Borea]§f button or §a/function grove/travel/borea§f, return with §a/function grove/travel/camp§f):§r §f\n§b• Frostsage Yrsa§f (blue tent, west of the campfire): 3-step chain - 1) slay the §b5 Frost Leapers§f, 2) gather §b8 Frost Motes§f (one per leaper, ask her to call 3 more when 2 or fewer remain), 3) she forges the §bFrost Key§f. Turn-ins are one-time: restarting never refills them.\n§b• Frost Trader Skadi§f (ice-blue awning, east): §bRimecleaver §7(tier-4 axe, 320 coins, Unbreaking III + Sharpness III, unlocks Frost Rend)§f, §bFrostguard Leggings §7(legs armor, 180)§f, §bFrostberry Tonic §7(45, Regeneration II + Resistance)§f, §bFrostlight Lantern Kit §7(60, 4 lanterns + 16 torches)§f, §bHeartstone §7(2 Warden's Hearts + 150 coins, cut from the boss drop)§f.\n§b• Mobs: §bFrost Leaper§7 (fast, leaps; drops 1 Frost Mote + loot)§7, §bIce Warden§7 (heavy, 70 HP, slams hard; its ice shield gives Resistance III until you shatter it with §bFrost Rend§7 or break it with raw force)§7, §bSnow Strider§7 (neutral; barter 3 Frost Motes for 40 coins with §a/function grove/borea/trade§7 while standing within 6 blocks). Caps: 6 leapers, 4 wardens, 4 striders."))
    A("tellraw @s " + rt("§eControls: §fMove with the left stick or pad and look with the right side of the screen. Tap or hold to mine and attack. Chat buttons run commands for you - tap §a[Talk to Elder]§7, §6[Shop]§7, §a[Talk to Scout]§7 or a skill button, or type the command shown in gray. No key binds or mods are needed."))
    A("tellraw @s " + rt("§eWhere to go (camp hub at 0, 101, 7):\n§f• §eElder Kweebec§f - green canopy, left of the campfire (-5, -5). Main quest.\n§f• §cTrork Deserter§f - spruce roof with red cloth, right of the campfire (5, -4). Shop and token forge.\n§f• §aKweebec Scout§f - white watch post, north of the campfire (0, -9). Repeatable hunting quest.\n§f• §6Ember Vein§f - glowing boulder south-west of camp (-10, 9). Mine it for coins and Mining XP.\n§f• §aEmerald Grove§f - west gate (x -14). Trork and Wild Beasts live there.\n§f• §cSunken Hall§f - east across the bridge (x 20+). 5 rooms; Varthen waits in the arena behind the key door.\n§f• §bBorea§f - cold highland north of the grove; travel there from the §bSands Wayfinder§f or §a/function grove/travel/borea§f. Yrsa's tent and Skadi's stall stand at the campfire (0, 101, -38)."))
    A("tellraw @s " + rt("§eGrove Guide: §fYou get the §dGrove Guide§f book at the start. It holds no pages on 1.18.12, so read the guide here: type §a/function grove/guide§f any time or tap ", btn("§d[Read Grove Guide]", "/function grove/guide"), "§f. Lost it? The Trork Deserter gives a free spare."))
    A("tellraw @s " + rt("§eCamp life: §fGrove Rabbits, Meadow Fowl and Sunscale Skinks live around camp and the grove. They drop Emerald Coins plus §fCottontail Pelts§7, §fGrove Plumes§7 and §fSpeckled Eggs§7. The §aKweebec Scout §fgives a repeatable hunt: slay §c3 Wild Beasts§f for §e25 coins§f and §c3 Combat XP§f, then return to him to turn it in."))
    A("tellraw @s " + rt("§eFor sale (Trork Deserter): §fOrbis Blade §7(80)§f, Groveborn Blade §7(120, tier 2)§f, Trork Club §7(60)§f, Kweebec Charm §7(80)§f, Golden Apple §7(15)§f, Cooked Beef x4 §7(8)§f, Grove Stew §7(20, heals)§f, Swiftroot Bite §7(15, Speed II 30 s)§f, Campfire Kit §7(25)§f. Tokens temper blades. Coins come from quests, the Ember Vein, wildlife and hunts."))
    A("tellraw @s " + rt("§eSkills: §fOrbis Slash §7(Orbis Blade, free)§f, §6Trork Slam §7(Trork Club)§f, §aNature's Boon §7(Kweebec Charm)§f, §bFrost Rend §7(Rimecleaver, zone 3)§f. Each has a cooldown and a chat button. Combat XP comes from Trork, Wild Beasts, hunts and dungeon fights; Mining XP comes from the Ember Vein."))
    A("tellraw @s " + rt("§eCommands: §f/function grove/start, /function grove/menu, /function grove/guide, /function grove/skills, /function grove/npc/elder, /function grove/npc/shop, /function grove/npc/scout, /function grove/mine, /function grove/camp, /function grove/restock, /function grove/reset. Skills: /function grove/skills/slash, /function grove/skills/slam, /function grove/skills/boon. Zone 2: /function grove/travel/sands, /function grove/travel/camp, /function grove/npc/wayfinder, /function grove/sands/npc/nara, /function grove/sands/npc/hakim, /function grove/sands/trade. Zone 3 + dungeon: /function grove/travel/borea, /function grove/borea/npc/yrsa, /function grove/borea/npc/skadi, /function grove/borea/trade, /function grove/skills/rend, /function grove/dungeon/door."))
    A("tellraw @s " + rt("§eGood to know: §7Minecraft 1.18.12 has no boss bar command, so Varthen's banner is on the actionbar (the §b[Wave n/3]§f counter and dungeon hints live there too; zone-1 quest HUD skips players inside Borea or the Sunken Hall, and a hunt line always wins). If you fall or get stuck, run §f/function grove/start§7 - your quest, coins, gear, levels, Frost Key, Frost Motes and dungeon chest flags are kept. Existing worlds update safely: /function grove/start only adds missing new scores as 0."))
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
        "tellraw @s " + rt(btn("§b[Frost Rend]", "/function grove/skills/rend"),
                           " §7- Instant Damage II to ice wardens in 6 blocks and shatters their shield, 10 s cooldown §8(Rimecleaver, Frost Trader Skadi in Borea)"),
        "tellraw @s " + rt("§7Commands: §f/function grove/skills/slash §7| §f/function grove/skills/slam §7| §f/function grove/skills/boon §7| §f/function grove/skills/rend\n",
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
