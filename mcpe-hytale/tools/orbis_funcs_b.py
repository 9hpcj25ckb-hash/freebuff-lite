"""Orbis Grove - NPC, shop and utility function generators (part 3 of 3).

Imported by build_orbis.py; uses helpers from orbis_funcs.py and the world
functions from orbis_funcs_world.py.
"""
from orbis_funcs import rt, btn, ex1, sep, sc, tick_fn
from orbis_funcs_world import (start_fn, menu_fn, guide_fn, camp_fn, skills_fn,
                               slash_fn, slam_fn, boon_fn, mine_fn)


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
        ex1("@s[scores={o_quest=1..2}]", "tellraw @s " + rt("§aKweebec Scout: §fThe Trork Scouts are fast. Let them come to you, then strike. Use §bOrbis Slash§f when they crowd you.\n",
                                                              btn("§b[Skills]", "/function grove/skills"))),
        ex1("@s[scores={o_quest=3}]", "tellraw @s " + rt("§aKweebec Scout: §fBrutes are slow but tough - two Ember Shards each. Use §bOrbis Slash§f and keep moving.\n",
                                                           btn("§b[Skills]", "/function grove/skills"))),
        ex1("@s[scores={o_quest=4..5}]", "tellraw @s " + rt("§aKweebec Scout: §fVarthen hits hard up close and slams the ground around him. Step back when he roars, then strike.")),
        ex1("@s[scores={o_quest=6}]", "tellraw @s " + rt("§aKweebec Scout: §fThe grove is safe because of you. The Kweebec remember.")),
        "tellraw @s " + rt(btn("§e[Menu]", "/function grove/menu"), " ", btn("§b[Skills]", "/function grove/skills")),
    ]


def shop_fn():
    return [
        "tellraw @s " + rt(sep("§cTrork Deserter")),
        "tellraw @s " + rt("§7\"Coins first, questions never.\" §8| §eCoins: §f", sc("o_coins"), " §8| §eTokens: §f", sc("o_tokens")),
        ex1("@s[scores={o_on=0}]", "tellraw @s " + rt("§cTrork Deserter: §7Come back when you have started an adventure. ",
                                                        btn("§a[Begin Adventure]", "/function grove/start"))),
        "tellraw @s " + rt(btn("§b[Orbis Blade - 80 coins]", "/function grove/shop/buy_blade"), " ",
                           btn("§6[Trork Club - 60 coins]", "/function grove/shop/buy_club"), " ",
                           btn("§a[Kweebec Charm - 80 coins]", "/function grove/shop/buy_charm")),
        "tellraw @s " + rt(btn("§e[Golden Apple - 15 coins]", "/function grove/shop/buy_apple"), " ",
                           btn("§e[Cooked Beef x4 - 8 coins]", "/function grove/shop/buy_beef")),
        "tellraw @s " + rt(btn("§d[Temper Orbis Blade - 2 tokens]", "/function grove/shop/temper_blade"), " ",
                           btn("§d[Forge Warden's Edge - 4 tokens]", "/function grove/shop/forge_edge")),
        "tellraw @s " + rt("§7Weapons replace your main-hand item. Forged blades arrive enchanted (glint). Trork Club unlocks §6Trork Slam§7, Kweebec Charm unlocks §aNature's Boon§7.\n",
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
    lines.append(ex1(ok, "scoreboard players remove @s %s %d" % (obj, cost)))
    return lines


def shop_buy_blade_fn():
    return _spend_fn("o_coins", 80,
                     rt("§cNot enough coins. §7The §bOrbis Blade§7 costs §e80 coins§7 - you have §e", sc("o_coins"), "§7."),
                     "blade",
                     ["replaceitem entity @s slot.weapon.mainhand 0 diamond_sword 1 0",
                      "enchant @s unbreaking 3",
                      "tellraw @s " + rt("§aPurchased §bOrbis Blade§a! §7It is now in your main hand (Unbreaking III). It replaces your previous main-hand item."),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_club_fn():
    return _spend_fn("o_coins", 60,
                     rt("§cNot enough coins. §7The §6Trork Club§7 costs §e60 coins§7 - you have §e", sc("o_coins"), "§7."),
                     "club",
                     ["replaceitem entity @s slot.weapon.mainhand 0 iron_axe 1 0",
                      "enchant @s unbreaking 3",
                      "tag @s add orbis_skill_slam",
                      "tellraw @s " + rt("§aPurchased §6Trork Club§a! §7Unlocked skill: §6Trork Slam§7. It replaces your previous main-hand item.\n",
                                         btn("§b[Skills]", "/function grove/skills")),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_charm_fn():
    return _spend_fn("o_coins", 80,
                     rt("§cNot enough coins. §7The §aKweebec Charm§7 costs §e80 coins§7 - you have §e", sc("o_coins"), "§7."),
                     "charm",
                     ["replaceitem entity @s slot.weapon.mainhand 0 golden_sword 1 0",
                      "enchant @s unbreaking 3",
                      "tag @s add orbis_skill_boon",
                      "tellraw @s " + rt("§aPurchased §aKweebec Charm§a! §7Unlocked skill: §aNature's Boon§7. It replaces your previous main-hand item.\n",
                                         btn("§b[Skills]", "/function grove/skills")),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_apple_fn():
    return _spend_fn("o_coins", 15,
                     rt("§cNot enough coins. §7A Golden Apple costs §e15 coins§7 - you have §e", sc("o_coins"), "§7."),
                     "apple",
                     ["give @s golden_apple 1 0",
                      "tellraw @s " + rt("§aPurchased §eGolden Apple§a! §7Added to your inventory."),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_buy_beef_fn():
    return _spend_fn("o_coins", 8,
                     rt("§cNot enough coins. §7Cooked Beef x4 costs §e8 coins§7 - you have §e", sc("o_coins"), "§7."),
                     "beef",
                     ["give @s cooked_beef 4 0",
                      "tellraw @s " + rt("§aPurchased §eCooked Beef x4§a! §7Added to your inventory."),
                      "playsound random.orb @s ~ ~ ~ 1 1.3"])


def shop_temper_blade_fn():
    return _spend_fn("o_tokens", 2,
                     rt("§cNot enough tokens. §7Tempering the Orbis Blade costs §d2 tokens§7 - you have §d", sc("o_tokens"), "§7."),
                     "temper",
                     ["replaceitem entity @s slot.weapon.mainhand 0 diamond_sword 1 0",
                      "enchant @s unbreaking 3",
                      "enchant @s sharpness 2",
                      "tellraw @s " + rt("§dThe Trork Deserter tempers your §bOrbis Blade§d: Unbreaking III + Sharpness II. It replaces your main-hand item."),
                      "playsound random.anvil_land @s ~ ~ ~ 1 1.0"])


def shop_forge_edge_fn():
    return _spend_fn("o_tokens", 4,
                     rt("§cNot enough tokens. §7Forging §fWarden's Edge§7 costs §d4 tokens§7 - you have §d", sc("o_tokens"), "§7."),
                     "forge",
                     ["replaceitem entity @s slot.weapon.mainhand 0 netherite_sword 1 0",
                      "enchant @s unbreaking 3",
                      "enchant @s sharpness 2",
                      "tellraw @s " + rt("§dForged §fWarden's Edge§d: Unbreaking III + Sharpness II. It replaces your main-hand item."),
                      "playsound random.anvil_land @s ~ ~ ~ 1 0.9"])


# ---------------------------------------------------------------------------
# Utility functions
# ---------------------------------------------------------------------------

def reset_fn():
    lines = []
    for obj, val in (("o_on", 0), ("o_quest", 0), ("o_coins", 0), ("o_tokens", 0), ("o_shards", 0),
                     ("o_combat", 1), ("o_cxp", 0), ("o_mining", 1), ("o_mxp", 0),
                     ("o_cdslash", 0), ("o_cdslam", 0), ("o_cdboon", 0), ("o_cdmine", 0),
                     ("o_hud", 0), ("o_prompt", 0), ("o_seen", 1)):
        lines.append("scoreboard players set @s %s %d" % (obj, val))
    for tag in ("orbis_skill_slash", "orbis_skill_slam", "orbis_skill_boon", "orbis_in_grove", "orbis_in_dungeon"):
        lines.append("tag @s remove %s" % tag)
    lines.append("tellraw @s " + rt("§eYour Orbis Grove progress has been reset (the world and the Trork stay). §fRun §a/function grove/start§f to begin again."))
    return lines


def restock_fn():
    return [
        "tellraw @s " + rt("§7Restocking the Emerald Grove: 2 Trork Scouts and 1 Trork Brute lumber back in."),
        "summon orbis:trork_scout -21 101 -6",
        "summon orbis:trork_scout -30 101 7",
        "summon orbis:trork_brute -43 101 -3",
        "particle minecraft:explosion_manual -29 101 0",
        "playsound mob.villager.yes @s ~ ~ ~ 1 1",
    ]


def _shop_name(path):
    return "grove/" + path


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
        "grove/shop/buy_blade": shop_buy_blade_fn(),
        "grove/shop/buy_club": shop_buy_club_fn(),
        "grove/shop/buy_charm": shop_buy_charm_fn(),
        "grove/shop/buy_apple": shop_buy_apple_fn(),
        "grove/shop/buy_beef": shop_buy_beef_fn(),
        "grove/shop/temper_blade": shop_temper_blade_fn(),
        "grove/shop/forge_edge": shop_forge_edge_fn(),
        "grove/reset": reset_fn(),
        "grove/restock": restock_fn(),
    }
    return funcs
