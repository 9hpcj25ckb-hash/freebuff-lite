"""Orbis Grove - headless sim scenario: re-arm boss, reset, multi-player, no-start world.

Imported by sim_orbis.py (dev test harness, not part of the addon).
"""
from sim_core import Sim, P


def scenario_rearm_and_reset():
    print("== scenario: re-arm boss after /start, reset, multi-player, no-start world ==")
    sim = Sim()
    a = sim.mk_player("A", [0.0, 64.0, 0.0])
    b = sim.mk_player("B", [5.0, 64.0, 0.0])
    sim.tick(2)
    sim.check(sum(1 for n, m in sim.log if n == "A" and "ORBIS GROVE" in m) == 1, "A got welcome")
    sim.check(sum(1 for n, m in sim.log if n == "B" and "ORBIS GROVE" in m) == 1, "B got welcome")
    sim.run_fn("grove/start", a)
    sim.run_fn("grove/start", b)
    sim.check(P(a, "o_coins") == 20 and P(b, "o_coins") == 20, "both players new kit 20 coins")
    sim.check(len(sim.by_type("orbis:core")) == 1 and len(sim.by_type("orbis:trork_scout")) == 5, "single core and 5 scouts after two starts")
    sim.check(len(sim.by_type("orbis:elder")) == 1, "single elder after two starts")
    sim.run_fn("grove/npc/elder_accept", a)
    sim.run_fn("grove/npc/elder_accept", b)
    for _ in range(5):
        sim.kill_one("orbis:trork_scout")
    sim.tick(6)
    sim.check(P(a, "o_quest") == 3 and P(b, "o_quest") == 3, "both advanced to q3")
    sim.check(P(a, "o_shards") == 5 and P(b, "o_shards") == 5, "both credited 5 shards")
    sim.check(P(a, "o_coins") == 50 and P(b, "o_coins") == 50, "both got +30 coins")
    for _ in range(2):
        sim.kill_one("orbis:trork_brute")
    sim.tick(6)
    sim.check(P(a, "o_quest") == 4 and P(b, "o_quest") == 4, "both q4")
    a["pos"] = [25.0, 101.0, 0.0]
    sim.tick(1)
    sim.check(P(a, "o_quest") == 5 and sim.world["boss_summoned"] == 1, "A triggered boss once")
    b["pos"] = [26.0, 101.0, 0.0]
    sim.tick(2)
    sim.check(P(b, "o_quest") == 5 and sim.world["boss_summoned"] == 1, "B joins quest 5 without resummoning boss")
    sim.entities.remove(sim.by_type("orbis:varthen")[0])
    sim.tick(6)
    sim.check(P(a, "o_quest") == 6 and P(b, "o_quest") == 6, "both q6 after boss dies")
    sim.check(P(a, "o_tokens") == 5 and P(b, "o_tokens") == 5, "both got tokens 5")

    sim2 = Sim()
    p = sim2.mk_player("Solo", [0.0, 64.0, 0.0])
    sim2.run_fn("grove/start", p)
    sim2.run_fn("grove/npc/elder_accept", p)
    for _ in range(5):
        sim2.kill_one("orbis:trork_scout")
    sim2.tick(6)
    for _ in range(2):
        sim2.kill_one("orbis:trork_brute")
    sim2.tick(6)
    sim2.check(P(p, "o_quest") == 4, "solo q4")
    p["pos"] = [25.0, 101.0, 0.0]
    sim2.tick(1)
    sim2.check(P(p, "o_quest") == 5 and sim2.world["gate_open"] and len(sim2.by_type("orbis:varthen")) == 1, "solo q5 boss up")
    sim2.run_fn("grove/start", p)
    sim2.check(P(p, "o_quest") == 5 and P(p, "o_coins") == 80 and P(p, "o_tokens") == 2, "progress kept after restart at q5")
    sim2.check(not sim2.world["gate_open"] and len(sim2.by_type("orbis:varthen")) == 0, "restart reseals gate, boss gone")
    p["pos"] = [25.0, 101.0, 0.0]
    sim2.tick(1)
    sim2.check(sim2.world["gate_open"] and len(sim2.by_type("orbis:varthen")) == 1, "re-entering hall re-arms boss after restart")
    sim2.tick(5)
    sim2.check(len(sim2.by_type("orbis:varthen")) == 1, "boss not duplicated while active")
    sim2.run_fn("grove/reset", p)
    sim2.check(P(p, "o_on") == 0 and P(p, "o_quest") == 0 and not p["tags"], "reset clears on/quest/tags (tags now %s)" % sorted(p["tags"]))
    sim2.clear_log()
    sim2.tick(3)
    sim2.check(not any("ORBIS GROVE" in m for m in sim2.msgs()), "reset player gets no second welcome")
    sim2.run_fn("grove/start", p)
    sim2.check(P(p, "o_quest") == 1 and P(p, "o_coins") == 20 and "orbis_skill_slash" in p["tags"], "restart after reset gives fresh start")

    sim3 = Sim()
    q = sim3.mk_player("New", [0.0, 64.0, 0.0])
    sim3.tick(1)
    sim3.run_fn("grove/skills/slash", q)
    sim3.check(any("Start the adventure first" in m for m in sim3.msgs()), "skill before start asks to start")
    sim3.run_fn("grove/npc/elder", q)
    sim3.check(any("Begin Adventure" in m for m in sim3.msgs()), "elder before start offers Begin Adventure")
    sim3.run_fn("grove/shop/buy_blade", q)
    sim3.check(any("Start the adventure first" in m for m in sim3.msgs()), "shop before start asks to start")
    sim3.run_fn("grove/npc/elder_accept", q)
    sim3.check(P(q, "o_quest") in (None, 0), "elder_accept does nothing before start")

    sim4 = Sim()
    sim4.tick(5)
    sim4.check(sim5 := (sim4.errors == []), "no-start tick has no errors: %s" % sim4.errors[:3])
    m = sim4.mk_player("M", [0.0, 64.0, 0.0])
    sim4.run_fn("grove/menu", m)
    for _ in range(5):
        sim4.tick(1)
    sim4.run_fn("grove/start", m)
    sim4.tick(3)
    sim4.check(P(m, "o_quest") == 1 and len(sim4.by_type("orbis:trork_scout")) == 5, "world that ran tick before start still starts cleanly")
    print("  scenarios done")
    return sim
