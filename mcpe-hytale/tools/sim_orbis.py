#!/usr/bin/env python3
"""Orbis Grove - headless logic simulator entry point (dev test harness, not part of the addon).

The engine lives in sim_core.py, the main quest-chain scenario below, and the
extra scenarios in sim_scenarios.py (re-arm/reset/multi-player) and sim_camp.py
(wildlife, caps, Scout hunt, new shop goods, Grove Guide).
"""
import sys

from sim_core import *  # noqa: F401,F403
from sim_frost import slow


def scenario_main():
    print("== scenario: full quest chain + boss + shop + skills + mining ==")
    sim = Sim()
    p = sim.mk_player("Nirab", (0, 64, 0))
    sim.tick(1)
    sim.check(any("ORBIS GROVE" in m and "Begin Adventure" in m for m in sim.msgs()),
              "first-join guide shown before start")
    sim.check(P(p, "o_seen") == 1 and P(p, "o_on") == 0, "join flags (seen=1, on=0)")
    sim.tick(3)
    sim.check(sum(1 for m in sim.msgs() if "ORBIS GROVE" in m) == 1, "welcome shown only once")
    sim.clear_log()

    sim.run_fn("grove/start", p)
    sim.check(P(p, "o_on") == 1 and P(p, "o_quest") == 1, "start: on=1 quest=1")
    sim.check(P(p, "o_coins") == 20 and P(p, "o_combat") == 1 and P(p, "o_mining") == 1, "start: 20 coins, levels 1/1")
    sim.check(p["mainhand"] == ("diamond_sword", 1, 0) and p["ench"].get("unbreaking") == 3, "start: Orbis Blade")
    sim.check(p["inv"].get("stone_pickaxe") == 1 and p["inv"].get("bread") == 4, "start: pickaxe + bread")
    sim.check("orbis_skill_slash" in p["tags"], "start: slash unlocked")
    sim.check(p["pos"] == [0.0, 101.0, 7.0], "start: teleported to camp")
    sim.check(len(sim.by_type("orbis:core")) == 1, "start: one core")
    sim.check(len(sim.by_type("orbis:elder")) == 1 and len(sim.by_type("orbis:trork_deserter")) == 1
              and len(sim.by_type("orbis:kweebec_scout")) == 1, "start: 3 NPCs")
    sim.check(len(sim.by_type("orbis:trork_scout")) == 5 and len(sim.by_type("orbis:trork_brute")) == 2, "start: 5 scouts + 2 brutes")
    sim.check(len(sim.by_type("orbis:wild_beast")) == 2 and len(sim.by_type("orbis:kweebec_guard")) == 2, "start: 2 beasts + 2 guards")
    sim.check(len(sim.by_type("orbis:grove_rabbit")) == 3 and len(sim.by_type("orbis:meadow_fowl")) == 2
              and len(sim.by_type("orbis:sunscale_skink")) == 2, "start: 3 rabbits + 2 fowl + 2 skinks")
    sim.check(p["inv"].get("book") == 1, "start: Grove Guide book")
    sim.check(not sim.world["gate_open"], "start: gate sealed")
    sim.clear_log()
    sim.tick(10)
    hud = [m for m in sim.msgs() if "[HUD actionbar]" in m]
    sim.check(hud and "Speak with" in hud[-1], "HUD quest 1 text: %r" % (hud[-1] if hud else None))
    sim.clear_log()

    sim.run_fn("grove/npc/elder", p)
    sim.check(any("Accept: Slay the Trork Scouts" in m for m in sim.msgs()), "elder offers accept button at q1")
    sim.run_fn("grove/npc/elder_accept", p)
    sim.check(P(p, "o_quest") == 2, "accept: quest 2")
    sim.clear_log()

    sim.kill_one("orbis:trork_scout")
    sim.tick(6)
    sim.check(P(p, "o_shards") == 1 and P(p, "o_cxp") == 1, "1 scout: shards 1, cxp 1 (got %s/%s)" % (P(p, "o_shards"), P(p, "o_cxp")))
    sim.check(P(p, "o_quest") == 2, "still quest 2 with 4 scouts alive")
    for _ in range(4):
        sim.kill_one("orbis:trork_scout")
    sim.tick(6)
    sim.check(P(p, "o_quest") == 3, "all 5 scouts dead -> quest 3 (got %s)" % P(p, "o_quest"))
    sim.check(P(p, "o_coins") == 50, "q2->3 reward: 50 coins (got %s)" % P(p, "o_coins"))
    sim.check(P(p, "o_combat") == 2 and P(p, "o_cxp") == 0, "5 cxp -> combat 2, xp 0 (got %s/%s)" % (P(p, "o_combat"), P(p, "o_cxp")))
    sim.check(P(p, "o_shards") == 5, "5 shards after scouts (got %s)" % P(p, "o_shards"))
    sim.clear_log()

    sim.kill_one("orbis:trork_brute")
    sim.tick(6)
    sim.check(P(p, "o_shards") == 7 and P(p, "o_cxp") == 2, "1 brute: shards 7, cxp 2 (got %s/%s)" % (P(p, "o_shards"), P(p, "o_cxp")))
    sim.check(P(p, "o_quest") == 3, "still quest 3 at 7 shards")
    sim.kill_one("orbis:trork_brute")
    sim.tick(6)
    sim.check(P(p, "o_shards") == 9, "2 brutes: shards 9 (got %s)" % P(p, "o_shards"))
    sim.check(P(p, "o_quest") == 4, "8+ shards -> quest 4 (got %s)" % P(p, "o_quest"))
    sim.check(P(p, "o_coins") == 80 and P(p, "o_tokens") == 2, "q3->4 reward: 80 coins, 2 tokens (got %s/%s)" % (P(p, "o_coins"), P(p, "o_tokens")))
    sim.clear_log()

    sim.tick(5)
    sim.check(P(p, "o_quest") == 4, "quest 4 persists outside hall")
    p["pos"] = [25.0, 101.0, 0.0]
    sim.tick(1)
    sim.check(P(p, "o_quest") == 5, "hall entrance -> quest 5 (got %s)" % P(p, "o_quest"))
    sim.check(not sim.world["gate_open"] and len(sim.by_type("orbis:varthen")) == 0, "v1.3 dungeon: arena door sealed at quest 5, Varthen asleep (key + 3 waves gate the boss)")
    slow(sim)  # activation
    core = sim.by_type("orbis:core")[0]
    dgm = [x for x in sim.entities if "orbis_dg" in x["tags"]]
    sim.check(P(core, "o_dgact") == 1 and len(dgm) == 9 and sum(1 for x in dgm if x["etype"] == "orbis:frost_leaper") == 6 and sum(1 for x in dgm if x["etype"] == "orbis:ice_warden") == 3, "dungeon room packs spawned (6 leapers + 3 wardens)")
    sim.clear_log()

    # Key room -> Frost Key -> open the arena door
    for e in [x for x in sim.entities if "orbis_dkey" in x["tags"]]:
        sim.entities.remove(e)
    slow(sim)
    sim.check(P(p, "o_fkey") == 1 and p["inv"].get("iron_nugget") == 1, "key room drops the Frost Key")
    p["pos"] = [28.0, 101.0, 0.0]
    sim.run_fn("grove/dungeon/door", p)
    sim.check(sim.world["gate_open"] and P(core, "o_door") == 1, "Frost Key opens the arena door")
    sim.clear_log()

    # 3 arena waves, then Varthen wakes
    for wave in (1, 2, 3):
        slow(sim)
        adds = [x for x in sim.entities if "orbis_dadd" in x["tags"]]
        sim.check(P(core, "o_dwv") == wave and len(adds) > 0, "arena wave %d spawned (o_dwv %s, adds %d)" % (wave, P(core, "o_dwv"), len(adds)))
        sim.check(len(sim.by_type("orbis:varthen")) == 0, "Varthen asleep during wave %d" % wave)
        for e in adds:
            sim.entities.remove(e)
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    boss = sim.by_type("orbis:varthen")[0]
    sim.check(P(core, "o_bact") == 1 and P(core, "o_dwv") == 4, "Varthen wakes after 3 waves (bact %s, dwv %s)" % (P(core, "o_bact"), P(core, "o_dwv")))
    sim.check(P(boss, "o_aoecd") == 24, "boss slam timer initialised to 25 then ticked to 24 (got %s)" % P(boss, "o_aoecd"))
    sim.clear_log()

    p["pos"] = [39.0, 101.0, 0.0]
    hp0 = p["hp"]
    slow(sim, 24)
    sim.check(p["hp"] == hp0 - 6, "boss AoE dealt 6 to player within 5 blocks (hp %s -> %s)" % (hp0, p["hp"]))
    sim.check(any("slams the ground" in m for m in sim.msgs()), "AoE warning message shown")
    sim.check(P(boss, "o_aoecd") == 35, "slam timer resets to 35 (got %s)" % P(boss, "o_aoecd"))
    sim.check(len([x for x in sim.by_type("orbis:trork_scout") if 31 <= x["pos"][0] <= 47]) == 0, "no adds yet at tick 100")
    hp1 = p["hp"]
    slow(sim, 35)
    sim.check(p["hp"] == hp1 - 6, "second AoE after 35 slow ticks (hp %s -> %s)" % (hp1, p["hp"]))

    slow(sim, 10)
    adds = len([x for x in sim.by_type("orbis:trork_scout") if 31 <= x["pos"][0] <= 47])
    sim.check(adds == 2, "first add wave = 2 scouts (got %d)" % adds)
    sim.check(P(core, "o_adds") == 2, "core adds = 2 (got %s)" % P(core, "o_adds"))
    slow(sim, 70)
    hall = len([x for x in sim.by_type("orbis:trork_scout") if 31 <= x["pos"][0] <= 47])
    sim.check(hall == 4, "second add wave -> 4 scouts (got %d)" % hall)
    sim.check(P(core, "o_adds") == 4, "core adds = 4")
    slow(sim, 70)
    sim.check(len([x for x in sim.by_type("orbis:trork_scout") if 31 <= x["pos"][0] <= 47]) == 4, "add cap respected (still 4)")

    sim.entities.remove(boss)
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_quest") == 6, "boss dead -> quest 6 (got %s)" % P(p, "o_quest"))
    sim.check(P(p, "o_coins") == 200, "boss reward coins 200 (got %s)" % P(p, "o_coins"))
    sim.check(P(p, "o_tokens") == 5, "boss reward tokens 5 (got %s)" % P(p, "o_tokens"))
    sim.check(p["mainhand"] == ("netherite_sword", 1, 0) and p["ench"].get("unbreaking") == 3 and p["ench"].get("sharpness") == 2,
              "boss reward: Warden's Edge (got %s %s)" % (p["mainhand"], p["ench"]))
    sim.check(len([x for x in sim.by_type("orbis:trork_scout") if 31 <= x["pos"][0] <= 47]) == 0, "leftover arena adds killed")
    sim.check(P(core, "o_bact") == 0 and P(core, "o_adds") == 0, "core bact=0 adds=0 after victory")
    sim.check(P(core, "o_dwv") == 5 and sim.world["setblocks"].get((44, 101, 0)) == "chest", "final reward chest placed at (44,101,0)")
    sim.check(P(p, "o_combat") == 3 and P(p, "o_cxp") == 2, "boss +3 cxp -> combat 3, cxp 2 (got %s/%s)" % (P(p, "o_combat"), P(p, "o_cxp")))
    sim.check(any("Varthen has fallen" in m for m in sim.msgs()), "victory message shown")
    sim.clear_log()
    p["pos"] = [0.0, 101.0, 7.0]
    sim.tick(10)
    hud = [m for m in sim.msgs() if "[HUD actionbar]" in m]
    sim.check(hud and "Grove saved" in hud[-1], "HUD quest 6 text at camp (got %r)" % (hud[-1] if hud else None))
    sim.check(not any("Varthen, Grove Warden" in m and "BOSS" in m for m in sim.msgs()), "boss banner gone after victory")
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dgact") == 0 and len([x for x in sim.entities if "orbis_dg" in x["tags"]]) == 0, "leaving the hall clears dungeon mobs")
    sim.clear_log()

    sim.run_fn("grove/shop/buy_charm", p)
    sim.check(P(p, "o_coins") == 120 and p["mainhand"] == ("golden_sword", 1, 0) and "orbis_skill_boon" in p["tags"],
              "buy charm: coins 120, golden_sword, boon unlocked")
    sim.check(p["ench"].get("unbreaking") == 3, "charm has unbreaking 3")
    sim.run_fn("grove/shop/buy_club", p)
    sim.check(P(p, "o_coins") == 60 and p["mainhand"] == ("iron_axe", 1, 0) and "orbis_skill_slam" in p["tags"],
              "buy club: coins 60, iron_axe, slam unlocked")
    sim.run_fn("grove/shop/buy_apple", p)
    sim.check(P(p, "o_coins") == 45 and p["inv"].get("golden_apple") == 1, "buy apple: coins 45, apple x1")
    sim.run_fn("grove/shop/buy_beef", p)
    sim.check(P(p, "o_coins") == 37 and p["inv"].get("cooked_beef") == 4, "buy beef: coins 37, beef x4")
    sim.run_fn("grove/shop/buy_blade", p)
    sim.check(P(p, "o_coins") == 37 and p["mainhand"][0] == "iron_axe", "blade refused at 37 coins")
    sim.check(any("Not enough coins" in m for m in sim.msgs()[-1:]), "not-enough-coins message shown")
    sim.clear_log()
    sim.run_fn("grove/shop/temper_blade", p)
    sim.check(P(p, "o_tokens") == 3 and p["mainhand"] == ("diamond_sword", 1, 0) and p["ench"] == {"unbreaking": 3, "sharpness": 2},
              "temper blade: tokens 3, diamond_sword unbreaking 3 sharpness 2 (got %s %s %s)" % (P(p, "o_tokens"), p["mainhand"], p["ench"]))
    sim.run_fn("grove/shop/forge_edge", p)
    sim.check(P(p, "o_tokens") == 3 and p["mainhand"][0] == "diamond_sword", "forge edge refused at 3 tokens")
    sim.run_fn("grove/shop/buy_charm", p)
    sim.check(P(p, "o_coins") == 37, "charm refused at 37 coins")
    sim.clear_log()
    sim.run_fn("grove/skills/slam", p)
    sim.check(any("Trork Slam!" in m for m in sim.msgs()), "slam cast works")
    sim.check(P(p, "o_cdslam") == 240, "slam cd 240 (got %s)" % P(p, "o_cdslam"))
    sim.clear_log()
    sim.run_fn("grove/skills/slam", p)
    sim.check(any("still recharging" in m for m in sim.msgs()), "slam cooldown blocks reuse")
    sim.tick(240)
    sim.clear_log()
    sim.run_fn("grove/skills/slam", p)
    sim.check(any("Trork Slam!" in m for m in sim.msgs()), "slam cast works after cooldown")
    sim.run_fn("grove/skills/boon", p)
    sim.check("instant_health" in p["effects"] and "regeneration" in p["effects"] and "absorption" in p["effects"], "boon effects")
    sim.check(P(p, "o_cdboon") == 400, "boon cd 400")

    sim.clear_log()
    p["pos"] = [0.0, 101.0, 7.0]
    sim.tick(6)
    sim.run_fn("grove/mine", p)
    sim.check(P(p, "o_coins") == 37 and P(p, "o_mxp") == 0, "mining far from vein does nothing")
    p["pos"] = [-10.0, 101.0, 9.0]
    sim.run_fn("grove/mine", p)
    sim.check(P(p, "o_coins") == 39 and P(p, "o_mxp") == 1, "mine: +2 coins +1 mxp (got %s/%s)" % (P(p, "o_coins"), P(p, "o_mxp")))
    sim.clear_log()
    sim.run_fn("grove/mine", p)
    sim.check(P(p, "o_coins") == 39, "mine on cooldown refused")
    sim.check(any("cooling down" in m for m in sim.msgs()[-1:]), "mining cooldown message")
    sim.tick(30)
    for _ in range(3):
        sim.run_fn("grove/mine", p)
        sim.tick(30)
    sim.check(P(p, "o_mining") == 2 and P(p, "o_mxp") == 0, "4 mining xp -> Mining 2 (got %s/%s)" % (P(p, "o_mining"), P(p, "o_mxp")))
    sim.check(P(p, "o_coins") == 45, "4 mines -> coins 45 (got %s)" % P(p, "o_coins"))

    sim.run_fn("grove/restock", p)
    sim.check(len(sim.by_type("orbis:trork_scout")) == 2 and len(sim.by_type("orbis:trork_brute")) == 1, "restock adds 2 scouts + 1 brute (got %d/%d)" % (len(sim.by_type("orbis:trork_scout")), len(sim.by_type("orbis:trork_brute"))))
    p["pos"] = [0.0, 101.0, 7.0]
    sim.tick(6)
    sim.check(P(core, "o_ps") == 2 and P(core, "o_pb") == 1, "restock updates prev counts (got %s/%s)" % (P(core, "o_ps"), P(core, "o_pb")))
    sim.check(P(p, "o_shards") == 9, "no shard change from restock while quest 6")
    s = sim.by_type("orbis:trork_scout")[0]
    s["pos"] = [0.0, 101.0, 5.0]
    sim.tick(240)
    hps = s["hp"]
    sim.run_fn("grove/skills/slash", p)
    sim.check(s["hp"] == hps - 12, "slash deals 12 to scout within 6 blocks (hp %s -> %s)" % (hps, s["hp"]))
    sim.clear_log()
    sim.run_fn("grove/skills/slash", p)
    sim.check(any("still recharging" in m for m in sim.msgs()), "slash cooldown works")
    sim.tick(140)
    sim.run_fn("grove/skills/slash", p)
    sim.tick(6)
    sim.check(len(sim.by_type("orbis:trork_scout")) == 1, "second slash killed the 20 hp scout")
    sim.check(P(p, "o_quest") == 6, "quest stays 6")

    for fn in ("grove/menu", "grove/guide", "grove/skills", "grove/camp", "grove/npc/elder", "grove/npc/shop",
               "grove/npc/scout", "grove/npc/elder_accept", "grove/skills/boon", "grove/skills/slam",
               "grove/npc/wayfinder", "grove/borea/npc/yrsa", "grove/borea/npc/skadi", "grove/borea/trade",
               "grove/dungeon/door", "grove/travel/borea", "grove/travel/camp"):
        sim.run_fn(fn, p)
    print("  main scenario done; commands: %d" % sim.world["commands"])
    return sim


def main():
    scenario_main()
    from sim_scenarios import scenario_rearm_and_reset
    from sim_camp import scenario_camp_life
    from sim_sands import scenario_sands_all
    from sim_frost import scenario_frost_all
    from sim_deep import scenario_deep_all
    scenario_rearm_and_reset()
    scenario_camp_life()
    scenario_sands_all()
    scenario_frost_all()
    scenario_deep_all()
    bad = 0
    for o in ALL_SIMS:
        for e in o.errors:
            print("  ERROR:", e)
            bad += 1
    print("  simulations run: %d, total failed checks: %d" % (len(ALL_SIMS), bad))
    if bad:
        print("SIMULATION FAILED (%d problems)" % bad)
        return 1
    print("SIMULATION PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
