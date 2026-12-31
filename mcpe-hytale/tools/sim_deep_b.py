"""Orbis Grove v1.4 - headless sim scenarios part B: skill perks, achievements, grove/start survival.

Imported by sim_deep.py (dev test harness, not part of the addon).
"""
from sim_core import Sim, P
from sim_frost_a import slow
import orbis_funcs_deep as FD
from sim_deep import _cast


# ---------------------------------------------------------------------------
def scenario_deep_perks():
    print("== scenario: skill perks (2 per skill): 3/6-use unlocks, real effects, menus, grove/start survival ==")
    sim = Sim()
    p = sim.mk_player("Nirab", (0, 64, 0))
    sim.tick(1)
    sim.run_fn("grove/start", p)
    p["pos"] = [0.0, 101.0, 0.0]
    sim.clear_log()

    # --- Orbis Slash: base radius 6, Instant Damage II; Wide Slash -> 8, Keen Slash -> III
    near = sim.mk_entity("orbis:varthen", (5.0, 101.0, 0.0))
    far7 = sim.mk_entity("orbis:varthen", (0.0, 101.0, 7.0))
    hp0, far0 = near["hp"], far7["hp"]
    sim.run_fn("grove/skills/slash", p)
    sim.check(P(p, "o_sl") == 1 and P(p, "o_cdslash") == 140, "slash: cast counts a use (o_sl 1), 7 s cooldown (140)")
    sim.check(near["hp"] == hp0 - 12, "slash base: Instant Damage II (12) on a monster within 5 blocks (got %s)" % (hp0 - near["hp"]))
    sim.check(far7["hp"] == far0, "slash base: a monster at 7 blocks is out of range (radius 6)")
    sim.check(P(p, "o_pk1") == 0 and P(p, "o_pk2") == 0, "slash: no perk after 1 use")
    sim.clear_log()
    sim.run_fn("grove/skills", p)
    skills_txt = "\n".join(sim.msgs())
    sim.check("- Wide Slash" in skills_txt and "(locked: 3 uses" in skills_txt, "skills menu shows Wide Slash locked before 3 uses")
    sim.clear_log()
    sim.run_fn("grove/guide", p)
    guide_txt = "\n".join(sim.msgs())
    sim.check("- Orbis Slash: Wide Slash" in guide_txt and "(locked: 3 uses" in guide_txt, "guide shows Orbis Slash: Wide Slash locked")
    for _ in range(2):
        _cast(sim, p, "slash", "o_cdslash")
    sim.check(P(p, "o_sl") == 3, "slash: 3 uses counted (got %s)" % P(p, "o_sl"))
    sim.check(P(p, "o_pk1") == 0, "perks unlock only on the slow tick")
    sim.clear_log()
    slow(sim, 1)
    sim.check(P(p, "o_pk1") == 1 and P(p, "o_pk2") == 0, "3 uses unlock Wide Slash (o_pk1), not Keen Slash yet")
    sim.check(any("[Perk unlocked]" in m and "Wide Slash" in m for m in sim.msgs()), "perk unlock message shown")
    near["hp"], far7["hp"] = hp0, far0
    _cast(sim, p, "slash", "o_cdslash")
    sim.check(near["hp"] == hp0 - 12 and far7["hp"] == far0 - 12, "Wide Slash hits a monster at 7 blocks (radius 8), still Instant Damage II")
    for _ in range(2):
        _cast(sim, p, "slash", "o_cdslash")
    sim.check(P(p, "o_sl") == 6, "slash: 6 uses counted (got %s)" % P(p, "o_sl"))
    slow(sim, 1)
    sim.check(P(p, "o_pk2") == 1, "6 uses unlock Keen Slash (o_pk2)")
    near["hp"], far7["hp"] = hp0, far0
    _cast(sim, p, "slash", "o_cdslash")
    sim.check(near["hp"] == hp0 - 24 and far7["hp"] == far0 - 24, "Wide + Keen Slash: Instant Damage III (24) within 8 blocks")
    sim.clear_log()
    sim.run_fn("grove/skills", p)
    st = "\n".join(sim.msgs())
    sim.check("+ Wide Slash" in st and "+ Keen Slash" in st and "- Earthshaker" in st, "skills menu shows unlocked perks with + and locked ones with -")

    # --- Trork Slam: base radius 5 + 240 cd; Earthshaker -> 7; Quick Slam -> 160 cd
    p["tags"].add("orbis_skill_slam")
    m4 = sim.mk_entity("orbis:varthen", (4.0, 101.0, 0.0))
    m6 = sim.mk_entity("orbis:varthen", (0.0, 101.0, 6.0))
    h4, h6 = m4["hp"], m6["hp"]
    _cast(sim, p, "slam", "o_cdslam")
    sim.check(m4["hp"] == h4 - 24 and m6["hp"] == h6, "slam base: radius 5 hits 4 blocks, misses 6 blocks; Instant Damage III (24)")
    sim.check(P(p, "o_cdslam") == 240 and P(p, "o_sm") == 1, "slam base: 12 s cooldown (240), 1 use")
    sim.check(p["effects"].get("resistance") == 0, "slam grants Resistance")
    for _ in range(2):
        _cast(sim, p, "slam", "o_cdslam")
    slow(sim, 1)
    sim.check(P(p, "o_pk3") == 1 and P(p, "o_pk4") == 0, "3 slams unlock Earthshaker (o_pk3)")
    m4["hp"], m6["hp"] = h4, h6
    _cast(sim, p, "slam", "o_cdslam")
    sim.check(m4["hp"] == h4 - 24 and m6["hp"] == h6 - 24, "Earthshaker: slam radius 5 -> 7 hits the 6-block monster")
    sim.check(P(p, "o_cdslam") == 240, "Earthshaker leaves the cooldown at 240")
    for _ in range(2):
        _cast(sim, p, "slam", "o_cdslam")
    slow(sim, 1)
    sim.check(P(p, "o_pk4") == 1, "6 slams unlock Quick Slam (o_pk4)")
    _cast(sim, p, "slam", "o_cdslam")
    sim.check(P(p, "o_cdslam") == 160, "Quick Slam: cooldown 240 -> 160 ticks (8 s)")

    # --- Nature's Boon: base regen 6 s + absorption 12 s, 400 cd; Deep Boon -> 10/18; Quick Boon -> 280 cd
    p["tags"].add("orbis_skill_boon")
    p["hp"] = 10.0
    _cast(sim, p, "boon", "o_cdboon")
    sim.check(p["hp"] == 18.0 and p["effects"].get("regeneration") == 1 and p["durations"].get("regeneration") == 6, "boon base: heal 8, regeneration 6 s (got hp %s, regen %s s)" % (p["hp"], p["durations"].get("regeneration")))
    sim.check(p["effects"].get("absorption") == 1 and p["durations"].get("absorption") == 12, "boon base: absorption 12 s")
    sim.check(P(p, "o_cdboon") == 400 and P(p, "o_bn") == 1, "boon base: 20 s cooldown (400), 1 use")
    for _ in range(2):
        _cast(sim, p, "boon", "o_cdboon")
    slow(sim, 1)
    sim.check(P(p, "o_pk5") == 1, "3 boons unlock Deep Boon (o_pk5)")
    _cast(sim, p, "boon", "o_cdboon")
    sim.check(p["durations"].get("regeneration") == 10 and p["durations"].get("absorption") == 18, "Deep Boon: regeneration 6 -> 10 s, absorption 12 -> 18 s")
    sim.check(P(p, "o_cdboon") == 400, "Deep Boon leaves the cooldown at 400")
    for _ in range(2):
        _cast(sim, p, "boon", "o_cdboon")
    slow(sim, 1)
    sim.check(P(p, "o_pk6") == 1, "6 boons unlock Quick Boon (o_pk6)")
    _cast(sim, p, "boon", "o_cdboon")
    sim.check(P(p, "o_cdboon") == 280, "Quick Boon: cooldown 400 -> 280 ticks (14 s)")

    # --- Frost Rend: base radius 6 dmg II 200 cd; Wide Rend -> 9; Bitter Rend -> III + 150 cd
    p["tags"].add("orbis_skill_rend")
    w5 = sim.mk_entity("orbis:ice_warden", (5.0, 101.0, 0.0))
    w8 = sim.mk_entity("orbis:ice_warden", (0.0, 101.0, 8.0))
    hw5, hw8 = w5["hp"], w8["hp"]
    _cast(sim, p, "rend", "o_cdrend")
    sim.check(w5["hp"] == hw5 - 12 and w8["hp"] == hw8, "rend base: radius 6 hits 5 blocks, misses 8 blocks; Instant Damage II (12)")
    sim.check("orbis_shbroken" in w5["tags"] and "orbis_shbroken" not in w8["tags"], "rend shatters the shield of a warden within 6 blocks")
    sim.check(P(p, "o_cdrend") == 200 and P(p, "o_rd") == 1, "rend base: 10 s cooldown (200), 1 use")
    for _ in range(2):
        _cast(sim, p, "rend", "o_cdrend")
    slow(sim, 1)
    sim.check(P(p, "o_pk7") == 1, "3 rends unlock Wide Rend (o_pk7)")
    w5["hp"], w8["hp"] = hw5, hw8
    w8["tags"].discard("orbis_shbroken")
    _cast(sim, p, "rend", "o_cdrend")
    sim.check(w8["hp"] == hw8 - 12 and "orbis_shbroken" in w8["tags"], "Wide Rend: radius 6 -> 9 hits and shatters the 8-block warden")
    sim.check(P(p, "o_cdrend") == 200, "Wide Rend leaves the cooldown at 200")
    for _ in range(2):
        _cast(sim, p, "rend", "o_cdrend")
    slow(sim, 1)
    sim.check(P(p, "o_pk8") == 1, "6 rends unlock Bitter Rend (o_pk8)")
    w5["hp"], w8["hp"] = hw5, hw8
    _cast(sim, p, "rend", "o_cdrend")
    sim.check(w8["hp"] == hw8 - 24, "Bitter Rend: Instant Damage III (24)")
    sim.check(P(p, "o_cdrend") == 150, "Bitter Rend: cooldown 200 -> 150 ticks (7.5 s)")

    # --- all perks + counters, guide/menu state, grove/start survival
    sim.check(all(P(p, "o_pk%d" % i) == 1 for i in range(1, 9)), "all 8 perk flags unlocked")
    sim.check(P(p, "o_sl") == 7 and P(p, "o_sm") == 7 and P(p, "o_bn") == 7 and P(p, "o_rd") == 7, "use counters at 7 each (6 to unlock both perks + 1 proving cast) got %s/%s/%s/%s" % (P(p, "o_sl"), P(p, "o_sm"), P(p, "o_bn"), P(p, "o_rd")))
    sim.clear_log()
    sim.run_fn("grove/guide", p)
    gt = "\n".join(sim.msgs())
    sim.check(all(("+ %s: %s" % (sk, nm)) in gt for _f, _u, _a, sk, nm, _e in FD.PERKS), "guide shows all 8 perks unlocked (+ lines)")
    sim.clear_log()
    sim.run_fn("grove/skills", p)
    st = "\n".join(sim.msgs())
    sim.check("+ Wide Rend" in st and "+ Bitter Rend" in st, "skills menu shows Rend perks unlocked")
    sim.run_fn("grove/start", p)
    sim.check(all(P(p, "o_pk%d" % i) == 1 for i in range(1, 9)), "grove/start keeps all perk flags")
    sim.check(P(p, "o_sl") == 7 and P(p, "o_sm") == 7 and P(p, "o_bn") == 7 and P(p, "o_rd") == 7, "grove/start keeps use counters")
    sim.check(all(t in p["tags"] for t in ("orbis_skill_slash", "orbis_skill_slam", "orbis_skill_boon", "orbis_skill_rend")), "grove/start keeps learned-skill tags")
    print("  perk scenario done; commands: %d" % sim.world["commands"])


# ---------------------------------------------------------------------------
def scenario_deep_achievements():
    print("== scenario: 10 achievements (triggers, one-time seals, menu, guide total) ==")
    sim = Sim()
    p = sim.mk_player("Nirab", (0, 64, 0))
    sim.tick(1)
    sim.run_fn("grove/start", p)
    sim.clear_log()
    sim.check(P(p, "o_acnt") == 0 and all(P(p, "o_a%d" % i) == 0 for i in range(1, 11)), "start: no achievements, o_acnt 0")
    sim.run_fn("grove/achievements", p)
    at = "\n".join(sim.msgs())
    sim.check("Unlocked: §f0§f/10" in at and all(a["name"] in at for a in FD.ACHIEVEMENTS), "achievements menu lists all 10 with total 0/10")
    sim.check(at.count("§8[ ]") >= 10, "menu shows 10 locked achievements")

    # A1 First Blood: a real kill is counted by the slow block (core o_dq) and read by the slow-gated deep tick
    sim.clear_log()
    sim.kill_one("orbis:trork_scout")
    slow(sim, 1)
    sim.check(P(p, "o_kills") == 1, "kill counted toward o_kills (got %s)" % P(p, "o_kills"))
    sim.check(P(p, "o_a1") == 1 and P(p, "o_acnt") == 1 and p["inv"].get("gold_ingot") == 1, "First Blood: kill unlocks o_a1, +1 Deepworks Seal")
    sim.check(any("[Achievement]" in m and "First Blood" in m for m in sim.msgs()), "achievement message shown")

    # A2 Boss Breaker: quest 6 (Varthen) or o_zws=2 (Dune Wyrm)
    p["scores"]["o_quest"] = 6
    slow(sim, 1)
    sim.check(P(p, "o_a2") == 1 and P(p, "o_acnt") == 2, "Boss Breaker: o_quest 6 unlocks o_a2")

    # A3 Three Zones: genuine visits (zone-2 slow tick sets o_vz2, zone-3 slow tick sets o_vz3)
    sim.run_fn("grove/travel/sands", p)
    slow(sim, 1)
    sim.check(P(p, "o_vz2") == 1 and P(p, "o_vz3") == 0, "zone-2 visit sets o_vz2 1 on the sands tick")
    sim.check(P(p, "o_a3") == 0, "Three Zones waits for zone 3")
    sim.run_fn("grove/travel/borea", p)
    slow(sim, 1)
    sim.check(P(p, "o_vz3") == 1, "zone-3 visit sets o_vz3 1 on the borea tick")
    sim.check(P(p, "o_a3") == 1 and P(p, "o_acnt") == 3, "Three Zones unlocks once both zone visits are set")
    sim.run_fn("grove/travel/camp", p)

    # A4 Hall Cleared (final chest flag)
    p["scores"]["o_dfc"] = 1
    # A5 Good Customer: a real purchase through the zone-1 shop
    p["scores"]["o_coins"] = 30
    sim.run_fn("grove/shop/buy_apple", p)
    sim.check(P(p, "o_trades") == 1 and P(p, "o_coins") == 15, "buy_apple: trade counted and 15 coins spent (coins %s)" % P(p, "o_coins"))
    # A6 Tier-4 Weapon, A7 Deep Delver, A8 Pick to Stone, A9 Frostsmith, A10 Deepworks Smith
    p["scores"]["o_tier"] = 4
    p["scores"]["o_star"] = 1
    p["scores"]["o_mined"] = 1
    p["scores"]["o_fkey"] = 1
    p["scores"]["o_craft"] = 1
    slow(sim, 1)
    for obj, name in (("o_a4", "Hall Cleared"), ("o_a5", "Good Customer"), ("o_a6", "Tier-4 Weapon"), ("o_a7", "Deep Delver"),
                      ("o_a8", "Pick to Stone"), ("o_a9", "Frostsmith"), ("o_a10", "Deepworks Smith")):
        sim.check(P(p, obj) == 1, "%s unlocked (%s=1)" % (name, obj))
    sim.check(P(p, "o_acnt") == 10 and p["inv"].get("gold_ingot") == 10, "all 10 achievements: o_acnt 10, 10 Deepworks Seals (got %s / %s)" % (P(p, "o_acnt"), p["inv"].get("gold_ingot")))

    # one-time: later slow ticks pay nothing and show no achievement message
    sim.clear_log()
    slow(sim, 3)
    sim.check(P(p, "o_acnt") == 10 and p["inv"].get("gold_ingot") == 10, "achievements are one-time: no repeat seals")
    sim.check(not any("[Achievement]" in m for m in sim.msgs()), "no achievement message on later slow ticks")
    sim.clear_log()
    sim.run_fn("grove/achievements", p)
    at = "\n".join(sim.msgs())
    sim.check("Unlocked: §f10§f/10" in at and at.count("§a[+]") >= 10 and "§8[ ]" not in at, "menu shows 10/10 and all unlocked")
    sim.clear_log()
    sim.run_fn("grove/guide", p)
    gt = "\n".join(sim.msgs())
    sim.check("Achievements: §f10§f/10 unlocked" in gt, "guide shows the achievement total line 10/10")
    sim.clear_log()
    sim.run_fn("grove/menu", p)
    mt = "\n".join(sim.msgs())
    sim.check("Achievements unlocked: §e10§7/10" in mt, "menu shows the achievement count")
    sim.check("Deepworks (v1.4)" in mt and "[Workbench]" in mt and "[Achievements]" in mt, "menu mentions the mine/workbench and achievements")
    print("  achievements scenario done; commands: %d" % sim.world["commands"])


# ---------------------------------------------------------------------------
def scenario_deep_start_survival():
    print("== scenario: grove/start survival on a v1.3 world (old scores, tier backfill, new scores 0, reset) ==")
    sim = Sim()
    p = sim.mk_player("Veteran", (0, 101, 7))
    p["scores"].update({"o_seen": 1, "o_on": 1, "o_quest": 6, "o_coins": 321, "o_tokens": 7, "o_shards": 9,
                        "o_combat": 4, "o_cxp": 2, "o_mining": 3, "o_mxp": 1, "o_z2": 0, "o_zq": 5, "o_zsh": 8,
                        "o_zws": 1, "o_z3": 0, "o_z3q": 3, "o_fm": 6, "o_fkey": 1, "o_wh": 2, "o_ws": 1,
                        "o_dfc": 1, "o_dwk": 1, "o_dc1": 1, "o_dc2": 1})
    p["tags"].update({"orbis_skill_slash", "orbis_skill_slam", "orbis_skill_boon", "orbis_skill_rend"})
    p["inv"].update({"golden_apple": 2, "lantern": 4, "torch": 16})
    p["mainhand"] = ("netherite_sword", 1, 0)
    sim.run_fn("grove/start", p)
    sim.check(P(p, "o_on") == 1 and P(p, "o_quest") == 6 and P(p, "o_coins") == 321 and P(p, "o_tokens") == 7, "old progress kept (quest 6, 321 coins, 7 tokens)")
    sim.check(P(p, "o_combat") == 4 and P(p, "o_mining") == 3 and P(p, "o_zq") == 5 and P(p, "o_zsh") == 8 and P(p, "o_fm") == 6 and P(p, "o_fkey") == 1 and P(p, "o_wh") == 2 and P(p, "o_ws") == 1 and P(p, "o_dfc") == 1, "zone-1/2/3 and dungeon scores kept")
    sim.check(all(t in p["tags"] for t in ("orbis_skill_slash", "orbis_skill_slam", "orbis_skill_boon", "orbis_skill_rend")), "learned-skill tags kept")
    sim.check(p["inv"].get("golden_apple") == 2 and p["inv"].get("lantern") == 4 and p["mainhand"] == ("netherite_sword", 1, 0), "inventory and main hand kept")
    new_objs = ("o_dusk", "o_gild", "o_star", "o_mined", "o_orn", "o_orncd", "o_crf", "o_craft", "o_trades", "o_lightkit", "o_deepglow",
                "o_sl", "o_sm", "o_bn", "o_rd", "o_kills", "o_vz2", "o_vz3", "o_acnt") + tuple("o_pk%d" % i for i in range(1, 9)) + tuple("o_a%d" % i for i in range(1, 11))
    sim.check(all(P(p, o) == 0 for o in new_objs), "v1.4 scores created as 0 for an existing world (never reset)")
    sim.check(P(p, "o_tier") == 4, "v1.3 finisher (quest 6) is backfilled to tier 4 (Warden's Edge)")

    # mid-quest v1.3 player: tier backfills to 1
    q = sim.mk_player("Adept", (0, 101, 7))
    q["scores"].update({"o_seen": 1, "o_on": 1, "o_quest": 3, "o_coins": 88, "o_mining": 2})
    sim.run_fn("grove/start", q)
    sim.check(P(q, "o_quest") == 3 and P(q, "o_coins") == 88 and P(q, "o_mining") == 2, "mid-quest player keeps quest, coins and levels")
    sim.check(P(q, "o_tier") == 1 and P(q, "o_pk1") == 0 and P(q, "o_acnt") == 0, "mid-quest player: tier 1, new scores 0")

    # v1.4 restart with Deepworks progress keeps everything
    p["scores"].update({"o_dusk": 5, "o_gild": 3, "o_star": 2, "o_mined": 9, "o_craft": 4, "o_trades": 3, "o_lightkit": 1,
                        "o_deepglow": 1, "o_sl": 6, "o_pk1": 1, "o_pk2": 1, "o_acnt": 3, "o_a1": 1, "o_a3": 1, "o_a5": 1,
                        "o_kills": 12, "o_vz2": 1, "o_vz3": 1, "o_orncd": 2, "o_orn": 7, "o_crf": 1})
    sim.run_fn("grove/start", p)
    sim.check(P(p, "o_dusk") == 5 and P(p, "o_gild") == 3 and P(p, "o_star") == 2 and P(p, "o_mined") == 9 and P(p, "o_craft") == 4 and P(p, "o_trades") == 3, "grove/start keeps Deepworks ore, mining and crafting progress")
    sim.check(P(p, "o_lightkit") == 1 and P(p, "o_deepglow") == 1 and P(p, "o_sl") == 6 and P(p, "o_pk1") == 1 and P(p, "o_pk2") == 1, "grove/start keeps the lantern kit upgrade and skill perks")
    sim.check(P(p, "o_acnt") == 3 and P(p, "o_a1") == 1 and P(p, "o_a3") == 1 and P(p, "o_a5") == 1 and P(p, "o_kills") == 12, "grove/start keeps achievements and the kill counter")
    sim.check(P(p, "o_orn") == 7 and P(p, "o_orncd") == 2 and P(p, "o_crf") == 1, "grove/start keeps scratch markers as they were")

    # /function grove/reset clears the v1.4 state
    sim.run_fn("grove/reset", p)
    sim.check(P(p, "o_dusk") == 0 and P(p, "o_mined") == 0 and P(p, "o_craft") == 0 and P(p, "o_tier") == 1 and P(p, "o_deepglow") == 0 and P(p, "o_lightkit") == 0, "grove/reset clears v1.4 ore, craft, tier and lantern kit state")
    sim.check(P(p, "o_pk1") == 0 and P(p, "o_sl") == 0 and P(p, "o_acnt") == 0 and P(p, "o_a1") == 0 and P(p, "o_trades") == 0 and P(p, "o_kills") == 0, "grove/reset clears perks, counters and achievements")
    print("  start survival scenario done; commands: %d" % sim.world["commands"])
