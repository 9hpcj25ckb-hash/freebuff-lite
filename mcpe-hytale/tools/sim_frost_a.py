"""Orbis Grove v1.3 - headless sim scenarios: Borea (zone 3), sleep gates, Yrsa chain,
Skadi trader, Snow Strider barter, Frost Rend, Sunken Hall 5-room dungeon.

Imported by sim_orbis.py (dev test harness, not part of the addon).
"""
from sim_core import Sim, P


def slow(sim, n=1):
    """Tick exactly n slow ticks (the tick that wraps the Grove Core o_slow clock back to 4)."""
    done = 0
    for _ in range(400 * n):
        sim.tick(1)
        core = sim.by_type("orbis:core")[0]
        if P(core, "o_slow") == 4:
            done += 1
            if done >= n:
                return


def _hall_scouts(sim):
    return [e for e in sim.by_type("orbis:trork_scout") if 31 <= e["pos"][0] <= 47 and abs(e["pos"][2]) <= 14]


def _bt(sim, tag):
    return [e for e in sim.entities if tag in e["tags"]]


def _kill_tag(sim, tag):
    for e in _bt(sim, tag):
        if e["etype"] != "player":
            sim.entities.remove(e)


def _hud(sim):
    return [m for m in sim.msgs() if "[HUD actionbar]" in m or "§8[§bFrostvault§8]" in m or "§8[§bBorea§8]" in m]


def open_dungeon_door(sim, p, kill_key_pack=True, kill_waves=True):
    """Drive the dungeon from inside the hall to the open arena door (and optionally through the 3 waves to Varthen)."""
    core = sim.by_type("orbis:core")[0]
    sim.tick(5)  # gates -> o_dg=1, dungeon activation (room packs)
    if kill_key_pack:
        _kill_tag(sim, "orbis_dkey")
        sim.tick(5)  # key drop -> o_fkey=1
    p["pos"] = [28.0, 101.0, 0.0]
    sim.run_fn("grove/dungeon/door", p)
    if not kill_waves:
        return core
    for wave in (1, 2, 3):
        sim.tick(5)  # spawn next wave
        _kill_tag(sim, "orbis_dadd")
        sim.tick(5)  # clear check -> next wave / boss wake
    return core


def scenario_frost_travel_gates():
    print("== scenario: zone-3 travel, o_z3 sleep gate, zone independence, old-world update ==")
    sim = Sim()
    p = sim.mk_player("Nirab", [0.0, 64.0, 0.0])
    sim.tick(1)
    sim.check(any("Borea" in m for m in sim.msgs() if "ORBIS GROVE" in m), "first-join welcome mentions Borea")
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.clear_log()
    sim.tick(8)
    sim.check(P(p, "o_z2") == 0 and P(p, "o_z3") == 0 and P(p, "o_dg") == 0, "gates: player at camp is in no zone (got %s/%s/%s)" % (P(p, "o_z2"), P(p, "o_z3"), P(p, "o_dg")))
    sim.check(P(core, "o_zp") == 0 and P(core, "o_z3p") == 0 and P(core, "o_dgp") == 0, "gates: core zone flags 0 at camp")
    sim.check(sim.fn_calls.get("grove/sands/tick", 0) == 0 and sim.fn_calls.get("grove/borea/tick", 0) == 0 and sim.fn_calls.get("grove/dungeon/tick", 0) == 0, "camp: zero zone ticks ran (sands %s borea %s dungeon %s)" % (sim.fn_calls.get("grove/sands/tick", 0), sim.fn_calls.get("grove/borea/tick", 0), sim.fn_calls.get("grove/dungeon/tick", 0)))
    sim.check(len(_bt(sim, "orbis_dg")) == 0 and len(_bt(sim, "orbis_dadd")) == 0, "camp: no dungeon mobs spawned")
    sim.clear_log()

    sim.run_fn("grove/npc/wayfinder", p)
    sim.check(any("Travel: Borea" in m for m in sim.msgs()) and any("Travel: Howling Sands" in m for m in sim.msgs()), "wayfinder offers both Howling Sands and Borea")
    sim.clear_log()
    sim.run_fn("grove/travel/borea", p)
    sim.check(p["pos"] == [0.0, 101.0, -36.0], "travel/borea teleports to Borea gate (got %s)" % p["pos"])
    sim.check(P(p, "o_z3") == 1 and P(p, "o_z2") == 0, "travel/borea: o_z3=1 o_z2=0")
    sim.check(any("[title] §bBorea" in m for m in sim.msgs()), "travel/borea title shown")
    sim.check(P(p, "o_z3q") == 0 and P(p, "o_fm") == 0 and P(p, "o_fkey") == 0, "travel/borea creates missing zone-3 scores as 0")
    sim.clear_log()
    sb, sf, sd = sim.fn_calls.get("grove/sands/tick", 0), sim.fn_calls.get("grove/borea/tick", 0), sim.fn_calls.get("grove/dungeon/tick", 0)
    sim.tick(20)
    sim.check(P(core, "o_z3p") == 1 and P(core, "o_zp") == 0 and P(core, "o_dgp") == 0, "Borea occupied: o_z3p=1, o_zp=0, o_dgp=0 (got %s/%s/%s)" % (P(core, "o_z3p"), P(core, "o_zp"), P(core, "o_dgp")))
    sim.check(sim.fn_calls.get("grove/borea/tick", 0) > sf, "Borea occupied: grove/borea/tick ran")
    sim.check(sim.fn_calls.get("grove/sands/tick", 0) == sb, "Borea occupied: grove/sands/tick did NOT run (o_z3 does not wake zone 2)")
    sim.check(sim.fn_calls.get("grove/dungeon/tick", 0) == sd, "Borea occupied: grove/dungeon/tick did NOT run")
    sim.check(P(core, "o_zfl") == 5 and P(core, "o_ziw") == 2 and P(core, "o_zss") == 2, "Borea counts: 5 leapers / 2 wardens / 2 striders (got %s/%s/%s)" % (P(core, "o_zfl"), P(core, "o_ziw"), P(core, "o_zss")))

    # Zone 2 travel still works and does not wake zone 3
    sim.clear_log()
    sim.run_fn("grove/travel/sands", p)
    sim.check(p["pos"] == [66.0, 101.0, 0.0] and P(p, "o_z2") == 1 and P(p, "o_z3") == 0, "travel/sands still works (pos %s, z2 %s z3 %s)" % (p["pos"], P(p, "o_z2"), P(p, "o_z3")))
    sim.clear_log()
    sb, sf = sim.fn_calls.get("grove/sands/tick", 0), sim.fn_calls.get("grove/borea/tick", 0)
    sim.tick(20)
    sim.check(P(core, "o_zp") == 1 and P(core, "o_z3p") == 0, "Howling Sands occupied: o_zp=1, o_z3p=0")
    sim.check(sim.fn_calls.get("grove/sands/tick", 0) > sb, "Howling Sands occupied: grove/sands/tick ran")
    sim.check(sim.fn_calls.get("grove/borea/tick", 0) == sf, "Howling Sands occupied: grove/borea/tick did NOT run (o_z2 does not wake zone 3)")

    # Dungeon gate
    p["pos"] = [24.0, 101.0, 0.0]
    sim.clear_log()
    sd = sim.fn_calls.get("grove/dungeon/tick", 0)
    sim.tick(5)
    sim.check(P(p, "o_dg") == 1 and P(core, "o_dgp") == 1 and P(core, "o_z3p") == 0, "hall occupied: o_dg=1, o_dgp=1, o_z3p=0")
    sim.check(sim.fn_calls.get("grove/dungeon/tick", 0) > sd, "hall occupied: grove/dungeon/tick ran")
    sim.check(len(_bt(sim, "orbis_dg")) == 9, "dungeon activation: 9 room-pack mobs tagged orbis_dg (got %d)" % len(_bt(sim, "orbis_dg")))
    sim.check(len(_bt(sim, "orbis_dp1")) == 3 and len(_bt(sim, "orbis_dp2")) == 3 and len(_bt(sim, "orbis_dkey")) == 3, "packs tagged dp1/dp2/dkey = 3 each (got %d/%d/%d)" % (len(_bt(sim, "orbis_dp1")), len(_bt(sim, "orbis_dp2")), len(_bt(sim, "orbis_dkey"))))

    # Return shortcut clears all zone flags
    sim.run_fn("grove/travel/camp", p)
    sim.check(p["pos"] == [0.0, 101.0, 7.0] and P(p, "o_z3") == 0 and P(p, "o_dg") == 0, "travel/camp returns and clears o_z3/o_dg")
    sim.tick(5)
    sim.check(P(core, "o_dgp") == 0 and len(_bt(sim, "orbis_dg")) == 0, "leaving the hall: o_dgp=0 and dungeon mobs cleared (%d left)" % len(_bt(sim, "orbis_dg")))
    sim.check(P(core, "o_dgact") == 0, "leaving the hall: dungeon re-armed (o_dgact=0)")

    # Rescue line: far away, not in a zone -> back to camp
    p["pos"] = [300.0, 101.0, 300.0]
    sim.tick(2)
    sim.check(p["pos"] == [0.0, 101.0, 7.0], "rescue teleports a far player outside any zone back to camp (got %s)" % p["pos"])
    # rescue must not pull a Borea player
    sim.run_fn("grove/travel/borea", p)
    p["pos"] = [0.0, 101.0, -70.0]
    sim.tick(2)
    sim.check(p["pos"] == [0.0, 101.0, -70.0], "rescue skips Borea players (got %s)" % p["pos"])

    # Existing v1.2 world: /function grove/start keeps all old progress, adds new scores as 0
    sim2 = Sim()
    q = sim2.mk_player("Veteran", [0.0, 64.0, 0.0])
    sim2.tick(1)
    sim2.run_fn("grove/start", q)
    q["scores"].update({"o_quest": 6, "o_coins": 321, "o_tokens": 7, "o_combat": 4, "o_cxp": 1,
                        "o_zq": 5, "o_zsh": 3, "o_z2": 0, "o_ws": 1, "o_shards": 5, "o_hunt": 0})
    q["tags"].add("orbis_skill_slam")
    sim2.run_fn("grove/start", q)
    sim2.check(P(q, "o_quest") == 6 and P(q, "o_coins") == 321 and P(q, "o_tokens") == 7 and P(q, "o_combat") == 4 and P(q, "o_cxp") == 1, "old world: quest/coins/tokens/levels kept after /function grove/start")
    sim2.check(P(q, "o_zq") == 5 and P(q, "o_zsh") == 3 and P(q, "o_ws") == 1 and P(q, "o_shards") == 5, "old world: zone-2 and zone-1 progress kept")
    sim2.check("orbis_skill_slam" in q["tags"], "old world: unlocked skills kept")
    for obj in ("o_z3q", "o_fm", "o_fkey", "o_z3", "o_wh", "o_dg", "o_dfc", "o_dc1", "o_dc2"):
        sim2.check(P(q, obj) == 0, "old world: new score %s created as 0 (got %s)" % (obj, P(q, obj)))
    core2 = sim2.by_type("orbis:core")[0]
    sim2.check(P(core2, "o_dgp") == 0 and P(core2, "o_z3p") == 0 and P(core2, "o_door") == 0 and P(core2, "o_dwv") == 0, "old world: new core state initialised")
    sim2.check(len(sim2.by_type("orbis:frostsage_yrsa")) == 1 and len(sim2.by_type("orbis:frost_trader")) == 1 and len(sim2.by_type("orbis:frost_leaper")) == 5 and len(sim2.by_type("orbis:ice_warden")) == 2 and len(sim2.by_type("orbis:snow_strider")) == 2, "old world: Borea NPCs and mobs built")
    sim2.check(len(sim2.by_type("orbis:sand_skitter")) == 5 and len(sim2.by_type("orbis:trork_scout")) == 5, "old world: zone-1/2 populations rebuilt")


def scenario_frost_yrsa_chain():
    print("== scenario: Yrsa 3-step chain (leapers -> 8 Frost Motes -> Frost Key), anti-farm ==")
    sim = Sim()
    p = sim.mk_player("Nirab", [0.0, 64.0, 0.0])
    sim.tick(1)
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.run_fn("grove/travel/borea", p)
    p["pos"] = [-4.0, 101.0, -38.0]
    sim.tick(5)
    sim.clear_log()

    sim.run_fn("grove/borea/npc/yrsa", p)
    sim.check(any("Accept: Clear the Frost Highlands" in m for m in sim.msgs()), "Yrsa offers step-1 accept")
    sim.clear_log()
    sim.run_fn("grove/borea/npc/yrsa_accept", p)
    sim.check(P(p, "o_z3q") == 1, "accept -> o_z3q 1")
    sim.check(any("Quest accepted" in m for m in sim.msgs()), "accept message shown")
    sim.clear_log()
    sim.run_fn("grove/borea/npc/yrsa_step1", p)
    sim.check(P(p, "o_z3q") == 1 and P(p, "o_coins") == 20, "step 1 refused while 5 leapers live (coins still 20)")
    sim.clear_log()
    sim.run_fn("grove/borea/npc/yrsa_accept", p)
    sim.check(any("already carry" in m for m in sim.msgs()), "second accept refused")
    sim.clear_log()

    # HUD step 1 in Borea
    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "Borea" in hud[-1] and "5 Frost Leapers" in hud[-1], "zone-3 HUD step 1: %r" % (hud[-1] if hud else None))
    sim.clear_log()

    for _ in range(5):
        sim.kill_one("orbis:frost_leaper")
    sim.tick(5)
    sim.check(P(core, "o_zfl") == 0, "all 5 Frost Leapers dead -> o_zfl 0 (got %s)" % P(core, "o_zfl"))
    sim.run_fn("grove/borea/npc/yrsa", p)
    sim.check(any("Turn in: 45 coins" in m for m in sim.msgs()), "Yrsa offers step-1 turn-in")
    sim.clear_log()
    sim.run_fn("grove/borea/npc/yrsa_step1", p)
    sim.check(P(p, "o_z3q") == 2 and P(p, "o_coins") == 65 and P(p, "o_cxp") == 3, "step 1 turn-in: o_z3q 2, +45 coins, +3 cxp (got %s/%s/%s)" % (P(p, "o_z3q"), P(p, "o_coins"), P(p, "o_cxp")))
    sim.check(P(p, "o_fm") == 0, "no Frost Motes yet")
    sim.clear_log()
    sim.run_fn("grove/borea/npc/yrsa_step1", p)
    sim.check(P(p, "o_coins") == 65 and any("already done" in m for m in sim.msgs()), "step-1 turn-in cannot repeat (coins still 65)")

    # Step 2: Frost Motes from leapers; Yrsa calls 3 more when 2 or fewer remain
    sim.clear_log()
    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "Frost Motes" in hud[-1] and "0§f/8" in hud[-1].replace("§7", "§f"), "zone-3 HUD step 2 shows 0/8: %r" % (hud[-1] if hud else None))
    sim.run_fn("grove/borea/npc/yrsa_step2", p)
    sim.check(P(p, "o_fkey") == 0 and any("Not yet" in m for m in sim.msgs()), "step-2 turn-in refused at 0 motes")
    sim.clear_log()
    sim.run_fn("grove/borea/npc/yrsa_leapers", p)
    sim.check(len(_bt(sim, "x")) == 0, "sanity: tag helper")
    sim.check(len(sim.by_type("orbis:frost_leaper")) == 3, "Yrsa calls 3 leapers when 2 or fewer remain (got %d)" % len(sim.by_type("orbis:frost_leaper")))
    sim.tick(5)
    sim.check(P(core, "o_zfl") == 3, "called leapers counted (got %s)" % P(core, "o_zfl"))
    sim.run_fn("grove/borea/npc/yrsa_leapers", p)
    sim.check(len(sim.by_type("orbis:frost_leaper")) == 3, "Yrsa refuses to call more while 3+ leapers live")
    sim.clear_log()
    for _ in range(3):
        sim.kill_one("orbis:frost_leaper")
    sim.tick(5)
    sim.check(P(p, "o_fm") == 3, "3 leapers killed on step 2 -> 3 Frost Motes (got %s)" % P(p, "o_fm"))
    sim.run_fn("grove/borea/npc/yrsa_leapers", p)
    sim.check(len(sim.by_type("orbis:frost_leaper")) == 3, "Yrsa calls 3 more at o_zfl 0")
    sim.tick(5)
    for _ in range(3):
        sim.kill_one("orbis:frost_leaper")
    sim.tick(5)
    sim.check(P(p, "o_fm") == 6, "6 Frost Motes after 6 leapers (got %s)" % P(p, "o_fm"))
    sim.run_fn("grove/borea/npc/yrsa_leapers", p)
    sim.tick(5)
    for _ in range(3):
        sim.kill_one("orbis:frost_leaper")
    sim.tick(5)
    sim.check(P(p, "o_fm") == 9, "9 Frost Motes after 9 leapers (got %s)" % P(p, "o_fm"))
    sim.clear_log()

    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "9§f/8" in hud[-1].replace("§7", "§f"), "zone-3 HUD step 2 shows 9/8: %r" % (hud[-1] if hud else None))
    sim.run_fn("grove/borea/npc/yrsa_step2", p)
    sim.check(P(p, "o_z3q") == 3, "step-2 turn-in -> o_z3q 3")
    sim.check(P(p, "o_fkey") == 1 and p["inv"].get("iron_nugget") == 1, "Frost Key granted (o_fkey 1 + iron_nugget item)")
    sim.check(P(p, "o_fm") == 1, "8 Frost Motes spent (9 -> 1, got %s)" % P(p, "o_fm"))
    sim.check(P(p, "o_coins") == 135 and P(p, "o_cxp") == 7, "step-2 reward: 65+70=135 coins, 3+4=7 cxp (got %s/%s)" % (P(p, "o_coins"), P(p, "o_cxp")))
    sim.check(any("Frost Key" in m for m in sim.msgs()), "Frost Key message shown")
    sim.clear_log()
    # Anti-farm: repeat every turn-in, restart the world, try again
    sim.run_fn("grove/borea/npc/yrsa_step2", p)
    sim.run_fn("grove/borea/npc/yrsa_step1", p)
    sim.run_fn("grove/borea/npc/yrsa_accept", p)
    sim.run_fn("grove/borea/npc/yrsa_leapers", p)
    sim.check(P(p, "o_coins") == 135 and P(p, "o_fm") == 1 and P(p, "o_z3q") == 3, "turn-ins not farmable by clicking again (coins %s, motes %s)" % (P(p, "o_coins"), P(p, "o_fm")))
    sim.tick(5)
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_z3q") == 3 and P(p, "o_fkey") == 1 and P(p, "o_fm") == 1 and P(p, "o_coins") == 135, "restart (/function grove/start) keeps Yrsa chain state (got %s/%s/%s/%s)" % (P(p, "o_z3q"), P(p, "o_fkey"), P(p, "o_fm"), P(p, "o_coins")))
    sim.run_fn("grove/travel/borea", p)
    sim.tick(5)
    sim.run_fn("grove/borea/npc/yrsa_step2", p)
    sim.run_fn("grove/borea/npc/yrsa_step1", p)
    sim.check(P(p, "o_coins") == 135 and P(p, "o_z3q") == 3 and P(p, "o_fm") == 1, "turn-ins still refused after restart (coins %s)" % P(p, "o_coins"))
    sim.clear_log()
    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "Frost Key forged" in hud[-1], "zone-3 HUD step 3: %r" % (hud[-1] if hud else None))
    sim.run_fn("grove/borea/npc/yrsa", p)
    sim.check(any("You hold the" in m and "Frost Key" in m for m in sim.msgs()), "Yrsa step-3 dialog mentions the Frost Key and Sunken Hall")


def scenario_frost_borea_mobs():
    print("== scenario: Borea mob caps/culls, Ice Warden shield, Snow Strider barter, Frost Rend ==")
    sim = Sim()
    p = sim.mk_player("Nirab", [0.0, 64.0, 0.0])
    sim.tick(1)
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.run_fn("grove/travel/borea", p)
    p["pos"] = [0.0, 101.0, -40.0]
    sim.tick(5)
    sim.check(P(core, "o_zfl") == 5 and P(core, "o_ziw") == 2 and P(core, "o_zss") == 2, "fresh Borea counts 5/2/2")
    ws = sim.by_type("orbis:ice_warden")
    sim.check(all(w["effects"].get("resistance") == 2 for w in ws), "Ice Wardens get Resistance III shield each Borea tick: %s" % [w["effects"] for w in ws])

    # Caps and culls: 6 leapers / 4 wardens / 4 striders
    for i in range(6):
        sim.mk_entity("orbis:frost_leaper", (0.0, 101.0, -60.0 - i))
    for i in range(4):
        sim.mk_entity("orbis:ice_warden", (8.0, 101.0, -60.0 - i))
    for i in range(4):
        sim.mk_entity("orbis:snow_strider", (-8.0, 101.0, -60.0 - i))
    sim.tick(5)
    sim.check(P(core, "o_zfl") <= 10, "leaper count sane after first cull (got %s)" % P(core, "o_zfl"))
    for _ in range(14):
        sim.tick(5)
    sim.check(len(sim.by_type("orbis:frost_leaper")) <= 6, "leaper cap 6 enforced (got %d)" % len(sim.by_type("orbis:frost_leaper")))
    sim.check(len(sim.by_type("orbis:ice_warden")) <= 4, "warden cap 4 enforced (got %d)" % len(sim.by_type("orbis:ice_warden")))
    sim.check(len(sim.by_type("orbis:snow_strider")) <= 4, "strider cap 4 enforced (got %d)" % len(sim.by_type("orbis:snow_strider")))
    sim.check(P(core, "o_zfl") == len(sim.by_type("orbis:frost_leaper")) and P(core, "o_ziw") == len(sim.by_type("orbis:ice_warden")) and P(core, "o_zss") == len(sim.by_type("orbis:snow_strider")), "core counts match live Borea mobs (%s/%s/%s)" % (P(core, "o_zfl"), P(core, "o_ziw"), P(core, "o_zss")))

    # Snow Strider barter: 3 Frost Motes -> 40 coins, only within 6 blocks of a strider
    p["scores"]["o_fm"] = 3
    p["scores"]["o_coins"] = 100
    p["pos"] = [0.0, 101.0, -40.0]
    sim.clear_log()
    sim.run_fn("grove/borea/trade", p)
    sim.check(any("No Snow Strider nearby" in m for m in sim.msgs()), "strider trade: none nearby message")
    sim.clear_log()
    sim.run_fn("grove/borea/trade/motes", p)
    sim.check(P(p, "o_coins") == 100 and P(p, "o_fm") == 3, "strider barter refused far from a strider")
    st = sim.by_type("orbis:snow_strider")[0]
    p["pos"] = [st["pos"][0] + 1.0, 101.0, st["pos"][2]]
    sim.clear_log()
    sim.run_fn("grove/borea/trade", p)
    sim.check(any("3 Frost Motes" in m and "40 coins" in m for m in sim.msgs()), "strider trade offer shown within 6 blocks")
    sim.check("orbis_strider_near" not in p["tags"], "strider proximity tag cleaned up")
    sim.clear_log()
    sim.run_fn("grove/borea/trade/motes", p)
    sim.check(P(p, "o_coins") == 140 and P(p, "o_fm") == 0, "strider barter: -3 motes, +40 coins (got %s/%s)" % (P(p, "o_fm"), P(p, "o_coins")))
    sim.check("orbis_strider_near" not in p["tags"], "barter proximity tag cleaned up")
    sim.clear_log()
    sim.run_fn("grove/borea/trade/motes", p)
    sim.check(P(p, "o_coins") == 140 and any("Three Frost Motes" in m for m in sim.msgs()), "strider barter refused at 0 motes")

    # Frost Rend: locked without Rimecleaver; shatters an Ice Warden shield and deals Instant Damage II
    sim.clear_log()
    sim.run_fn("grove/skills/rend", p)
    sim.check(any("not learned Frost Rend" in m for m in sim.msgs()), "Frost Rend locked without the Rimecleaver")
    p["tags"].add("orbis_skill_rend")
    w = sim.by_type("orbis:ice_warden")[0]
    p["pos"] = [w["pos"][0] + 2.0, 101.0, w["pos"][2]]
    hp0 = w["hp"]
    sim.clear_log()
    sim.run_fn("grove/skills/rend", p)
    sim.check(w["hp"] == hp0 - 12, "Frost Rend deals Instant Damage II = 12 to the warden (hp %s -> %s)" % (hp0, w["hp"]))
    sim.check("orbis_shbroken" in w["tags"], "Frost Rend shatters the warden shield (tag orbis_shbroken)")
    sim.check(P(p, "o_cdrend") == 200, "Frost Rend cooldown 200 ticks")
    sim.check(any("Frost Rend!" in m for m in sim.msgs()), "Frost Rend cast message")
    sim.clear_log()
    sim.run_fn("grove/skills/rend", p)
    sim.check(any("still recharging" in m for m in sim.msgs()) and w["hp"] == hp0 - 12, "Frost Rend cooldown blocks reuse")
    # Shield refreshed only while unbroken: next Borea tick skips the shattered warden
    w["effects"].pop("resistance", None)
    sim.tick(5)
    sim.check("resistance" not in w["effects"], "shattered warden gets no new shield (tag orbis_shbroken respected)")
    other = [x for x in sim.by_type("orbis:ice_warden") if x is not w]
    sim.check(all(x["effects"].get("resistance") == 2 for x in other), "unbroken wardens still get Resistance III")
    sim.tick(200)
    p["pos"] = [w["pos"][0] + 2.0, 101.0, w["pos"][2]]
    sim.run_fn("grove/skills/rend", p)
    sim.check(w["hp"] == hp0 - 24, "Frost Rend works again after 10 s cooldown (hp %s)" % w["hp"])
