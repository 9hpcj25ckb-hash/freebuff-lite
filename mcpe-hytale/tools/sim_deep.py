"""Orbis Grove v1.4 - headless sim scenarios: Deepworks (mine, ore depth rewards, workbench
recipes, skill perks, achievements, grove/start survival).

Imported by sim_orbis.py (dev test harness, not part of the addon).
"""
from sim_core import Sim, P
from sim_frost_a import slow
import orbis_funcs_deep as FD


def _dig(sim, x, y, z):
    """Break a block (what a player does with a pickaxe): the block becomes air."""
    sim.world["blocks"].pop((int(x), int(y), int(z)), None)


def _give(sim, p, coins=0, dusk=0, gild=0, star=0):
    """Set the recipe inputs (coins + named ore materials)."""
    for obj, val in (("o_coins", coins), ("o_dusk", dusk), ("o_gild", gild), ("o_star", star)):
        p["scores"][obj] = val


def _cast(sim, p, skill, cd_obj):
    """Cast a skill with its cooldown cleared."""
    p["scores"][cd_obj] = 0
    sim.run_fn("grove/skills/" + skill, p)


# ---------------------------------------------------------------------------
def scenario_deep_mine():
    print("== scenario: Deepworks mine build, ore mining, depth reward curve, cooldown, ore restore ==")
    sim = Sim()
    p = sim.mk_player("Nirab", (0, 64, 0))
    sim.tick(1)
    sim.run_fn("grove/start", p)
    sim.clear_log()

    # --- mine geometry (command-built under the Grove) + workbench station
    sim.check(sim.block_at(-15, 86, 6) == "cobblestone", "mine hall 1 floor cobblestone at y=86 (got %s)" % sim.block_at(-15, 86, 6))
    sim.check(sim.block_at(-15, 87, 6) == "air" and sim.block_at(-15, 90, 6) == "air", "mine hall 1 is open air y 87..90")
    sim.check(sim.block_at(-15, 91, 8) == "stonebrick" and sim.block_at(-15, 88, 0) == "stonebrick" and sim.block_at(-15, 91, 6) == "glowstone", "mine hall 1 ceiling (stonebrick + glowstone) and wall are set")
    sim.check(sim.block_at(-36, 78, 10) == "stonebrick" and sim.block_at(-36, 79, 10) == "air" and sim.block_at(-34, 79, 6) == "air", "mine hall 2 floor y=78 / air above, with the stair 3 opening at (-34,79,6) (got %s/%s)" % (sim.block_at(-36, 78, 10), sim.block_at(-36, 79, 10)))
    sim.check(sim.block_at(-48, 70, 6) == "polished_blackstone_bricks" and sim.block_at(-48, 71, 6) == "air", "mine hall 3 floor y=70 / air above (got %s/%s)" % (sim.block_at(-48, 70, 6), sim.block_at(-48, 71, 6)))
    sim.check(sim.block_at(10, 100, 11) == "cobblestone" and sim.block_at(10, 101, 11) == "air" and sim.block_at(10, 104, 11) == "stonebrick", "mine entrance stair (10,100..104,11): step / air / roof")
    sim.check(sim.block_at(-4, 87, 11) == "air" and sim.block_at(-4, 90, 11) == "stonebrick", "stair 1 doorway open in hall 1 east wall with stone lintel")
    sim.check(sim.block_at(-30, 79, 6) == "air" and sim.block_at(-42, 71, 6) == "air", "hall 2 and hall 3 doorways open")
    sim.check(sim.block_at(-20, 87, 10) == "air", "stair 1 steps are walkable air above the step")
    sim.check(sim.block_at(12, 101, 8) == "crafting_table", "Deepworks Workbench station block at (12,101,8)")
    sim.check(not any(sim.block_at(x, 101, 11) == "log" for x in range(10, 13)), "camp tree moved off the mine stair mouth")
    for idx, layer, x, y, z in FD.ORE_NODES:
        if sim.block_at(x, y, z) != FD.LAYERS[layer]["block"]:
            sim.check(False, "ore node %d at (%d,%d,%d) is %s, expected %s" % (idx, x, y, z, sim.block_at(x, y, z), FD.LAYERS[layer]["block"]))
    sim.check(len(FD.ORE_NODES) == FD.ORE_MARKER_CAP, "ore markers used %d equals the cap %d" % (len(FD.ORE_NODES), FD.ORE_MARKER_CAP))
    deep_txt = "\n".join(sim.funcs["grove/deep/tick"])
    sim.check(deep_txt.count(" o_orn %d" % FD.ORE_MARKER_CAP) == 1 and deep_txt.count(" o_orn %d" % (FD.ORE_MARKER_CAP + 1)) == 0,
              "grove/deep/tick sets exactly %d ore markers (capped)" % FD.ORE_MARKER_CAP)

    # --- shallow layer (y 86): iron_ore -> Duskiron Ore (+3 coins, +1 Mining XP)
    p["pos"] = [-25.0, 87.0, 3.0]
    _dig(sim, -26, 88, 2)
    sim.check(sim.block_at(-26, 88, 2) == "air", "dug ore block is air before the slow tick")
    sim.clear_log()
    slow(sim, 1)
    sim.check(P(p, "o_mined") == 1 and P(p, "o_dusk") == 1, "shallow ore: o_mined 1, o_dusk 1 (got %s/%s)" % (P(p, "o_mined"), P(p, "o_dusk")))
    sim.check(P(p, "o_coins") == 23 and P(p, "o_mxp") == 1, "shallow ore pays +3 coins, +1 Mining XP (got %s coins, %s mxp)" % (P(p, "o_coins"), P(p, "o_mxp")))
    sim.check(p["inv"].get("raw_iron") == 1, "shallow ore gives 1 Duskiron Ore item (raw_iron)")
    sim.check(sim.block_at(-26, 88, 2) == "iron_ore", "mined ore block restores to iron_ore")
    sim.check(P(p, "o_orncd") == 4 and P(p, "o_orn") == 0, "ore payout sets cooldown 4 and clears the marker")
    sim.check(any("You mine" in m and "Duskiron Ore" in m for m in sim.msgs()), "mining message shown")
    sim.check(P(p, "o_a8") == 1 and P(p, "o_acnt") == 1 and p["inv"].get("gold_ingot") == 1, "first ore unlocks Pick to Stone (+1 Deepworks Seal)")
    sim.check(abs(p["pos"][0] - (-25.0)) < 0.01 and abs(p["pos"][1] - 87.0) < 0.01, "mine is inside the rescue radius (player not teleported)")

    # --- cooldown: an instant second dig pays nothing until the cooldown runs out
    sim.clear_log()
    _dig(sim, -26, 88, 2)
    slow(sim, 1)
    sim.check(P(p, "o_coins") == 23 and P(p, "o_dusk") == 1, "ore cooldown blocks an instant second payout (coins %s, dusk %s)" % (P(p, "o_coins"), P(p, "o_dusk")))
    sim.check(sim.block_at(-26, 88, 2) == "air", "dug ore stays air while the miner is on cooldown")
    slow(sim, 2)
    sim.check(P(p, "o_coins") == 23 and sim.block_at(-26, 88, 2) == "air", "cooldown still blocking (o_orncd %s)" % P(p, "o_orncd"))
    slow(sim, 1)
    sim.check(P(p, "o_coins") == 26 and P(p, "o_dusk") == 2 and p["inv"].get("raw_iron") == 2, "after the cooldown the open ore pays again (coins %s, dusk %s)" % (P(p, "o_coins"), P(p, "o_dusk")))
    sim.check(sim.block_at(-26, 88, 2) == "iron_ore", "ore restored again after the second payout")

    # --- mid layer (y 78): gold_ore -> Gildstone Ore (+6 coins, +2 Mining XP)
    p["pos"] = [-41.0, 79.0, 3.0]
    _dig(sim, -42, 80, 3)
    slow(sim, 4)
    sim.check(P(p, "o_gild") == 1 and P(p, "o_coins") == 32 and p["inv"].get("raw_gold") == 1, "mid ore pays +6 coins and gives Gildstone Ore (coins %s, gild %s)" % (P(p, "o_coins"), P(p, "o_gild")))
    sim.check(sim.block_at(-42, 80, 3) == "gold_ore", "mid ore block restores to gold_ore")

    # --- deep layer (y 70): diamond_ore -> Starstone (+12 coins, +3 Mining XP)
    p["pos"] = [-53.0, 71.0, 3.0]
    _dig(sim, -54, 72, 3)
    slow(sim, 4)
    sim.check(P(p, "o_star") == 1 and P(p, "o_coins") == 44 and p["inv"].get("diamond") == 1, "deep ore pays +12 coins and gives Starstone (coins %s, star %s)" % (P(p, "o_coins"), P(p, "o_star")))
    sim.check(sim.block_at(-54, 72, 3) == "diamond_ore", "deep ore block restores to diamond_ore")
    sim.check(P(p, "o_mining") == 2 and P(p, "o_mxp") == 3, "mining XP 1+1+2+3=7 -> Mining level 2, 3 XP left (got lv %s, %s xp)" % (P(p, "o_mining"), P(p, "o_mxp")))
    sim.check(P(p, "o_a7") == 1 and P(p, "o_acnt") == 2 and p["inv"].get("gold_ingot") == 2, "deep Starstone unlocks Deep Delver (+1 seal)")
    sim.check(FD.LAYERS[1]["coins"] < FD.LAYERS[2]["coins"] < FD.LAYERS[3]["coins"] and FD.LAYERS[1]["mxp"] < FD.LAYERS[2]["mxp"] < FD.LAYERS[3]["mxp"],
              "depth reward curve: coins 3 < 6 < 12 and Mining XP 1 < 2 < 3")

    # --- nobody near: a broken ore pays nobody and the vein stays open until a miner arrives
    p["pos"] = [0.0, 101.0, 7.0]
    _dig(sim, -12, 88, 12)
    slow(sim, 4)
    sim.check(P(p, "o_mined") == 4 and P(p, "o_coins") == 44 and sim.block_at(-12, 88, 12) == "air", "ore broken with no miner nearby pays nothing and stays air")
    p["pos"] = [-11.0, 87.0, 11.0]
    slow(sim, 1)
    sim.check(P(p, "o_mined") == 5 and P(p, "o_coins") == 47 and sim.block_at(-12, 88, 12) == "iron_ore", "a miner who arrives later claims the open ore (+3 coins) and the node restores")

    # --- slow gating: grove/deep/tick runs once per 4 ticks
    slow(sim, 1)
    n0 = sim.fn_calls.get("grove/deep/tick", 0)
    sim.tick(3)
    sim.check(sim.fn_calls.get("grove/deep/tick", 0) == n0, "grove/deep/tick does not run on the 3 non-slow ticks")
    sim.tick(1)
    sim.check(sim.fn_calls.get("grove/deep/tick", 0) == n0 + 1, "grove/deep/tick runs on the slow tick")
    print("  mine scenario done; commands: %d" % sim.world["commands"])


# ---------------------------------------------------------------------------
def scenario_deep_craft():
    print("== scenario: Deepworks Workbench: 6 recipes (success + refusal), one-time upgrade, spam/restart guards ==")
    sim = Sim()
    p = sim.mk_player("Nirab", (0, 64, 0))
    sim.tick(1)
    sim.run_fn("grove/start", p)
    sim.clear_log()

    # --- station prompt + menu
    p["pos"] = [12.0, 101.0, 7.0]
    slow(sim, 1)
    sim.check(any("Deepworks Workbench" in m for m in sim.msgs()), "workbench prompt shown next to the station")
    sim.check(P(p, "o_prompt") == 160, "workbench prompt sets o_prompt 160")
    sim.clear_log()
    sim.run_fn("grove/craft", p)
    menu_txt = "\n".join(sim.msgs())
    for label in ("Groveborn Blade", "Sandreaver", "Rimecleaver", "Deepforge Cuirass", "Deepcore Pickaxe", "Deepglow Lantern Kit"):
        sim.check(label in menu_txt, "workbench menu lists %s" % label)

    # --- every recipe refuses cleanly with 0 materials and 0 coins
    _give(sim, p)
    for rec in ("tier2", "tier3", "tier4", "cuirass", "pickaxe", "deepglow"):
        sim.clear_log()
        before = dict((o, P(p, o)) for o in ("o_craft", "o_tier", "o_deepglow", "o_lightkit", "o_coins", "o_dusk", "o_gild", "o_star"))
        sim.run_fn("grove/craft/" + rec, p)
        msgs = "\n".join(sim.msgs())
        sim.check("Not enough" in msgs or "do not own" in msgs, "%s refuses with a message when short" % rec)
        sim.check(all(P(p, o) == before[o] for o in before), "%s refusal changes nothing" % rec)
        sim.check(p["mainhand"] == ("diamond_sword", 1, 0) and p["ench"].get("unbreaking") == 3, "%s refusal leaves the main hand untouched" % rec)
    sim.check(P(p, "o_craft") == 0 and p["inv"].get("lantern") is None, "no recipe paid out while materials and coins were missing")

    # --- tier 2: Groveborn Blade (2 Duskiron + 40 coins)
    _give(sim, p, coins=39, dusk=2)
    sim.clear_log()
    sim.run_fn("grove/craft/tier2", p)
    sim.check(any("Not enough coins" in m for m in sim.msgs()), "tier2 refuses at 39 coins with a message")
    sim.check(P(p, "o_coins") == 39 and P(p, "o_dusk") == 2 and P(p, "o_tier") == 1 and P(p, "o_craft") == 0, "tier2 coin refusal deducts nothing")
    _give(sim, p, coins=40, dusk=1)
    sim.clear_log()
    sim.run_fn("grove/craft/tier2", p)
    sim.check(any("Not enough Duskiron Ore" in m for m in sim.msgs()), "tier2 refuses at 1 Duskiron with a message")
    sim.check(P(p, "o_coins") == 40 and P(p, "o_dusk") == 1, "tier2 material refusal deducts nothing")
    _give(sim, p, coins=40, dusk=2)
    sim.clear_log()
    sim.run_fn("grove/craft/tier2", p)
    sim.check(p["mainhand"] == ("iron_sword", 1, 0) and p["ench"].get("unbreaking") == 3 and p["ench"].get("sharpness") == 1, "tier2 forges the Groveborn Blade (iron_sword, U3 + Sharp I)")
    sim.check(P(p, "o_coins") == 0 and P(p, "o_dusk") == 0 and P(p, "o_tier") == 2 and P(p, "o_craft") == 1, "tier2 deducts 2 Duskiron + 40 coins, sets tier 2, o_craft 1")
    for _ in range(4):
        sim.run_fn("grove/craft/tier2", p)
    sim.check(P(p, "o_coins") == 0 and P(p, "o_dusk") == 0 and P(p, "o_craft") == 1, "spam-clicking the recipe pays nothing more")
    sim.check(P(p, "o_a10") == 0, "Deepworks Smith waits for the slow tick")
    slow(sim, 1)
    sim.check(P(p, "o_a10") == 1 and P(p, "o_acnt") == 1 and p["inv"].get("gold_ingot") == 1, "first craft unlocks Deepworks Smith on the slow tick (+1 seal)")
    sim.run_fn("grove/start", p)
    sim.check(P(p, "o_tier") == 2 and P(p, "o_craft") == 1 and P(p, "o_coins") == 0 and P(p, "o_dusk") == 0, "grove/start keeps tier and craft count (no refill)")
    sim.clear_log()
    sim.run_fn("grove/craft/tier2", p)
    sim.check(P(p, "o_coins") == 0 and P(p, "o_craft") == 1 and "Not enough" in "\n".join(sim.msgs()), "tier2 still refuses after a restart (not farmable by restarting)")

    # --- tier 3: Sandreaver (2 Duskiron + 2 Gildstone + 120 coins)
    _give(sim, p, coins=120, dusk=2, gild=2)
    sim.clear_log()
    sim.run_fn("grove/craft/tier3", p)
    sim.check(p["mainhand"] == ("diamond_axe", 1, 0) and p["ench"].get("unbreaking") == 3 and p["ench"].get("sharpness") == 2, "tier3 forges Sandreaver (diamond_axe, U3 + Sharp II)")
    sim.check(P(p, "o_tier") == 3 and P(p, "o_coins") == 0 and P(p, "o_dusk") == 0 and P(p, "o_gild") == 0 and P(p, "o_craft") == 2, "tier3 deducts 2 Duskiron + 2 Gildstone + 120 coins, sets tier 3")

    # --- tier 4: Rimecleaver (2 Gildstone + 3 Starstone + 180 coins) + Frost Rend
    _give(sim, p, coins=180, gild=2, star=3)
    sim.clear_log()
    sim.run_fn("grove/craft/tier4", p)
    sim.check(p["mainhand"] == ("netherite_axe", 1, 0) and p["ench"].get("sharpness") == 3 and "orbis_skill_rend" in p["tags"], "tier4 forges Rimecleaver (netherite_axe, Sharp III) and unlocks Frost Rend")
    sim.check(P(p, "o_tier") == 4 and P(p, "o_coins") == 0 and P(p, "o_gild") == 0 and P(p, "o_star") == 0 and P(p, "o_craft") == 3, "tier4 deducts 2 Gildstone + 3 Starstone + 180 coins, sets tier 4")
    slow(sim, 1)
    sim.check(P(p, "o_a6") == 1 and P(p, "o_acnt") == 2, "tier-4 weapon unlocks Tier-4 Weapon on the slow tick (+1 seal)")

    # --- Deepforge Cuirass (new armor piece: 4 Duskiron + 2 Gildstone + 100 coins)
    _give(sim, p, coins=100, dusk=4, gild=2)
    sim.clear_log()
    sim.run_fn("grove/craft/cuirass", p)
    sim.check(p["armor"].get("slot.armor.chest") == ("diamond_chestplate", 1, 0), "cuirass forges the Deepforge Cuirass into the chest slot")
    sim.check(P(p, "o_coins") == 0 and P(p, "o_dusk") == 0 and P(p, "o_gild") == 0 and P(p, "o_craft") == 4, "cuirass deducts 4 Duskiron + 2 Gildstone + 100 coins")
    sim.check(p["mainhand"] == ("netherite_axe", 1, 0), "cuirass leaves the main hand alone")

    # --- Deepcore Pickaxe (new tool: 2 Duskiron + 1 Starstone + 80 coins)
    _give(sim, p, coins=80, dusk=2, star=1)
    sim.clear_log()
    sim.run_fn("grove/craft/pickaxe", p)
    sim.check(p["mainhand"] == ("diamond_pickaxe", 1, 0) and p["ench"].get("unbreaking") == 3 and p["ench"].get("efficiency") == 3, "pickaxe forges the Deepcore Pickaxe (diamond_pickaxe, U3 + Efficiency III)")
    sim.check(P(p, "o_coins") == 0 and P(p, "o_dusk") == 0 and P(p, "o_star") == 0 and P(p, "o_craft") == 5, "pickaxe deducts 2 Duskiron + 1 Starstone + 80 coins")

    # --- Deepglow upgrade for the dungeon lantern kit (one-time: needs Skadi's Frostlight Lantern Kit)
    _give(sim, p, coins=90, gild=2, star=1)
    sim.clear_log()
    sim.run_fn("grove/craft/deepglow", p)
    sim.check(any("do not own a Frostlight Lantern Kit" in m for m in sim.msgs()), "deepglow refuses without Skadi's lantern kit")
    sim.check(P(p, "o_coins") == 90 and P(p, "o_gild") == 2 and P(p, "o_star") == 1 and P(p, "o_deepglow") == 0, "deepglow refusal without the kit deducts nothing")
    p["scores"]["o_coins"] = 150
    sim.clear_log()
    sim.run_fn("grove/borea/shop/light", p)
    sim.check(P(p, "o_lightkit") == 1 and P(p, "o_coins") == 90 and p["inv"].get("lantern") == 4 and p["inv"].get("torch") == 16, "Skadi sells the Frostlight Lantern Kit (60 coins) and flags o_lightkit 1")
    sim.check(P(p, "o_trades") == 1, "trader purchase counts a trade (o_trades 1)")
    sim.clear_log()
    sim.run_fn("grove/craft/deepglow", p)
    sim.check(P(p, "o_deepglow") == 1 and P(p, "o_coins") == 0 and P(p, "o_gild") == 0 and P(p, "o_star") == 0 and P(p, "o_craft") == 6, "deepglow upgrades the kit: 2 Gildstone + 1 Starstone + 90 coins")
    sim.check(p["inv"].get("lantern") == 12 and p["inv"].get("torch") == 48, "deepglow adds 8 lanterns + 32 torches (got %s/%s)" % (p["inv"].get("lantern"), p["inv"].get("torch")))
    sim.check(p["effects"].get("night_vision") == 0 and p["durations"].get("night_vision") == 120, "deepglow grants Night Vision for 120 s")
    _give(sim, p, coins=90, gild=2, star=1)
    sim.clear_log()
    sim.run_fn("grove/craft/deepglow", p)
    sim.check(any("already yours" in m for m in sim.msgs()), "deepglow is one-time: second click refused with a message")
    sim.check(P(p, "o_coins") == 90 and P(p, "o_gild") == 2 and P(p, "o_star") == 1 and P(p, "o_deepglow") == 1 and p["inv"].get("lantern") == 12, "second deepglow click deducts nothing and gives nothing")
    slow(sim, 1)
    sim.check(P(p, "o_a5") == 1 and P(p, "o_a7") == 1 and P(p, "o_acnt") == 4, "slow tick unlocks Good Customer (trade) and Deep Delver (1 Starstone in the bag): o_acnt 4 (got %s/%s/%s)" % (P(p, "o_a5"), P(p, "o_a7"), P(p, "o_acnt")))
    sim.run_fn("grove/start", p)
    sim.check(P(p, "o_deepglow") == 1 and P(p, "o_lightkit") == 1 and P(p, "o_tier") == 4 and P(p, "o_craft") == 6, "grove/start keeps the Deepglow upgrade, kit flag, tier and craft count")
    print("  crafting scenario done; commands: %d" % sim.world["commands"])


def scenario_deep_all():
    from sim_deep_b import scenario_deep_perks, scenario_deep_achievements, scenario_deep_start_survival
    scenario_deep_mine()
    scenario_deep_craft()
    scenario_deep_perks()
    scenario_deep_achievements()
    scenario_deep_start_survival()
