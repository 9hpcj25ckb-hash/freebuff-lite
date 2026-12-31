"""Orbis Grove - headless sim scenario: camp life (wildlife, caps, Scout hunt, new shop goods, Grove Guide).

Imported by sim_orbis.py (dev test harness, not part of the addon).
"""
from sim_core import Sim, P
import orbis_defs as D


def scenario_camp_life():
    print("== scenario: camp life (wildlife, caps, Scout hunt, new shop goods, Grove Guide) ==")
    sim = Sim()
    p = sim.mk_player("Nirab", [0.0, 64.0, 0.0])
    sim.tick(1)
    sim.clear_log()
    sim.run_fn("grove/start", p)
    sim.check(len(sim.by_type("orbis:grove_rabbit")) == 3 and len(sim.by_type("orbis:meadow_fowl")) == 2
              and len(sim.by_type("orbis:sunscale_skink")) == 2, "start: wildlife 3/2/2")
    sim.check(p["inv"].get("book") == 1, "start: Grove Guide book")
    for short in ("grove_rabbit", "meadow_fowl", "sunscale_skink"):
        ent = D.ENTITY_BY_SHORT[short]
        sim.check(ent.get("loot") in D.LOOT_TABLES, "%s loot table registered" % short)
        sim.check("attack" not in ent, "%s is passive" % short)
    core = sim.by_type("orbis:core")[0]
    sim.tick(5)
    sim.check(P(core, "o_wb") == 2 and P(core, "o_cc") == 7, "core counts: 2 beasts, 7 critters (got %s/%s)" % (P(core, "o_wb"), P(core, "o_cc")))
    sim.clear_log()
    # Scout offers the repeatable hunt
    sim.run_fn("grove/npc/scout", p)
    sim.check(any("Accept: Hunt 3 Wild Beasts" in m for m in sim.msgs()), "scout offers hunt after start")
    sim.clear_log()
    sim.run_fn("grove/npc/scout_accept", p)
    sim.check(P(p, "o_hunt") == 1 and P(p, "o_hk") == 0, "hunt accepted (hunt=1, hk=0)")
    sim.check(len(sim.by_type("orbis:wild_beast")) == 5, "accept sends 3 beasts when 2 live (got %d)" % len(sim.by_type("orbis:wild_beast")))
    sim.check(any("Hunt accepted" in m for m in sim.msgs()), "accept shows the Hunt accepted message")
    sim.clear_log()
    sim.tick(5)
    sim.check(P(core, "o_wb") == 5 and P(core, "o_pw") == 5, "core wb/pw = 5 after accept (got %s/%s)" % (P(core, "o_wb"), P(core, "o_pw")))
    sim.check(P(p, "o_hk") == 0, "no hunt credit from fresh summons (hk=%s)" % P(p, "o_hk"))
    for _ in range(2):
        sim.kill_one("orbis:wild_beast")
    sim.tick(5)
    sim.check(P(p, "o_hk") == 2, "2 beasts killed -> hunt 2/3 (got %s)" % P(p, "o_hk"))
    sim.clear_log()
    sim.tick(10)
    hud = [m for m in sim.msgs() if "[HUD actionbar]" in m]
    sim.check(hud and "Wild Beast hunt: §e2§f/3" in hud[-1], "actionbar hunt progress: %r" % (hud[-1] if hud else None))
    sim.clear_log()
    sim.run_fn("grove/npc/scout", p)
    sim.check(any("The hunt is on" in m for m in sim.msgs()), "scout shows progress while hunt is active")
    sim.clear_log()
    sim.run_fn("grove/npc/scout_turnin", p)
    sim.check(P(p, "o_coins") == 20 and P(p, "o_hunt") == 1, "turn-in refused before 3 kills (coins %s hunt %s)" % (P(p, "o_coins"), P(p, "o_hunt")))
    sim.check(any("Not yet" in m for m in sim.msgs()), "turn-in early shows Not yet")
    sim.clear_log()
    sim.kill_one("orbis:wild_beast")
    sim.tick(5)
    sim.check(P(p, "o_hk") == 3, "3 beasts killed -> hunt 3/3 (got %s)" % P(p, "o_hk"))
    sim.run_fn("grove/npc/scout", p)
    sim.check(any("Turn in hunt" in m for m in sim.msgs()), "scout offers turn-in at 3/3")
    sim.clear_log()
    sim.run_fn("grove/npc/scout_turnin", p)
    sim.check(P(p, "o_coins") == 45 and P(p, "o_cxp") == 3, "turn-in: +25 coins, +3 cxp (got %s/%s)" % (P(p, "o_coins"), P(p, "o_cxp")))
    sim.check(P(p, "o_hunt") == 0 and P(p, "o_hk") == 0, "turn-in clears hunt flag and count (got %s/%s)" % (P(p, "o_hunt"), P(p, "o_hk")))
    sim.check(any("Hunt complete" in m for m in sim.msgs()), "turn-in shows the Hunt complete message")
    sim.check(len(sim.by_type("orbis:wild_beast")) == 2, "2 beasts left after the hunt")
    sim.clear_log()
    # Second hunt: repeatable, and 6 Combat XP raises Combat to level 2
    sim.run_fn("grove/npc/scout_accept", p)
    sim.check(P(p, "o_hunt") == 1 and len(sim.by_type("orbis:wild_beast")) == 5, "second accept: 2+3=5 beasts (got %d)" % len(sim.by_type("orbis:wild_beast")))
    sim.tick(5)
    sim.check(P(core, "o_wb") == 5, "core wb=5 for second hunt")
    for _ in range(3):
        sim.kill_one("orbis:wild_beast")
    sim.tick(5)
    sim.check(P(p, "o_hk") == 3, "second hunt 3/3 (got %s)" % P(p, "o_hk"))
    sim.run_fn("grove/npc/scout_turnin", p)
    sim.check(P(p, "o_coins") == 70 and P(p, "o_cxp") == 6, "second turn-in: coins 70, cxp 6 (got %s/%s)" % (P(p, "o_coins"), P(p, "o_cxp")))
    sim.tick(1)
    sim.check(P(p, "o_combat") == 2 and P(p, "o_cxp") == 1, "6 Combat XP -> Combat 2, 1 XP left (got %s/%s)" % (P(p, "o_combat"), P(p, "o_cxp")))
    sim.tick(5)
    sim.check(P(core, "o_wb") == 2, "core wb back to 2")
    sim.clear_log()
    # Wildlife feeds the shop economy: one critter kill pays +1 coin (and drops Emerald Coins + forage)
    sim.kill_one("orbis:grove_rabbit")
    sim.tick(5)
    sim.check(P(p, "o_coins") == 71, "rabbit kill pays +1 coin (got %s)" % P(p, "o_coins"))
    sim.check(P(core, "o_cc") == 6 and len(sim.by_type("orbis:grove_rabbit")) == 2, "critter count 6 and 2 rabbits left (got %s)" % P(core, "o_cc"))
    sim.check(P(p, "o_shards") == 0, "critter kill gives no Ember Shards")
    sim.clear_log()
    sim.run_fn("grove/start", p)
    sim.check(len(sim.by_type("orbis:grove_rabbit")) == 3 and P(p, "o_coins") == 71, "restart re-places wildlife, keeps coins")
    sim.tick(5)
    sim.check(P(p, "o_coins") == 71, "restart does not mint coins from fresh critters (got %s)" % P(p, "o_coins"))
    sim.clear_log()
    # Entity caps: scouts 6, brutes 3, wild beasts 6
    for i in range(10):
        sim.mk_entity("orbis:trork_scout", (-20.0 - i, 101.0, 0.0))
    for i in range(5):
        sim.mk_entity("orbis:trork_brute", (-25.0 - i, 101.0, 0.0))
    for i in range(8):
        sim.mk_entity("orbis:wild_beast", (-30.0 - i, 101.0, 0.0))
    sim.tick(48)
    sim.check(len(sim.by_type("orbis:trork_scout")) == 6, "scout cap 6 (got %d)" % len(sim.by_type("orbis:trork_scout")))
    sim.check(len(sim.by_type("orbis:trork_brute")) == 3, "brute cap 3 (got %d)" % len(sim.by_type("orbis:trork_brute")))
    sim.check(len(sim.by_type("orbis:wild_beast")) == 6, "wild beast cap 6 (got %d)" % len(sim.by_type("orbis:wild_beast")))
    sim.tick(40)
    sim.check(len(sim.by_type("orbis:trork_scout")) == 6 and len(sim.by_type("orbis:wild_beast")) == 6, "caps hold over time")

    print("  caps done; now: restock cap, shop goods + Grove Guide + before-start guards")
    sim2 = Sim()
    q = sim2.mk_player("Shopper", [0.0, 64.0, 0.0])
    sim2.tick(1)   # the tick function creates the o_on / o_seen scores for a new player
    sim2.clear_log()
    sim2.run_fn("grove/npc/scout", q)
    sim2.check(any("Begin Adventure" in m for m in sim2.msgs()), "scout before start offers Begin Adventure")
    sim2.run_fn("grove/npc/scout_accept", q)
    sim2.check(P(q, "o_hunt") in (None, 0), "scout_accept does nothing before start")
    sim2.run_fn("grove/npc/scout_turnin", q)
    sim2.check(any("Start the adventure first" in m for m in sim2.msgs()), "scout_turnin before start asks to start")
    sim2.clear_log()
    sim2.run_fn("grove/start", q)
    sim2.run_fn("grove/npc/shop", q)
    for label in ("Groveborn Blade - 120 coins", "Grove Stew - 20 coins", "Swiftroot Bite - 15 coins",
                  "Campfire Kit - 25 coins", "Grove Guide - free"):
        sim2.check(any(label in m for m in sim2.msgs()), "shop lists %s" % label)
    sim2.clear_log()
    q["scores"]["o_coins"] = 400
    sim2.run_fn("grove/shop/buy_groveblade", q)
    sim2.check(P(q, "o_coins") == 280 and q["mainhand"] == ("iron_sword", 1, 0), "groveborn blade: 120 coins, iron_sword (got %s %s)" % (P(q, "o_coins"), q["mainhand"]))
    sim2.check(q["ench"].get("unbreaking") == 3 and q["ench"].get("sharpness") == 1, "groveborn blade enchants (got %s)" % q["ench"])
    sim2.run_fn("grove/shop/buy_stew", q)
    sim2.check(P(q, "o_coins") == 260 and q["inv"].get("mushroom_stew") == 1, "grove stew: 20 coins + mushroom_stew (got %s %s)" % (P(q, "o_coins"), q["inv"].get("mushroom_stew")))
    sim2.check(q["effects"].get("instant_health") == 1 and q["effects"].get("regeneration") == 0, "grove stew effects (got %s)" % q["effects"])
    sim2.run_fn("grove/shop/buy_swiftroot", q)
    sim2.check(P(q, "o_coins") == 245 and q["inv"].get("cookie") == 2 and q["effects"].get("speed") == 1, "swiftroot: 15 coins, cookie x2, speed II (got %s %s %s)" % (P(q, "o_coins"), q["inv"].get("cookie"), q["effects"].get("speed")))
    sim2.run_fn("grove/shop/buy_campfire", q)
    sim2.check(P(q, "o_coins") == 220 and q["inv"].get("campfire") == 1 and q["inv"].get("cooked_beef") == 2, "campfire kit: 25 coins, campfire + beef x2 (got %s %s %s)" % (P(q, "o_coins"), q["inv"].get("campfire"), q["inv"].get("cooked_beef")))
    sim2.run_fn("grove/shop/buy_guide", q)
    sim2.check(q["inv"].get("book") == 2, "free guide spare -> book x2 (got %s)" % q["inv"].get("book"))
    sim2.clear_log()
    q["scores"]["o_coins"] = 100
    sim2.run_fn("grove/shop/buy_groveblade", q)
    sim2.check(P(q, "o_coins") == 100 and q["mainhand"] == ("iron_sword", 1, 0), "groveborn blade refused at 100 coins")
    sim2.check(any("Not enough coins" in m for m in sim2.msgs()[-1:]), "not-enough-coins message for groveborn blade")
    sim2.clear_log()
    q["scores"]["o_coins"] = 10
    for fn in ("grove/shop/buy_stew", "grove/shop/buy_swiftroot", "grove/shop/buy_campfire"):
        sim2.run_fn(fn, q)
        sim2.check(P(q, "o_coins") == 10, "%s refused at 10 coins" % fn)
    sim2.check(sum(1 for m in sim2.msgs() if "Not enough coins" in m) == 3, "3 not-enough-coins messages")
    sim2.run_fn("grove/guide", q)
    sim2.check(any("Controls:" in m for m in sim2.msgs()) and any("Where to go" in m for m in sim2.msgs())
              and any("Grove Guide" in m for m in sim2.msgs()), "guide text covers controls, zones and Grove Guide")
    sim2.clear_log()
    # Restock respects the Grove Core caps (counts come from the slow block)
    for e in list(sim2.by_type("orbis:trork_scout")) + list(sim2.by_type("orbis:trork_brute")):
        sim2.entities.remove(e)
    for i in range(5):
        sim2.mk_entity("orbis:trork_scout", (-20.0 - i, 101.0, 0.0))
    for i in range(2):
        sim2.mk_entity("orbis:trork_brute", (-25.0 - i, 101.0, 0.0))
    sim2.tick(8)
    sim2.run_fn("grove/restock", q)
    sim2.check(len(sim2.by_type("orbis:trork_scout")) == 5 and len(sim2.by_type("orbis:trork_brute")) == 3,
               "restock gate: no scouts added at 5, brute tops up 2 -> 3 (got %d/%d)" % (len(sim2.by_type("orbis:trork_scout")), len(sim2.by_type("orbis:trork_brute"))))
    for e in list(sim2.by_type("orbis:trork_scout")) + list(sim2.by_type("orbis:trork_brute")):
        sim2.entities.remove(e)
    sim2.tick(8)
    sim2.run_fn("grove/restock", q)
    sim2.check(len(sim2.by_type("orbis:trork_scout")) == 2 and len(sim2.by_type("orbis:trork_brute")) == 1,
               "restock works again when the grove is empty (got %d/%d)" % (len(sim2.by_type("orbis:trork_scout")), len(sim2.by_type("orbis:trork_brute"))))
    print("  camp life scenario done")
    return sim
