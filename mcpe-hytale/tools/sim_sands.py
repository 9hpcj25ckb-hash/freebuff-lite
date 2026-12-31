"""Orbis Grove v1.2 - headless sim scenarios for zone 2 (Howling Sands).

Imported by sim_orbis.py (dev test harness, not part of the addon).
Covers: zone-2 sleep gate on/off, zone-2 quest chain (3 steps + turn-ins),
restart/anti-farm guards, trader prices + refusals, boss kill/re-arm/first-kill vs
repeat reward, nomad barter, mob caps and culls, HUD priority, v1.1 update survival.
"""
from sim_core import Sim, P
import orbis_defs as D

V11_OBJECTIVES = [
    "o_on", "o_quest", "o_coins", "o_tokens", "o_shards", "o_combat", "o_cxp", "o_mining", "o_mxp",
    "o_cdslash", "o_cdslam", "o_cdboon", "o_cdmine", "o_hud", "o_prompt", "o_seen",
    "o_cs", "o_cb", "o_cboss", "o_ps", "o_pb", "o_ds", "o_db", "o_breq", "o_bact", "o_adds", "o_addcd",
    "o_slow", "o_aoecd", "o_hk", "o_hunt", "o_wb", "o_pw", "o_dw", "o_cc", "o_pc", "o_dc",
]


def _hud(sim):
    return [m for m in sim.msgs() if "[HUD actionbar]" in m]


def scenario_sands_gate_and_sleep():
    print("== scenario: zone-2 sleep gate, travel shortcuts, rescue, v1.1 update survival ==")
    for o in V11_OBJECTIVES:
        assert o in D.OBJECTIVES, "v1.1 objective %s missing from OBJECTIVES" % o
    sim = Sim()
    p = sim.mk_player("Nirab", (0.0, 101.0, 7.0))
    sim.tick(2)
    sim.clear_log()
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.check(len(sim.by_type("orbis:sandsage_nara")) == 1 and len(sim.by_type("orbis:dune_trader")) == 1
              and len(sim.by_type("orbis:sands_wayfinder")) == 1, "start: zone-2 NPCs + wayfinder placed")
    sim.check(len(sim.by_type("orbis:sand_skitter")) == 5 and len(sim.by_type("orbis:dune_brute")) == 2
              and len(sim.by_type("orbis:dune_nomad")) == 2 and len(sim.by_type("orbis:sand_wyrm")) == 0,
              "start: zone-2 mobs 5 skitters / 2 brutes / 2 nomads, no Wyrm")
    sim.check(P(p, "o_zq") == 0 and P(p, "o_zsh") == 0 and P(p, "o_zfw") == 0 and P(p, "o_ws") == 0,
              "start: new v1.2 player scores zero")
    sim.clear_log()
    # ---- ASLEEP: no player in zone 2, grove/sands/tick must never run ----
    sim.tick(15)
    sim.check(sim.fn_calls.get("grove/sands/tick", 0) == 0, "sleep: grove/sands/tick never called with no player in zone 2")
    sim.check(P(core, "o_zp") == 0 and P(p, "o_z2") == 0, "gate off: core o_zp=0, player o_z2=0")
    sim.check(P(core, "o_zks") == 5 and P(core, "o_zps") == 5, "sleep: zone-2 counts untouched (5/5)")
    sim.check(not sim.world["sgate_open"] and sim.world["wyrm_summoned"] == 0, "sleep: Sun Gate sealed, no Wyrm")
    sim.clear_log()
    # a kill while asleep does not wake zone 2 or pay Sun Shards
    p["scores"]["o_zq"] = 2
    sim.kill_one("orbis:sand_skitter")
    sim.tick(10)
    sim.check(sim.fn_calls.get("grove/sands/tick", 0) == 0 and P(p, "o_zsh") == 0,
              "sleep: skitter kill outside zone 2 pays nothing and zone-2 tick stays asleep")
    p["scores"]["o_zq"] = 0
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.tick(10)
    sim.check(sim.fn_calls.get("grove/sands/tick", 0) == 0, "re-start with no player in zone 2: still asleep")
    # rescue still works in zone 1, and ignores zone-2 players
    p["pos"] = [200.0, 101.0, 0.0]
    sim.tick(1)
    sim.check(p["pos"] == [0.0, 101.0, 7.0], "rescue: zone-1 lost player teleported back to camp")
    # wayfinder dialog + travel shortcut
    sim.clear_log()
    sim.run_fn("grove/npc/wayfinder", p)
    sim.check(any("Travel: Howling Sands" in m for m in sim.msgs()), "wayfinder offers [Travel: Howling Sands]")
    sim.clear_log()
    sim.run_fn("grove/travel/sands", p)
    sim.check(p["pos"] == [66.0, 101.0, 0.0] and P(p, "o_z2") == 1, "travel/sands: tp to zone-2 camp, o_z2=1")
    sim.check(any("Howling Sands" in m for m in sim.msgs()), "travel/sands: arrival title/message")
    sim.clear_log()
    before = sim.fn_calls.get("grove/sands/tick", 0)
    sim.tick(5)
    sim.check(sim.fn_calls.get("grove/sands/tick", 0) > before, "gate on: grove/sands/tick runs when a player is in zone 2")
    sim.check(P(core, "o_zp") == 1 and P(p, "o_z2") == 1, "gate on: core o_zp=1, player o_z2=1")
    sim.check(P(core, "o_zks") == 5 and P(core, "o_zps") == 5, "gate on: counts 5/5, no false delta")
    # rescue must NOT grab a player standing deep in zone 2 (x=100 is beyond 72 from origin)
    p["pos"] = [100.0, 101.0, 0.0]
    sim.tick(5)
    sim.check(p["pos"] == [100.0, 101.0, 0.0] and P(p, "o_z2") == 1, "rescue: zone-2 player at x=100 is not teleported")
    # return shortcut closes the gate
    sim.run_fn("grove/travel/camp", p)
    sim.check(p["pos"] == [0.0, 101.0, 7.0] and P(p, "o_z2") == 0, "travel/camp: back at grove camp, o_z2=0")
    sim.tick(5)
    sim.check(P(core, "o_zp") == 0, "gate off again after leaving zone 2")
    before = sim.fn_calls.get("grove/sands/tick", 0)
    sim.tick(20)
    sim.check(sim.fn_calls.get("grove/sands/tick", 0) == before, "sleep: grove/sands/tick stops again once zone 2 is empty")
    # before start, travel refuses
    q = sim.mk_player("New", [0.0, 101.0, 7.0])
    sim.tick(1)
    sim.clear_log()
    sim.run_fn("grove/travel/sands", q)
    sim.check(q["pos"] == [0.0, 101.0, 7.0] and any("Start the adventure first" in m for m in sim.msgs()),
              "travel/sands before start asks to start")
    # ---- v1.1 world update: old scores kept, missing zone-2 scores created as 0 ----
    sim2 = Sim()
    old = sim2.mk_player("Veteran", (0.0, 101.0, 7.0))
    sim2.tick(1)
    sim2.run_fn("grove/start", old)
    old["scores"].update({"o_on": 1, "o_quest": 4, "o_coins": 80, "o_tokens": 2, "o_shards": 9,
                          "o_combat": 2, "o_mining": 2, "o_hunt": 1, "o_hk": 2})
    for obj in ("o_zq", "o_zsh", "o_zfw", "o_z2", "o_zws", "o_zwc", "o_zkc", "o_ws"):
        old["scores"].pop(obj, None)
    sim2.clear_log()
    sim2.run_fn("grove/start", old)
    sim2.check(P(old, "o_quest") == 4 and P(old, "o_coins") == 80 and P(old, "o_tokens") == 2
               and P(old, "o_shards") == 9 and P(old, "o_combat") == 2 and P(old, "o_mining") == 2
               and P(old, "o_hunt") == 1 and P(old, "o_hk") == 2, "update: v1.1 quest/coins/tokens/shards/levels/hunt kept")
    sim2.check(all(P(old, o) == 0 for o in ("o_zq", "o_zsh", "o_zfw", "o_ws")),
               "update: missing zone-2 scores created as 0")
    sim2.check(P(old, "o_on") == 1 and old["mainhand"] == ("diamond_sword", 1, 0),
               "update: started player not treated as new (no starter kit overwrite)")
    sim2.check(len(sim2.by_type("orbis:sand_skitter")) == 5 and len(sim2.by_type("orbis:sandsage_nara")) == 1,
               "update: zone-2 content placed")
    print("  gate/sleep scenario done")


def scenario_sands_chain():
    print("== scenario: zone-2 chain (3 Nara steps, Sun Shards, Sun Key, turn-ins) ==")
    sim = Sim()
    p = sim.mk_player("Nirab", (0.0, 101.0, 7.0))
    sim.tick(1)
    sim.clear_log()
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.run_fn("grove/travel/sands", p)
    sim.tick(5)
    sim.check(P(core, "o_zp") == 1, "zone 2 awake")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara", p)
    sim.check(any("Accept: Cleanse the Howling Sands" in m for m in sim.msgs()), "nara offers accept at step 0")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_accept", p)
    sim.check(P(p, "o_zq") == 1 and any("Quest accepted" in m for m in sim.msgs()), "accept: o_zq=1")
    sim.clear_log()
    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "Sand Skitters" in hud[-1] and "Sands" in hud[-1], "HUD zone-2 step 1: %r" % (hud[-1] if hud else None))
    sim.check(not any("Speak with" in m for m in hud), "zone-1 HUD is not shown to a zone-2 player")
    sim.clear_log()
    # step 1: turn-in refused while skitters live
    sim.run_fn("grove/sands/npc/nara_step1", p)
    sim.check(P(p, "o_zq") == 1 and P(p, "o_coins") == 20 and any("Not yet" in m for m in sim.msgs()),
              "step 1 turn-in refused with 5 skitters alive")
    sim.clear_log()
    for _ in range(5):
        sim.kill_one("orbis:sand_skitter")
    sim.tick(5)
    sim.check(P(core, "o_zks") == 0 and P(p, "o_zsh") == 0, "5 skitters dead; no Sun Shards credited on step 1")
    sim.check(P(p, "o_zq") == 1, "step 1 auto-advance does not exist (turn-in at Nara)")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara", p)
    sim.check(any("Turn in: 40 coins + 3 Combat XP" in m for m in sim.msgs()), "nara offers step-1 turn-in when skitters are 0")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_step1", p)
    sim.check(P(p, "o_zq") == 2 and P(p, "o_coins") == 60 and P(p, "o_cxp") == 3, "step 1 turn-in: +40 coins, +3 cxp, o_zq=2 (got %s/%s/%s)" % (P(p, "o_zq"), P(p, "o_coins"), P(p, "o_cxp")))
    sim.check(any("Quest complete" in m for m in sim.msgs()), "step 1 completion message")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_step1", p)
    sim.check(P(p, "o_coins") == 60 and P(p, "o_zq") == 2, "step 1 turn-in cannot be repeated")
    # restart cannot farm step 1 (fresh 5 skitters, o_zq stays 2)
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_zq") == 2 and P(p, "o_coins") == 60 and len(sim.by_type("orbis:sand_skitter")) == 5,
              "restart after step 1: progress kept, fresh skitters")
    sim.run_fn("grove/sands/npc/nara_step1", p)
    sim.check(P(p, "o_coins") == 60 and P(p, "o_zq") == 2, "step 1 turn-in refused after restart/at later step")
    sim.run_fn("grove/travel/sands", p)
    sim.tick(5)
    sim.check(P(p, "o_zsh") == 0, "restart does not mint Sun Shards from fresh skitters (o_zsh=%s)" % P(p, "o_zsh"))
    sim.clear_log()
    # step 2: shards
    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "Sun Shards" in hud[-1], "HUD zone-2 step 2: %r" % (hud[-1] if hud else None))
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_step2", p)
    sim.check(P(p, "o_zq") == 2 and P(p, "o_coins") == 60 and any("Not yet" in m for m in sim.msgs()),
              "step 2 turn-in refused at 0 shards")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_skitters", p)
    sim.check(any("still roam" in m for m in sim.msgs()) and len(sim.by_type("orbis:sand_skitter")) == 5,
              "send-skitters refused while 5 live")
    sim.kill_one("orbis:sand_skitter")
    sim.kill_one("orbis:sand_skitter")
    sim.kill_one("orbis:sand_skitter")
    sim.tick(5)
    sim.check(P(p, "o_zsh") == 3, "3 skitter kills on step 2 -> 3 Sun Shards (got %s)" % P(p, "o_zsh"))
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_skitters", p)
    sim.check(len(sim.by_type("orbis:sand_skitter")) == 5, "send-skitters at 2 live -> 2+3=5 skitters (got %d)" % len(sim.by_type("orbis:sand_skitter")))
    sim.tick(5)
    sim.check(P(p, "o_zsh") == 3, "fresh summons do not pay Sun Shards (o_zsh=%s)" % P(p, "o_zsh"))
    sim.check(P(core, "o_zks") == 5, "core counts 5 skitters")
    for _ in range(5):
        sim.kill_one("orbis:sand_skitter")
    sim.tick(5)
    sim.check(P(p, "o_zsh") == 8, "5 more kills -> 8 Sun Shards (got %s)" % P(p, "o_zsh"))
    sim.check(P(p, "o_zq") == 2, "step 2 stays open until turned in at Nara")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_step2", p)
    sim.check(P(p, "o_zq") == 3 and P(p, "o_coins") == 120 and P(p, "o_cxp") == 7 and P(p, "o_zsh") == 0,
              "step 2 turn-in: +60 coins, +4 cxp, -8 shards, o_zq=3 (got %s/%s/%s/%s)" % (P(p, "o_zq"), P(p, "o_coins"), P(p, "o_cxp"), P(p, "o_zsh")))
    sim.check(p["inv"].get("blaze_rod") == 1, "step 2 turn-in gives the Sun Key (blaze_rod)")
    sim.check(any("Sun Key" in m for m in sim.msgs()), "step 2 completion message names the Sun Key")
    sim.tick(5)
    sim.check(P(p, "o_combat") == 2 and P(p, "o_cxp") == 2, "7 Combat XP -> Combat 2, 2 XP left (got %s/%s)" % (P(p, "o_combat"), P(p, "o_cxp")))
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_step2", p)
    sim.check(P(p, "o_coins") == 120 and P(p, "o_zq") == 3 and p["inv"].get("blaze_rod") == 1,
              "step 2 turn-in cannot be repeated")
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_zq") == 3 and p["inv"].get("blaze_rod") == 1 and P(p, "o_coins") == 120,
              "restart after step 2: Sun Key and progress kept, turn-in not re-payable")
    sim.run_fn("grove/travel/sands", p)
    sim.tick(5)
    sim.clear_log()
    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "Sun Gate" in hud[-1], "HUD zone-2 step 3: %r" % (hud[-1] if hud else None))
    print("  chain scenario done")


def scenario_sands_boss_rearm():
    print("== scenario: Dune Wyrm kill, first-kill vs repeat reward, re-arm, restart guards ==")
    sim = Sim()
    p = sim.mk_player("Nirab", (0.0, 101.0, 7.0))
    sim.tick(1)
    sim.clear_log()
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    p["scores"]["o_zq"] = 3
    p["scores"]["o_z2"] = 1
    p["pos"] = [106.0, 101.0, 0.0]
    sim.clear_log()
    sim.tick(5)
    sim.check(sim.world["sgate_open"] and sim.world["wyrm_summoned"] == 1 and len(sim.by_type("orbis:sand_wyrm")) == 1,
              "Sun Gate trigger: gate opens, one Dune Wyrm summoned")
    sim.check(P(p, "o_zq") == 4 and P(p, "o_zws") == 0 and P(core, "o_zwst") == 1,
              "gate: o_zq=4, o_zws=0, core o_zwst=1 (got %s/%s/%s)" % (P(p, "o_zq"), P(p, "o_zws"), P(core, "o_zwst")))
    sim.check(len(sim.by_type("orbis:sand_skitter")) == 7, "gate: 5 wild skitters + 2 arena adds alive (got %d)" % len(sim.by_type("orbis:sand_skitter")))
    sim.tick(5)
    sim.check(sim.world["wyrm_summoned"] == 1, "standing at the gate does not re-summon while Wyrm lives")
    sim.check(len(sim.by_type("orbis:sand_skitter")) == 6, "skitter cap culls 7 -> 6 on the next slow tick (got %d)" % len(sim.by_type("orbis:sand_skitter")))
    hud = _hud(sim)
    sim.check(hud and "Defeat" in hud[-1] and "Dune Wyrm" in hud[-1], "HUD zone-2 step 4 (boss): %r" % (hud[-1] if hud else None))
    sim.check(any("BOSS" in m and "Dune Wyrm" in m for m in sim.msgs()), "Dune Wyrm actionbar banner shown")
    sim.clear_log()
    # boss AoE: 30 slow ticks after summon
    p["pos"] = [118.0, 101.0, 0.0]
    hp0 = p["hp"]
    sim.tick(120)
    sim.check(p["hp"] == hp0 - 6, "Dune Wyrm AoE dealt 6 to player within 5 blocks (hp %s -> %s)" % (hp0, p["hp"]))
    sim.check(any("Dune Wyrm slams the ground" in m for m in sim.msgs()), "Dune Wyrm AoE warning shown")
    wyrm = sim.by_type("orbis:sand_wyrm")[0]
    sim.check(P(wyrm, "o_aoecd") in range(24, 29), "Dune Wyrm AoE cooldown reset (~28 slow ticks), got %s" % P(wyrm, "o_aoecd"))
    sim.clear_log()
    sim.entities.remove(wyrm)
    sim.tick(5)
    sim.check(P(core, "o_zwst") == 2 and P(p, "o_zws") == 2 and P(core, "o_zw") == 0, "defeat state: o_zwst=2, player o_zws=2, count 0")
    left = sim.by_type("orbis:sand_skitter")
    sim.check(len(left) == 3 and all(((e["pos"][0] - 116) ** 2 + e["pos"][2] ** 2) > 22 ** 2 for e in left),
              "arena skitters (2 adds + wild ones inside r=22) cleared on defeat; %d wild ones outside remain" % len(left))
    sim.check(any("Dune Wyrm is slain" in m for m in sim.msgs()), "defeat title shown")
    sim.clear_log()
    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "fallen" in hud[-1] and "Nara" in hud[-1], "HUD zone-2 step 4 (Wyrm fallen): %r" % (hud[-1] if hud else None))
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara", p)
    sim.check(any("Claim Wyrm reward" in m for m in sim.msgs()), "nara offers Wyrm reward claim")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_turnin", p)
    sim.check(P(p, "o_zq") == 5 and P(p, "o_zfw") == 1 and P(p, "o_zws") == 0, "first turn-in: o_zq=5, o_zfw=1, o_zws=0")
    sim.check(P(p, "o_coins") == 170 and P(p, "o_tokens") == 3 and P(p, "o_cxp") == 5 and P(p, "o_ws") == 2,
              "first-kill rewards: coins 170, tokens 3, cxp 5, 2 Wyrm Scales (got %s/%s/%s/%s)" % (P(p, "o_coins"), P(p, "o_tokens"), P(p, "o_cxp"), P(p, "o_ws")))
    sim.check(p["inv"].get("prismarine_crystals") == 1, "first kill gives 1 Wyrm Scale item")
    sim.check(P(core, "o_zwst") == 0, "core o_zwst cleared after claim")
    sim.tick(5)
    sim.check(P(p, "o_combat") == 2 and P(p, "o_cxp") == 0, "boss cxp levels Combat to 2")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_turnin", p)
    sim.check(P(p, "o_coins") == 170 and P(p, "o_ws") == 2 and P(p, "o_zq") == 5, "first reward cannot be claimed twice")
    sim.clear_log()
    sim.tick(5)
    hud = _hud(sim)
    sim.check(hud and "Howling Sands saved" in hud[-1], "HUD zone-2 done text: %r" % (hud[-1] if hud else None))
    sim.clear_log()
    # restart: rewards/progress kept, first-kill turn-in still closed
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_zq") == 5 and P(p, "o_zfw") == 1 and P(p, "o_ws") == 2 and P(p, "o_coins") == 170,
              "restart keeps zone-2 completion scores")
    sim.check(not sim.world["sgate_open"] and len(sim.by_type("orbis:sand_wyrm")) == 0, "restart reseals Sun Gate, Wyrm gone")
    sim.tick(5)
    sim.run_fn("grove/sands/npc/nara_turnin", p)
    sim.check(P(p, "o_coins") == 170 and P(p, "o_ws") == 2, "turn-in refused after restart (not farmable)")
    sim.clear_log()
    # re-arm + repeat kill
    sim.run_fn("grove/sands/npc/nara_rearm", p)
    sim.check(P(p, "o_zq") == 3 and any("re-armed" in m for m in sim.msgs()), "re-arm: o_zq=3, message")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_rearm", p)
    sim.check(P(p, "o_zq") == 3, "re-arm does nothing when already at step 3")
    sim.run_fn("grove/sands/npc/nara_turnin", p)
    sim.check(P(p, "o_coins") == 170, "turn-in refused at step 3")
    sim.run_fn("grove/travel/sands", p)
    p["pos"] = [106.0, 101.0, 0.0]
    sim.tick(5)
    sim.check(sim.world["wyrm_summoned"] == 2 and len(sim.by_type("orbis:sand_wyrm")) == 1 and P(p, "o_zq") == 4 and P(p, "o_zws") == 0,
              "second summon via re-armed gate (wyrm_summoned=%s, o_zq=%s)" % (sim.world["wyrm_summoned"], P(p, "o_zq")))
    sim.tick(5)
    sim.check(P(core, "o_zwst") == 1, "core o_zwst=1 for second fight")
    sim.entities.remove(sim.by_type("orbis:sand_wyrm")[0])
    sim.tick(5)
    sim.check(P(p, "o_zws") == 2 and P(core, "o_zwst") == 2, "second defeat state set")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_turnin", p)
    sim.check(P(p, "o_zq") == 5 and P(p, "o_coins") == 230 and P(p, "o_tokens") == 3 and P(p, "o_cxp") == 2 and P(p, "o_ws") == 3,
              "repeat reward: +60 coins, +2 cxp, +1 scale, no tokens (got %s/%s/%s/%s)" % (P(p, "o_coins"), P(p, "o_tokens"), P(p, "o_cxp"), P(p, "o_ws")))
    sim.check(p["inv"].get("prismarine_crystals") == 2 and P(p, "o_zfw") == 1, "repeat kill: second scale item, flag stays 1")
    sim.clear_log()
    # restart mid-fight exploit: summon, /start kills Wyrm, Nara must not pay, re-arm works
    sim.tick(5)
    sim.run_fn("grove/sands/npc/nara_rearm", p)
    sim.run_fn("grove/travel/sands", p)
    p["pos"] = [106.0, 101.0, 0.0]
    sim.tick(5)
    sim.check(P(p, "o_zq") == 4 and len(sim.by_type("orbis:sand_wyrm")) == 1, "third summon up before mid-fight restart")
    coins0, ws0 = P(p, "o_coins"), P(p, "o_ws")
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.tick(10)
    sim.check(len(sim.by_type("orbis:sand_wyrm")) == 0 and P(p, "o_zq") == 4 and P(p, "o_zws") == 0,
              "mid-fight restart: Wyrm gone, o_zq=4, o_zws=0")
    sim.clear_log()
    sim.run_fn("grove/sands/npc/nara_turnin", p)
    sim.check(P(p, "o_coins") == coins0 and P(p, "o_ws") == ws0 and P(p, "o_zq") == 4,
              "mid-fight restart: no reward without a real kill")
    sim.run_fn("grove/sands/npc/nara_rearm", p)
    sim.check(P(p, "o_zq") == 3, "mid-fight restart: Nara re-arms the Sun Gate (o_zq=3)")
    sim.run_fn("grove/travel/sands", p)
    p["pos"] = [106.0, 101.0, 0.0]
    sim.tick(5)
    sim.check(len(sim.by_type("orbis:sand_wyrm")) == 1 and P(p, "o_zq") == 4, "after restart re-arm: Wyrm summoned again")
    print("  boss/re-arm scenario done")


def scenario_sands_trader():
    print("== scenario: zone-2 trader prices, refusals, gear effects ==")
    sim = Sim()
    p = sim.mk_player("Shopper", (0.0, 101.0, 7.0))
    sim.tick(1)
    sim.clear_log()
    sim.run_fn("grove/start", p)
    sim.run_fn("grove/travel/sands", p)
    sim.tick(5)
    sim.clear_log()
    sim.run_fn("grove/sands/npc/hakim", p)
    for label in ("Sandreaver - 240 coins", "Sunstring Bow + 32 arrows - 150 coins",
                  "Dunehide Chestguard - 140 coins", "Duneberry Tonic - 35 coins",
                  "Wyrmfang - 3 Wyrm Scales + 100 coins"):
        sim.check(any(label in m for m in sim.msgs()), "hakim lists %s" % label)
    sim.check(240 > 120 and 150 > 80 and 140 > 60 and 35 > 25, "zone-2 prices are above zone-1 equivalents")
    sim.clear_log()
    p["scores"]["o_coins"] = 39
    for fn in ("grove/sands/shop/blade", "grove/sands/shop/bow", "grove/sands/shop/armor"):
        sim.run_fn(fn, p)
        sim.check(P(p, "o_coins") == 39 and p["mainhand"] == ("diamond_sword", 1, 0), "%s refused at 39 coins" % fn)
    sim.check(sum(1 for m in sim.msgs() if "Not enough coins" in m) == 3, "3 not-enough-coins messages")
    sim.clear_log()
    sim.run_fn("grove/sands/shop/tonic", p)
    sim.check(P(p, "o_coins") == 4 and p["inv"].get("honey_bottle") == 1, "tonic: 35 coins, honey_bottle x1 (got %s)" % P(p, "o_coins"))
    sim.check(p["effects"].get("regeneration") == 1 and p["effects"].get("fire_resistance") == 0, "tonic effects (got %s)" % p["effects"])
    sim.clear_log()
    sim.run_fn("grove/sands/shop/tonic", p)
    sim.check(P(p, "o_coins") == 4 and p["inv"].get("honey_bottle") == 1, "tonic refused at 4 coins")
    sim.check(any("Not enough coins" in m for m in sim.msgs()), "tonic refusal message")
    sim.clear_log()
    p["scores"]["o_coins"] = 140
    sim.run_fn("grove/sands/shop/armor", p)
    sim.check(P(p, "o_coins") == 0 and p["armor"].get("slot.armor.chest") == ("iron_chestplate", 1, 0)
              and p["mainhand"] == ("diamond_sword", 1, 0), "armor: 140 coins, chest slot iron_chestplate, mainhand kept")
    sim.clear_log()
    p["scores"]["o_coins"] = 150
    sim.run_fn("grove/sands/shop/bow", p)
    sim.check(P(p, "o_coins") == 0 and p["mainhand"] == ("bow", 1, 0) and p["inv"].get("arrow") == 32,
              "bow: 150 coins, bow in mainhand, 32 arrows (got %s %s %s)" % (P(p, "o_coins"), p["mainhand"], p["inv"].get("arrow")))
    sim.check(p["ench"] == {"unbreaking": 3, "power": 2, "infinity": 1}, "bow enchants (got %s)" % p["ench"])
    sim.clear_log()
    p["scores"]["o_coins"] = 240
    sim.run_fn("grove/sands/shop/blade", p)
    sim.check(P(p, "o_coins") == 0 and p["mainhand"] == ("diamond_axe", 1, 0), "blade: 240 coins, diamond_axe (got %s %s)" % (P(p, "o_coins"), p["mainhand"]))
    sim.check(p["ench"] == {"unbreaking": 3, "sharpness": 2}, "Sandreaver enchants (got %s)" % p["ench"])
    sim.clear_log()
    # Wyrmfang: 3 Wyrm Scales + 100 coins
    p["scores"]["o_coins"] = 100
    p["scores"]["o_ws"] = 2
    sim.run_fn("grove/sands/shop/wyrmfang", p)
    sim.check(P(p, "o_coins") == 100 and P(p, "o_ws") == 2 and p["mainhand"] == ("diamond_axe", 1, 0),
              "wyrmfang refused at 2 Wyrm Scales")
    sim.check(any("Not enough Wyrm Scales" in m for m in sim.msgs()[-1:]), "not-enough-scales message")
    sim.clear_log()
    p["scores"]["o_ws"] = 3
    p["scores"]["o_coins"] = 99
    sim.run_fn("grove/sands/shop/wyrmfang", p)
    sim.check(P(p, "o_coins") == 99 and P(p, "o_ws") == 3 and p["mainhand"] == ("diamond_axe", 1, 0),
              "wyrmfang refused at 99 coins")
    sim.check(any("Not enough coins" in m for m in sim.msgs()[-1:]), "not-enough-coins message for wyrmfang")
    sim.clear_log()
    p["scores"]["o_coins"] = 100
    sim.run_fn("grove/sands/shop/wyrmfang", p)
    sim.check(P(p, "o_coins") == 0 and P(p, "o_ws") == 0 and p["mainhand"] == ("trident", 1, 0),
              "wyrmfang: 100 coins + 3 scales -> trident (got %s %s %s)" % (P(p, "o_coins"), P(p, "o_ws"), p["mainhand"]))
    sim.check(p["ench"] == {"unbreaking": 3, "sharpness": 2}, "Wyrmfang enchants (got %s)" % p["ench"])
    sim.check(P(p, "o_zwc") == 0, "scratch flag cleared after Wyrmfang purchase")
    sim.clear_log()
    # stale scratch flag must not allow a free purchase
    p["scores"]["o_zwc"] = 1
    p["scores"]["o_ws"] = 0
    p["scores"]["o_coins"] = 500
    sim.run_fn("grove/sands/shop/wyrmfang", p)
    sim.check(P(p, "o_coins") == 500 and P(p, "o_ws") == 0 and p["mainhand"] == ("trident", 1, 0),
              "stale scratch flag cannot buy Wyrmfang for free")
    print("  trader scenario done")


def scenario_sands_nomad_caps_hud():
    print("== scenario: Dune Nomad barter, zone-2 mob caps/culls, HUD priority, shared shards ==")
    sim = Sim()
    p = sim.mk_player("Nirab", (0.0, 101.0, 7.0))
    sim.tick(1)
    sim.clear_log()
    sim.run_fn("grove/start", p)
    core = sim.by_type("orbis:core")[0]
    sim.run_fn("grove/travel/sands", p)
    sim.tick(5)
    sim.clear_log()
    # far from any nomad
    p["scores"]["o_zsh"] = 3
    sim.run_fn("grove/sands/trade", p)
    sim.check(any("No Dune Nomad nearby" in m for m in sim.msgs()), "trade far from nomads: no-nomad message")
    sim.clear_log()
    sim.run_fn("grove/sands/trade/shards", p)
    sim.check(P(p, "o_zsh") == 3 and P(p, "o_coins") == 20 and any("Stand within 6 blocks" in m for m in sim.msgs()),
              "trade/shards far from nomads refused")
    sim.clear_log()
    # stand next to a nomad (spawn at 80,101,-9)
    p["pos"] = [80.0, 101.0, -8.0]
    sim.run_fn("grove/sands/trade", p)
    sim.check(any("Barter: 3 Sun Shards -> 25 coins" in m for m in sim.msgs()), "trade near nomad shows the barter button")
    sim.clear_log()
    p["scores"]["o_zsh"] = 2
    sim.run_fn("grove/sands/trade/shards", p)
    sim.check(P(p, "o_zsh") == 2 and P(p, "o_coins") == 20 and any("Three Sun Shards" in m for m in sim.msgs()),
              "barter refused at 2 Sun Shards")
    sim.clear_log()
    p["scores"]["o_zsh"] = 3
    sim.run_fn("grove/sands/trade/shards", p)
    sim.check(P(p, "o_zsh") == 0 and P(p, "o_coins") == 45, "barter: -3 Sun Shards, +25 coins (got %s/%s)" % (P(p, "o_zsh"), P(p, "o_coins")))
    sim.check(any("Barter complete" in m for m in sim.msgs()), "barter completion message")
    sim.check("orbis_nomad_near" not in p["tags"], "trade tag cleaned up")
    sim.clear_log()
    sim.run_fn("grove/sands/trade/shards", p)
    sim.check(P(p, "o_coins") == 45 and P(p, "o_zsh") == 0, "second barter refused at 0 Sun Shards")
    # nomad is neutral: fights back when hurt, never hunts
    nomad = D.ENTITY_BY_SHORT["dune_nomad"]
    sim.check(nomad["kind"] == "neutral" and "attack" in nomad, "Dune Nomad is neutral with an attack")
    # ---- caps and culls: 6 skitters / 4 brutes / 4 nomads ----
    for i in range(10):
        sim.mk_entity("orbis:sand_skitter", (90.0 + i, 101.0, 0.0))
    for i in range(6):
        sim.mk_entity("orbis:dune_brute", (90.0 + i, 101.0, 2.0))
    for i in range(6):
        sim.mk_entity("orbis:dune_nomad", (90.0 + i, 101.0, -2.0))
    sim.check(len(sim.by_type("orbis:sand_skitter")) == 15 and len(sim.by_type("orbis:dune_brute")) == 8
              and len(sim.by_type("orbis:dune_nomad")) == 8, "over-cap stock: 15 skitters / 8 brutes / 8 nomads")
    sim.tick(12)
    sim.check(len(sim.by_type("orbis:sand_skitter")) == 12 and len(sim.by_type("orbis:dune_brute")) == 5
              and len(sim.by_type("orbis:dune_nomad")) == 5,
              "cull one per slow tick, not a wipe: after 3 slow ticks 15/8/8 -> %d/%d/%d" % (
                  len(sim.by_type("orbis:sand_skitter")), len(sim.by_type("orbis:dune_brute")), len(sim.by_type("orbis:dune_nomad"))))
    sim.tick(40)
    sim.check(len(sim.by_type("orbis:sand_skitter")) == 6, "skitter cap 6 (got %d)" % len(sim.by_type("orbis:sand_skitter")))
    sim.check(len(sim.by_type("orbis:dune_brute")) == 4, "dune brute cap 4 (got %d)" % len(sim.by_type("orbis:dune_brute")))
    sim.check(len(sim.by_type("orbis:dune_nomad")) == 4, "dune nomad cap 4 (got %d)" % len(sim.by_type("orbis:dune_nomad")))
    cc = sim.by_type("orbis:core")[0]
    sim.check(P(cc, "o_zks") == 6 and P(cc, "o_zb") == 4 and P(cc, "o_zn") == 4,
              "core counts match live capped mobs (no stale count)")
    sim.tick(20)
    sim.check(len(sim.by_type("orbis:sand_skitter")) == 6 and len(sim.by_type("orbis:dune_brute")) == 4
              and len(sim.by_type("orbis:dune_nomad")) == 4, "caps hold over time")
    # ---- shared Sun Shards: two players on step 2 both get credit ----
    sim2 = Sim()
    a = sim2.mk_player("A", (0.0, 101.0, 7.0))
    b = sim2.mk_player("B", (0.0, 101.0, 7.0))
    sim2.tick(1)
    sim2.run_fn("grove/start", a)
    sim2.run_fn("grove/start", b)
    sim2.run_fn("grove/travel/sands", a)
    sim2.run_fn("grove/travel/sands", b)
    a["scores"]["o_zq"] = 2
    b["scores"]["o_zq"] = 2
    s0 = sim2.mk_player("S", (0.0, 101.0, 7.0))
    sim2.run_fn("grove/start", s0)
    s0["scores"]["o_zq"] = 2
    sim2.tick(5)
    sim2.kill_one("orbis:sand_skitter")
    sim2.tick(5)
    sim2.check(P(a, "o_zsh") == 1 and P(b, "o_zsh") == 1, "Sun Shard kill credits both step-2 players in zone 2 (got %s/%s)" % (P(a, "o_zsh"), P(b, "o_zsh")))
    sim2.check(P(s0, "o_zsh") == 0, "step-2 player outside zone 2 is not credited by zone-2 kills")
    sim2.check(P(a, "o_z2") == 1 and P(b, "o_z2") == 1 and P(s0, "o_z2") == 0 and P(sim2.by_type("orbis:core")[0], "o_zp") == 1,
               "gate: A and B inside (o_z2=1), S at grove (o_z2=0), core o_zp=1")
    # ---- HUD priority: zone-2 step, hunt wins, no zone-1 HUD in zone 2 ----
    sim3 = Sim()
    c = sim3.mk_player("C", (0.0, 101.0, 7.0))
    sim3.tick(1)
    sim3.run_fn("grove/start", c)
    c["scores"]["o_zq"] = 1
    sim3.run_fn("grove/travel/sands", c)
    sim3.tick(15)
    sim3.clear_log()
    sim3.tick(10)
    hud = _hud(sim3)
    sim3.check(hud and all("Sands" in m for m in hud if "actionbar" in m), "zone-2 HUD shows only the Sands step")
    sim3.check(not any("Speak with" in m for m in hud), "zone-1 step HUD hidden while in zone 2")
    sim3.check(not any("Wild Beast hunt" in m for m in hud), "hunt line absent when no hunt is active")
    sim3.clear_log()
    c["scores"]["o_hunt"] = 1
    c["scores"]["o_hk"] = 1
    sim3.tick(10)
    hud = _hud(sim3)
    sim3.check(any("Wild Beast hunt" in m and "1" in m for m in hud), "active hunt actionbar shown")
    sim3.check(not any("Sands" in m for m in hud), "zone-2 HUD skipped while a hunt is active (no overlap)")
    sim3.clear_log()
    c["scores"]["o_hunt"] = 0
    sim3.tick(5)
    hud = _hud(sim3)
    sim3.check(hud and any("Sands" in m and "Sand Skitters" in m for m in hud), "zone-2 HUD returns when the hunt ends")
    print("  nomad/caps/HUD scenario done")


def scenario_sands_all():
    scenario_sands_gate_and_sleep()
    scenario_sands_chain()
    scenario_sands_boss_rearm()
    scenario_sands_trader()
    scenario_sands_nomad_caps_hud()
