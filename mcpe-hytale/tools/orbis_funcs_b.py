"""Orbis Grove - NPC, shop and utility function generators (part 3 of 3).

Imported by build_orbis.py; uses helpers from orbis_funcs.py and the world
functions from orbis_funcs_world.py.
"""
from orbis_funcs import rt, btn, ex1, sep, sc, tick_fn, sands_tick_fn
from orbis_funcs_world import (start_fn, menu_fn, guide_fn, camp_fn, skills_fn,
                               slash_fn, slam_fn, boon_fn, mine_fn)
from orbis_funcs_sands import build_sands_functions
from orbis_funcs_frost import build_frost_functions
from orbis_funcs_skills import rend_fn  # v1.4: Frost Rend moved to orbis_funcs_skills (perks)
from orbis_funcs_deep import build_deep_functions  # v1.4: Deepworks (mine, workbench, achievements)


# ---------------------------------------------------------------------------
# NPCs
# ---------------------------------------------------------------------------
def elder_fn():
    return [
        "tellraw @s " + rt(sep("§eElder Kweebec")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§eElder Kweebec: §fThe grove sleeps... Begin your journey first, traveler. ",
                                                        btn("§a[Begin Adventure]", "/function grove/start"))),
        ex1("@s[scores={o_quest=1}]", "tellraw @s " + rt("§eElder Kweebec: §fWelcome, wanderer. The Trork warband has grown bold - their scouts prowl the §awestern grove§f.\n§fSlay all §c5 Trork Scouts§f, then the grove will answer you.\n",
                                                          btn("§a[Accept: Slay the Trork Scouts]", "/function grove/npc/elder_accept"))),
        ex1("@s[scores={o_quest=2}]", "tellraw @s " + rt("§eElder Kweebec: §fThe Trork Scouts still roam the western grove. Slay all five.")),
        ex1("@s[scores={o_quest=3}]", "tellraw @s " + rt("§eElder Kweebec: §fEmber Shards... gather §68§f of them. Scouts carry one, Brutes carry two.\n§7Shards: §e", sc("o_shards"), "§7/8")),
        ex1("@s[scores={o_quest=4}]", "tellraw @s " + rt("§eElder Kweebec: §fThe Sunken Hall lies east, past the bridge. Enter it and end Varthen's vigil.")),
        ex1("@s[scores={o_quest=5}]", "tellraw @s " + rt("§eElder Kweebec: §fVarthen is awake! Hold your ground, Warden-to-be.")),
        ex1("@s[scores={o_quest=6}]", "tellraw @s " + rt("§eElder Kweebec: §aThe grove breathes again. You are its Warden now. Well fought!")),
        "tellraw @s " + rt(btn("§b[Skills]", "/function grove/skills"), " ", btn("§e[Menu]", "/function grove/menu")),
    ]


def elder_accept_fn():
    sel = "@s[scores={o_quest=1}]"
    return [
        ex1(sel, "tag @s add orbis_skill_slash"),
        ex1(sel, "tellraw @s " + rt("§a[Quest accepted] §fSlay all §c5 Trork Scouts §fin the western grove.\n§7Tip: walk west through the gate into the grove - your skill buttons will appear in chat. Or type §f/function grove/skills§7.")),
        ex1(sel, "playsound random.levelup @s ~ ~ ~ 1 1.2"),
        ex1(sel, "scoreboard players set @s o_quest 2"),
    ]


def scout_fn():
    return [
        "tellraw @s " + rt(sep("§aKweebec Scout")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§aKweebec Scout: §fSpeak with the Elder first. ",
                                                        btn("§a[Begin Adventure]", "/function grove/start"))),
        ex1("@s[scores={o_on=1,o_hunt=0}]", "tellraw @s " + rt("§aKweebec Scout: §fWild Beasts prowl the western grove. Hunt §c3 Wild Beasts§f for me and I will pay you §e25 coins§f and §c3 Combat XP§f.\n",
                                                               btn("§a[Accept: Hunt 3 Wild Beasts]", "/function grove/npc/scout_accept"))),
        ex1("@s[scores={o_on=1,o_hunt=1,o_hk=..2}]", "tellraw @s " + rt("§aKweebec Scout: §fThe hunt is on. Wild Beasts slain: §e", sc("o_hk"),
                                                                     "§f/3. They prowl the western grove - I sent fresh tracks your way.\n",
                                                                     btn("§b[Skills]", "/function grove/skills"))),
        ex1("@s[scores={o_on=1,o_hunt=1,o_hk=3..}]", "tellraw @s " + rt("§aKweebec Scout: §fThree beasts down - well hunted! Claim your reward.\n",
                                                                      btn("§a[Turn in hunt: 25 coins + 3 Combat XP]", "/function grove/npc/scout_turnin"))),
        ex1("@s[scores={o_on=1,o_quest=1..2}]", "tellraw @s " + rt("§aKweebec Scout: §fTip: let Trork Scouts come to you, then strike with §bOrbis Slash§f.")),
        ex1("@s[scores={o_on=1,o_quest=3}]", "tellraw @s " + rt("§aKweebec Scout: §fTrork Brutes carry §62 Ember Shards§f each. Use §bOrbis Slash§f and keep moving.")),
        ex1("@s[scores={o_on=1,o_quest=4..5}]", "tellraw @s " + rt("§aKweebec Scout: §fVarthen slams the ground around him. Step back when he roars, then strike.")),
        ex1("@s[scores={o_on=1,o_quest=6}]", "tellraw @s " + rt("§aKweebec Scout: §fThe grove is safe because of you. The Kweebec remember.")),
        "tellraw @s " + rt(btn("§b[Skills]", "/function grove/skills"), " ", btn("§e[Menu]", "/function grove/menu")),
    ]


def scout_accept_fn():
    ok = "@s[scores={o_on=1,o_hunt=0}]"
    low = "@e[type=orbis:core,scores={o_wb=..3}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1,o_hunt=1}]", "tellraw @s " + rt("§aKweebec Scout: §fYou already have a hunt. Wild Beasts slain: §e", sc("o_hk"), "§f/3.")),
        # Send three fresh Wild Beasts only when the grove holds three or fewer (core cap keeps the total at six or less)
        ex1(ok, "execute " + low + " ~ ~ ~ summon orbis:wild_beast -36 101 -1"),
        ex1(ok, "execute " + low + " ~ ~ ~ summon orbis:wild_beast -41 101 -6"),
        ex1(ok, "execute " + low + " ~ ~ ~ summon orbis:wild_beast -33 101 5"),
        # State changes come last: every line re-checks its selector, so the hunt=0 gate must stay true until the end.
        ex1(ok, "tellraw @s " + rt("§a[Hunt accepted] §fSlay §c3 Wild Beasts§f in the western grove, then return to the Kweebec Scout and turn in the hunt.\n§7Reward: §e25 coins§7, §c3 Combat XP§7. Progress shows on the actionbar.")),
        ex1(ok, "playsound random.levelup @s ~ ~ ~ 1 1.2"),
        ex1(ok, "scoreboard players set @s o_hk 0"),
        ex1(ok, "scoreboard players set @s o_hunt 1"),
    ]


def scout_turnin_fn():
    ready = "@s[scores={o_on=1,o_hunt=1,o_hk=3..}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1("@s[scores={o_on=1,o_hunt=0}]", "tellraw @s " + rt("§aKweebec Scout: §fYou have no hunt to turn in. Ask me to start one.")),
        ex1("@s[scores={o_on=1,o_hunt=1,o_hk=..2}]", "tellraw @s " + rt("§aKweebec Scout: §fNot yet. Wild Beasts slain: §e", sc("o_hk"), "§f/3.")),
        ex1(ready, "scoreboard players add @s o_coins 25"),
        ex1(ready, "scoreboard players add @s o_cxp 3"),
        ex1(ready, "tellraw @s " + rt("§a[Hunt complete] §fThree wild beasts slain! §eRewards: +25 coins, +3 Combat XP§f.\n§7Ask the Kweebec Scout again for another hunt.\n",
                                      btn("§6[Shop]", "/function grove/npc/shop"), " ", btn("§e[Menu]", "/function grove/menu"))),
        ex1(ready, "playsound random.levelup @s ~ ~ ~ 1 1.3"),
        # State changes come last (each line re-checks its selector).
        ex1(ready, "scoreboard players set @s o_hunt 0"),
        ex1("@s[scores={o_on=1,o_hk=3..}]", "scoreboard players set @s o_hk 0"),
    ]


def shop_fn():
    return [
        "tellraw @s " + rt(sep("§cTrork Deserter")),
        "tellraw @s " + rt("§7\"Coins first, questions never.\" §8| §eCoins: §f", sc("o_coins"), " §8| §eTokens: §f", sc("o_tokens")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§cTrork Deserter: §7Come back when you have started an adventure. ",
                                                        btn("§a[Begin Adventure]", "/function grove/start"))),
        "tellraw @s " + rt(btn("§b[Orbis Blade - 80 coins]", "/function grove/shop/buy_blade"), " ",
                           btn("§a[Groveborn Blade - 120 coins]", "/function grove/shop/buy_groveblade"), " ",
                           btn("§6[Trork Club - 60 coins]", "/function grove/shop/buy_club"), " ",
                           btn("§a[Kweebec Charm - 80 coins]", "/function grove/shop/buy_charm")),
        "tellraw @s " + rt(btn("§e[Golden Apple - 15 coins]", "/function grove/shop/buy_apple"), " ",
                           btn("§e[Cooked Beef x4 - 8 coins]", "/function grove/shop/buy_beef")),
        "tellraw @s " + rt(btn("§a[Grove Stew - 20 coins]", "/function grove/shop/buy_stew"), " ",
                           btn("§6[Swiftroot Bite - 15 coins]", "/function grove/shop/buy_swiftroot"), " ",
                           btn("§c[Campfire Kit - 25 coins]", "/function grove/shop/buy_campfire")),
        "tellraw @s " + rt(btn("§d[Temper Orbis Blade - 2 tokens]", "/function grove/shop/temper_blade"), " ",
                           btn("§d[Forge Warden's Edge - 4 tokens]", "/function grove/shop/forge_edge"), " ",
                           btn("§d[Grove Guide - free]", "/function grove/shop/buy_guide")),
        "tellraw @s " + rt("§7Weapons replace your main-hand item. Forged blades arrive enchanted (glint). Trork Club unlocks §6Trork Slam§7, Kweebec Charm unlocks §aNature's Boon§7. Grove Stew and Swiftroot Bite work the moment you buy them.\\n",
                           btn("§b[Skills]", "/function grove/skills"), " ", btn("§e[Menu]", "/function grove/menu")),
    ]


def _spend_fn(obj, cost, err_text, label_ok, body_before_deduct):
    bad = "@s[scores={o_on=1,%s=..%d}]" % (obj, cost - 1)
    ok = "@s[scores={o_on=1,%s=%d..}]" % (obj, cost)
    lines = [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1(bad, "tellraw @s " + rt(err_text)),
    ]
    for b in body_before_deduct:
        lines.append(ex1(ok, b))
    lines.append(ex1(ok, "scoreboard players add @s o_trades 1"))
    lines.append(ex1(ok, "scoreboard players remove @s %s %d" % (obj, cost)))
    return lines


def _not_enough(obj_name, label, cost, have_obj):
    return rt("§cNot enough %s. §7The %s§7 costs §e%d %s§7 - you have §e" % (obj_name, label, cost, obj_name),
              sc(have_obj), "§7.")


def shop_buy_blade_fn():
    return _spend_fn("o_coins", 80,
                     _not_enough("coins", "§bOrbis Blade", 80, "o_coins"),
                     "blade",
                     ["replaceitem entity @s slot.weapon.mainhand 0 diamond_sword 1 0",
                      "enchant @s unbreaking 3",
                      "execute @s[scores={o_tier=..0}] ~ ~ ~ scoreboard players set @s o_tier 1",
                      "tellraw @s " + rt("§aPurchased §bOrbis Blade§a! §7It is now in your main hand (Unbreaking III). It replaces your previous main-hand item."),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_groveblade_fn():
    return _spend_fn("o_coins", 120,
                     _not_enough("coins", "§aGroveborn Blade", 120, "o_coins"),
                     "groveblade",
                     ["replaceitem entity @s slot.weapon.mainhand 0 iron_sword 1 0",
                      "enchant @s unbreaking 3",
                      "enchant @s sharpness 1",
                      "execute @s[scores={o_tier=..1}] ~ ~ ~ scoreboard players set @s o_tier 2",
                      "tellraw @s " + rt("§aPurchased §aGroveborn Blade§a! §7Tier 2 blade, now in your main hand (Unbreaking III + Sharpness I). It replaces your previous main-hand item."),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_club_fn():
    return _spend_fn("o_coins", 60,
                     _not_enough("coins", "§6Trork Club", 60, "o_coins"),
                     "club",
                     ["replaceitem entity @s slot.weapon.mainhand 0 iron_axe 1 0",
                      "enchant @s unbreaking 3",
                      "tag @s add orbis_skill_slam",
                      "tellraw @s " + rt("§aPurchased §6Trork Club§a! §7Unlocked skill: §6Trork Slam§7. It replaces your previous main-hand item.\n",
                                         btn("§b[Skills]", "/function grove/skills")),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_charm_fn():
    return _spend_fn("o_coins", 80,
                     _not_enough("coins", "§aKweebec Charm", 80, "o_coins"),
                     "charm",
                     ["replaceitem entity @s slot.weapon.mainhand 0 golden_sword 1 0",
                      "enchant @s unbreaking 3",
                      "tag @s add orbis_skill_boon",
                      "tellraw @s " + rt("§aPurchased §aKweebec Charm§a! §7Unlocked skill: §aNature's Boon§7. It replaces your previous main-hand item.\n",
                                         btn("§b[Skills]", "/function grove/skills")),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_apple_fn():
    return _spend_fn("o_coins", 15,
                     _not_enough("coins", "Golden Apple", 15, "o_coins"),
                     "apple",
                     ["give @s golden_apple 1 0",
                      "tellraw @s " + rt("§aPurchased §eGolden Apple§a! §7Added to your inventory."),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_beef_fn():
    return _spend_fn("o_coins", 8,
                     _not_enough("coins", "Cooked Beef x4", 8, "o_coins"),
                     "beef",
                     ["give @s cooked_beef 4 0",
                      "tellraw @s " + rt("§aPurchased §eCooked Beef x4§a! §7Added to your inventory."),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_stew_fn():
    return _spend_fn("o_coins", 20,
                     _not_enough("coins", "§aGrove Stew", 20, "o_coins"),
                     "stew",
                     ["give @s mushroom_stew 1 0",
                      "effect @s instant_health 1 1 true",
                      "effect @s regeneration 4 0 true",
                      "tellraw @s " + rt("§aPurchased §aGrove Stew§a! §7The warm stew heals you at once (Instant Health II + Regeneration) and one bowl goes into your inventory."),
                      "playsound note.pling @s ~ ~ ~ 1 1.2"])


def shop_buy_swiftroot_fn():
    return _spend_fn("o_coins", 15,
                     _not_enough("coins", "§6Swiftroot Bite", 15, "o_coins"),
                     "swiftroot",
                     ["give @s cookie 2 0",
                      "effect @s speed 30 1 true",
                      "tellraw @s " + rt("§aPurchased §6Swiftroot Bite x2§a! §7Speed II for 30 seconds, plus two bites for your inventory."),
                      "playsound note.pling @s ~ ~ ~ 1 1.3"])


def shop_buy_campfire_fn():
    return _spend_fn("o_coins", 25,
                     _not_enough("coins", "§cCampfire Kit", 25, "o_coins"),
                     "campfire",
                     ["give @s campfire 1 0",
                      "give @s cooked_beef 2 0",
                      "tellraw @s " + rt("§aPurchased §cCampfire Kit§a! §7One campfire and two cooked beef go into your inventory. Place the campfire anywhere safe."),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_temper_blade_fn():
    return _spend_fn("o_tokens", 2,
                     _not_enough("tokens", "§bOrbis Blade", 2, "o_tokens"),
                     "temper",
                     ["replaceitem entity @s slot.weapon.mainhand 0 diamond_sword 1 0",
                      "enchant @s unbreaking 3",
                      "enchant @s sharpness 2",
                      "tellraw @s " + rt("§dThe Trork Deserter tempers your §bOrbis Blade§d: Unbreaking III + Sharpness II. It replaces your main-hand item."),
                      "playsound random.anvil_land @s ~ ~ ~ 1 1.0"])


def shop_forge_edge_fn():
    return _spend_fn("o_tokens", 4,
                     _not_enough("tokens", "§fWarden's Edge", 4, "o_tokens"),
                     "forge",
                     ["replaceitem entity @s slot.weapon.mainhand 0 netherite_sword 1 0",
                      "enchant @s unbreaking 3",
                      "enchant @s sharpness 2",
                      "execute @s[scores={o_tier=..3}] ~ ~ ~ scoreboard players set @s o_tier 4",
                      "tellraw @s " + rt("§dForged §fWarden's Edge§d: Unbreaking III + Sharpness II. It replaces your main-hand item."),
                      "playsound random.anvil_land @s ~ ~ ~ 1 0.9"])


def shop_buy_guide_fn():
    ok = "@s[scores={o_on=1}]"
    return [
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§7Start the adventure first: §a/function grove/start")),
        ex1(ok, "give @s book 1 0"),
        ex1(ok, "tellraw @s " + rt("§dTrork Deserter: §fHere is a spare §dGrove Guide§f, free. Type §a/function grove/guide§f to read it.\n",
                                   btn("§d[Read Grove Guide]", "/function grove/guide"))),
        ex1(ok, "playsound random.orb @s ~ ~ ~ 1 1.2"),
    ]


# ---------------------------------------------------------------------------
# Utility functions
# ---------------------------------------------------------------------------
def reset_fn():
    lines = []
    for obj, val in (("o_on", 0), ("o_quest", 0), ("o_coins", 0), ("o_tokens", 0), ("o_shards", 0),
                     ("o_combat", 1), ("o_cxp", 0), ("o_mining", 1), ("o_mxp", 0),
                     ("o_cdslash", 0), ("o_cdslam", 0), ("o_cdboon", 0), ("o_cdmine", 0),
                     ("o_hud", 0), ("o_prompt", 0), ("o_seen", 1), ("o_hunt", 0), ("o_hk", 0),
                     ("o_zq", 0), ("o_zsh", 0), ("o_zfw", 0), ("o_z2", 0), ("o_zws", 0),
                     ("o_zwc", 0), ("o_zkc", 0), ("o_ws", 0),
                     ("o_z3q", 0), ("o_fm", 0), ("o_fkey", 0), ("o_z3", 0), ("o_z3c", 0), ("o_wh", 0),
                     ("o_cdrend", 0), ("o_wkc", 0), ("o_dgc", 0), ("o_dg", 0), ("o_dfc", 0),
                     ("o_dc1", 0), ("o_dc2", 0), ("o_dwk", 0),
                     # v1.4 Deepworks: ore, crafting, tiers, trades, perks, achievements
                     ("o_dusk", 0), ("o_gild", 0), ("o_star", 0), ("o_mined", 0), ("o_orn", 0), ("o_orncd", 0),
                     ("o_crf", 0), ("o_craft", 0), ("o_tier", 1), ("o_trades", 0), ("o_lightkit", 0), ("o_deepglow", 0),
                     ("o_sl", 0), ("o_sm", 0), ("o_bn", 0), ("o_rd", 0),
                     ("o_pk1", 0), ("o_pk2", 0), ("o_pk3", 0), ("o_pk4", 0), ("o_pk5", 0), ("o_pk6", 0), ("o_pk7", 0), ("o_pk8", 0),
                     ("o_kills", 0), ("o_vz2", 0), ("o_vz3", 0), ("o_acnt", 0),
                     ("o_a1", 0), ("o_a2", 0), ("o_a3", 0), ("o_a4", 0), ("o_a5", 0), ("o_a6", 0), ("o_a7", 0), ("o_a8", 0),
                     ("o_a9", 0), ("o_a10", 0)):
        lines.append("scoreboard players set @s %s %d" % (obj, val))
    for tag in ("orbis_skill_slash", "orbis_skill_slam", "orbis_skill_boon", "orbis_in_grove", "orbis_in_dungeon",
                "orbis_nomad_near", "orbis_strider_near", "orbis_skill_rend"):
        lines.append("tag @s remove %s" % tag)
    lines.append("tellraw @s " + rt("§eYour Orbis Grove progress has been reset (the world and the Trork stay). §fRun §a/function grove/start§f to begin again."))
    return lines


def restock_fn():
    low_s = "@e[type=orbis:core,scores={o_cs=..4}]"
    low_b = "@e[type=orbis:core,scores={o_cb=..2}]"
    return [
        "tellraw @s " + rt("§7Restocking the Emerald Grove: up to 2 Trork Scouts and 1 Trork Brute lumber back in (the Grove Core caps the total at 6 scouts and 3 brutes)."),
        "execute " + low_s + " ~ ~ ~ summon orbis:trork_scout -21 101 -6",
        "execute " + low_s + " ~ ~ ~ summon orbis:trork_scout -30 101 7",
        "execute " + low_b + " ~ ~ ~ summon orbis:trork_brute -43 101 -3",
        "particle minecraft:explosion_manual -29 101 0",
        "playsound mob.villager.yes @s ~ ~ ~ 1 1",
    ]


def build_functions():
    funcs = {
        "grove/tick": tick_fn(),
        "grove/start": start_fn(),
        "grove/menu": menu_fn(),
        "grove/guide": guide_fn(),
        "grove/camp": camp_fn(),
        "grove/skills": skills_fn(),
        "grove/skills/slash": slash_fn(),
        "grove/skills/slam": slam_fn(),
        "grove/skills/boon": boon_fn(),
        "grove/mine": mine_fn(),
        "grove/npc/elder": elder_fn(),
        "grove/npc/elder_accept": elder_accept_fn(),
        "grove/npc/shop": shop_fn(),
        "grove/npc/scout": scout_fn(),
        "grove/npc/scout_accept": scout_accept_fn(),
        "grove/npc/scout_turnin": scout_turnin_fn(),
        "grove/shop/buy_blade": shop_buy_blade_fn(),
        "grove/shop/buy_groveblade": shop_buy_groveblade_fn(),
        "grove/shop/buy_club": shop_buy_club_fn(),
        "grove/shop/buy_charm": shop_buy_charm_fn(),
        "grove/shop/buy_apple": shop_buy_apple_fn(),
        "grove/shop/buy_beef": shop_buy_beef_fn(),
        "grove/shop/buy_stew": shop_buy_stew_fn(),
        "grove/shop/buy_swiftroot": shop_buy_swiftroot_fn(),
        "grove/shop/buy_campfire": shop_buy_campfire_fn(),
        "grove/shop/buy_guide": shop_buy_guide_fn(),
        "grove/shop/temper_blade": shop_temper_blade_fn(),
        "grove/shop/forge_edge": shop_forge_edge_fn(),
        "grove/reset": reset_fn(),
        "grove/restock": restock_fn(),
        "grove/sands/tick": sands_tick_fn(),
        "grove/skills/rend": rend_fn(),
    }
    funcs.update(build_sands_functions())
    funcs.update(build_frost_functions())
    funcs.update(build_deep_functions())
    return funcs
