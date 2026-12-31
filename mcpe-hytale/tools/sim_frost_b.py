"""Orbis Grove v1.3 - headless sim scenarios, part B: Skadi trader, Sunken Hall dungeon, dungeon caps."""
from sim_core import Sim, P
from sim_frost_a import *  # noqa: F401,F403
from sim_frost_a import _bt, _kill_tag, _hud, _hall_scouts, open_dungeon_door  # noqa: F401


def scenario_frost_trader():
    print("== scenario: Frost Trader Skadi (5 goods), Heartstone from Warden's Hearts ==")
    sim = Sim()
    p = sim.mk_player("Nirab", [0.0, 64.0, 0.0])
    sim.tick(1)
    sim.run_fn("grove/start", p)
    sim.run_fn("grove/travel/borea", p)
    p["pos"] = [4.0, 101.0, -38.0]
    sim.tick(5)
    p["scores"]["o_coins"] = 1000
    p["scores"]["o_fm"] = 5
    p["scores"]["o_wh"] = 2
    sim.clear_log()
    sim.run_fn("grove/borea/npc/skadi", p)
    text = "\n".join(sim.msgs())
    for good in ("Rimecleaver - 320", "Frostguard Leggings - 180", "Frostberry Tonic - 45", "Frostlight Lantern Kit - 60", "Heartstone - 2 Warden's Hearts + 150"):
        sim.check(good in text, "Skadi lists %r" % good)
    sim.clear_log()

    sim.run_fn("grove/borea/shop/blade", p)
    sim.check(P(p, "o_coins") == 680, "Rimecleaver costs 320 (1000 -> %s)" % P(p, "o_coins"))
    sim.check(p["mainhand"] == ("netherite_axe", 1, 0), "Rimecleaver is a netherite_axe in main hand (got %s)" % (p["mainhand"],))
    sim.check(p["ench"].get("unbreaking") == 3 and p["ench"].get("sharpness") == 3, "Rimecleaver enchants: unbreaking 3, sharpness 3 (got %s)" % p["ench"])
    sim.check("orbis_skill_rend" in p["tags"], "Rimecleaver unlocks Frost Rend")
    sim.clear_log()

    p["coords_note"] = True
    sim.run_fn("grove/borea/shop/greaves", p)
    sim.check(P(p, "o_coins") == 500, "Frostguard Leggings cost 180 (680 -> %s)" % P(p, "o_coins"))
    sim.check(p["armor"].get("slot.armor.legs") == ("iron_leggings", 1, 0), "Frostguard Leggings in legs armor slot (got %s)" % p["armor"])
    sim.run_fn("grove/borea/shop/tonic", p)
    sim.check(P(p, "o_coins") == 455, "Frostberry Tonic costs 45 (500 -> %s)" % P(p, "o_coins"))
    sim.check(p["inv"].get("sweet_berries") == 1, "tonic gives a sweet_berries item")
    sim.check(p["effects"].get("regeneration") == 1 and p["effects"].get("resistance") == 0, "tonic applies Regeneration II + Resistance (got %s)" % p["effects"])
    sim.run_fn("grove/borea/shop/light", p)
    sim.check(P(p, "o_coins") == 395, "Frostlight Lantern Kit costs 60 (455 -> %s)" % P(p, "o_coins"))
    sim.check(p["inv"].get("lantern") == 4 and p["inv"].get("torch") == 16, "light kit gives 4 lanterns + 16 torches (got %s)" % p["inv"])
    sim.clear_log()

    sim.run_fn("grove/borea/shop/heartstone", p)
    sim.check(P(p, "o_coins") == 245 and P(p, "o_wh") == 0 and p["inv"].get("emerald") == 1, "Heartstone: -150 coins, -2 Warden's Hearts, +1 emerald (got %s/%s/%s)" % (P(p, "o_coins"), P(p, "o_wh"), p["inv"].get("emerald")))
    sim.check(P(p, "o_wkc") == 0, "Heartstone scratch flag cleared (o_wkc 0)")
    sim.clear_log()
    sim.run_fn("grove/borea/shop/heartstone", p)
    sim.check(P(p, "o_coins") == 245 and any("Not enough Warden's Hearts" in m for m in sim.msgs()) and p["inv"].get("emerald") == 1, "Heartstone refused without 2 Warden's Hearts")
    sim.clear_log()
    p["scores"]["o_wh"] = 2
    p["scores"]["o_coins"] = 149
    sim.run_fn("grove/borea/shop/heartstone", p)
    sim.check(P(p, "o_coins") == 149 and P(p, "o_wh") == 2 and any("Not enough coins" in m for m in sim.msgs()), "Heartstone refused with 149 coins (hearts kept)")
    sim.clear_log()
    sim.run_fn("grove/borea/shop/blade", p)
    sim.check(P(p, "o_coins") == 149 and any("Not enough coins" in m for m in sim.msgs()), "Rimecleaver refused at 149 coins")
    sim.check(p["mainhand"] == ("netherite_axe", 1, 0), "refused purchase leaves gear unchanged")
    sim.clear_log()
    p["scores"]["o_coins"] = 0
    sim.run_fn("grove/borea/shop/greaves", p)
    sim.run_fn("grove/borea/shop/tonic", p)
    sim.run_fn("grove/borea/shop/light", p)
    sim.check(P(p, "o_coins") == 0 and p["armor"].get("slot.armor.legs") == ("iron_leggings", 1, 0), "other goods refused at 0 coins")


def _dungeon_sim():
    sim = Sim()
    p = sim.mk_player("Nirab", [0.0, 64.0, 0.0])
    sim.tick(1)
    sim.run_fn("grove/start", p)
    p["scores"]["o_quest"] = 4
    p["scores"]["o_shards"] = 8
    p["pos"] = [25.0, 101.0, 0.0]
    sim.tick(1)
    return sim, p


def scenario_frost_dungeon():
    print("== scenario: Sunken Hall 5 rooms - packs, chests, key, door refusal, 3 waves, Varthen, final chest, leave ==")
    sim, p = _dungeon_sim()
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_quest") == 5, "hall entrance (25,101,0) moves quest 4 -> 5 (got %s)" % P(p, "o_quest"))
    sim.check(any("3 waves" in m for m in sim.msgs()), "quest-4 message explains the key, door and 3 waves")
    slow(sim)  # first slow tick inside: gates -> o_dg=1 -> dungeon activation
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_dg") == 1 and P(core, "o_dgp") == 1 and P(core, "o_dgact") == 1, "dungeon awake: o_dg=1, o_dgp=1, o_dgact=1")
    dg = _bt(sim, "orbis_dg")
    sim.check(len(dg) == 9 and sum(1 for e in dg if e["etype"] == "orbis:frost_leaper") == 6 and sum(1 for e in dg if e["etype"] == "orbis:ice_warden") == 3, "activation spawns 6 leapers + 3 wardens in the room packs (got %d, %s)" % (len(dg), [e["etype"] for e in dg]))
    sim.check(len(_bt(sim, "orbis_dp1")) == 3 and len(_bt(sim, "orbis_dp2")) == 3 and len(_bt(sim, "orbis_dkey")) == 3, "packs tagged dp1/dp2/dkey = 3 each (got %d/%d/%d)" % (len(_bt(sim, "orbis_dp1")), len(_bt(sim, "orbis_dp2")), len(_bt(sim, "orbis_dkey"))))
    sim.check(sim.world["setblocks"].get((22, 101, -11)) == "chest" and sim.world["setblocks"].get((22, 101, 11)) == "chest", "side-room chests placed in the build")
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    hud = _hud(sim)
    sim.check(hud and "Frostvault" in hud[-1] and "key room" in hud[-1], "dungeon HUD exploring line: %r" % (hud[-1] if hud else None))
    sim.check(not any("Clear the side rooms and key room" in m for m in hud), "zone-1 quest HUD does not show inside the dungeon (no overlap)")
    sim.check(P(core, "o_p1") == 3 and P(core, "o_p2") == 3 and P(core, "o_dk") == 3, "counts: p1/p2/dk = 3/3/3 (got %s/%s/%s)" % (P(core, "o_p1"), P(core, "o_p2"), P(core, "o_dk")))
    sim.check(len(sim.by_type("orbis:varthen")) == 0 and len(_bt(sim, "orbis_dadd")) == 0, "no waves and no Varthen while the door is sealed")
    sim.clear_log()

    # North side room: chest locked while pack lives, then one-time reward per player
    p["pos"] = [22.0, 101.0, -11.0]
    slow(sim)
    sim.check(P(p, "o_dc1") == 0 and P(p, "o_coins") == 20, "north chest not claimable while pack lives (dc1 %s, coins %s)" % (P(p, "o_dc1"), P(p, "o_coins")))
    _kill_tag(sim, "orbis_dp1")
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_p1") == 0, "north pack dead -> o_p1=0 (got %s)" % P(core, "o_p1"))
    sim.check(P(p, "o_dc1") == 1, "north chest claimed (o_dc1 1)")
    sim.check(P(p, "o_coins") == 45 and P(p, "o_cxp") == 1, "north chest: +25 coins +1 cxp (got +%s/+%s)" % (P(p, "o_coins") - 20, P(p, "o_cxp")))
    sim.check(p["inv"].get("golden_apple") == 1 and p["inv"].get("snowball") == 2, "north chest: golden apple + 2 Frost Mote items (got %s)" % p["inv"])
    sim.check(any("north side room" in m for m in sim.msgs()), "north chest message shown")
    sim.clear_log()
    slow(sim, 2)
    sim.check(P(p, "o_coins") == 45 and P(p, "o_dc1") == 1, "north chest cannot be claimed twice (coins still 45)")
    # South side room
    p["pos"] = [22.0, 101.0, 11.0]
    _kill_tag(sim, "orbis_dp2")
    sim.clear_log()
    slow(sim)
    sim.check(P(p, "o_dc2") == 1 and P(p, "o_coins") == 70, "south chest claimed once: +25 coins (got %s)" % P(p, "o_coins"))
    sim.check(p["inv"].get("golden_apple") == 2 and p["inv"].get("snowball") == 4, "south chest: another apple + 2 Frost Mote items (got %s)" % p["inv"])
    sim.check(P(p, "o_cxp") == 2, "two side chests -> 2 Combat XP (got %s)" % P(p, "o_cxp"))
    sim.clear_log()

    # Door refusal without the key
    p["pos"] = [28.0, 101.0, 0.0]
    p["scores"]["o_prompt"] = 0
    sim.clear_log()
    slow(sim)
    sim.check(any("Open the Arena Door" in m for m in sim.msgs()), "door prompt shown near the arena door")
    sim.check(P(p, "o_prompt") == 160, "door prompt timer set (o_prompt 160, got %s)" % P(p, "o_prompt"))
    sim.clear_log()
    sim.run_fn("grove/dungeon/door", p)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_door") == 0 and not sim.world["gate_open"], "door refused without Frost Key (door still closed)")
    sim.check(any("frozen shut" in m and "Frost Key" in m and "key room" in m for m in sim.msgs()), "door refusal names the Frost Key and key room")
    sim.check(not any("Frost Key turns" in m for m in sim.msgs()), "no door-open message without the key")
    sim.clear_log()
    slow(sim, 2)
    sim.check(len(_bt(sim, "orbis_dadd")) == 0 and P(core, "o_dwv") == 0, "no arena waves before the door opens")

    # Key room: kill the 3 guardians -> Frost Key drops to the player inside
    sim.check(len(_bt(sim, "orbis_dkey")) == 3, "key room has 3 guardians (got %d)" % len(_bt(sim, "orbis_dkey")))
    _kill_tag(sim, "orbis_dkey")
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dk") == 0, "key guardians dead -> o_dk=0")
    sim.check(P(p, "o_fkey") == 1 and p["inv"].get("iron_nugget") == 1, "Frost Key drops from the key room (o_fkey 1 + iron_nugget)")
    sim.check(any("Frost Key" in m for m in sim.msgs()), "Frost Key drop message shown")
    sim.clear_log()
    slow(sim, 2)
    sim.check(p["inv"].get("iron_nugget") == 1, "Frost Key given once (no duplicate item)")

    # Open the arena door with the key
    sim.run_fn("grove/dungeon/door", p)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_door") == 1 and sim.world["gate_open"], "door opens with the Frost Key (o_door 1, gate open)")
    sim.check(any("Frost Key turns" in m for m in sim.msgs()), "door-open message shown")
    sim.clear_log()
    sim.run_fn("grove/dungeon/door", p)
    sim.check(any("already stands open" in m for m in sim.msgs()), "open door reports already open")
    sim.clear_log()

    # Waves: 3 leapers -> 2 leapers + 1 warden -> 2 leapers + 2 wardens, wave counter in the HUD
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    adds = _bt(sim, "orbis_dadd")
    sim.check(len(adds) == 3 and all(a["etype"] == "orbis:frost_leaper" for a in adds), "wave 1: 3 Frost Leapers (got %d %s)" % (len(adds), [a["etype"] for a in adds]))
    sim.check(P(core, "o_dwv") == 1 and P(p, "o_dwk") == 1, "wave 1: o_dwv=1, o_dwk=1 (got %s/%s)" % (P(core, "o_dwv"), P(p, "o_dwk")))
    sim.check(all("orbis_dg" in a["tags"] for a in adds), "wave adds carry orbis_dg (cleared on leave)")
    hud = _hud(sim)
    sim.check(hud and "Wave 1/3" in hud[-1] and "Frostvault" in hud[-1] and "Slay the arena adds" in hud[-1], "HUD shows the wave counter (Wave 1/3): %r" % (hud[-1] if hud else None))
    sim.check(not any("Clear the side rooms and key room" in m for m in hud), "wave HUD does not overlap the zone-1 quest step")
    sim.clear_log()
    _kill_tag(sim, "orbis_dadd")
    slow(sim)
    adds = _bt(sim, "orbis_dadd")
    sim.check(len(adds) == 3 and sum(1 for a in adds if a["etype"] == "orbis:ice_warden") == 1 and sum(1 for a in adds if a["etype"] == "orbis:frost_leaper") == 2, "wave 2: 2 leapers + 1 Ice Warden (got %s)" % [a["etype"] for a in adds])
    sim.check(P(core, "o_dwv") == 2 and P(p, "o_dwk") == 2, "wave 2: o_dwv=2, o_dwk=2 (got %s/%s)" % (P(core, "o_dwv"), P(p, "o_dwk")))
    sim.check(any("Wave 2/3" in m for m in sim.msgs()), "wave 2 message shown")
    sim.clear_log()
    _kill_tag(sim, "orbis_dadd")
    slow(sim)
    adds = _bt(sim, "orbis_dadd")
    sim.check(len(adds) == 4 and sum(1 for a in adds if a["etype"] == "orbis:ice_warden") == 2 and sum(1 for a in adds if a["etype"] == "orbis:frost_leaper") == 2, "wave 3: 2 leapers + 2 Ice Wardens (got %s)" % [a["etype"] for a in adds])
    sim.check(P(core, "o_dwv") == 3 and P(p, "o_dwk") == 3, "wave 3: o_dwv=3, o_dwk=3 (got %s/%s)" % (P(core, "o_dwv"), P(p, "o_dwk")))
    sim.check(len(sim.by_type("orbis:varthen")) == 0, "Varthen still asleep during wave 3")
    sim.clear_log()
    _kill_tag(sim, "orbis_dadd")
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    boss = sim.by_type("orbis:varthen")
    sim.check(len(boss) == 1, "Varthen wakes after wave 3 (got %d)" % len(boss))
    boss = boss[0]
    sim.check(boss["pos"] == [40.0, 101.0, 0.0], "Varthen at arena centre (got %s)" % boss["pos"])
    sim.check(P(core, "o_bact") == 1 and P(core, "o_dwv") == 4 and P(core, "o_adds") == 0, "boss awake: o_bact=1, o_dwv=4, o_adds=0 (got %s/%s/%s)" % (P(core, "o_bact"), P(core, "o_dwv"), P(core, "o_adds")))
    sim.check(P(boss, "o_aoecd") == 24, "Varthen slam timer starts at 25 then ticks to 24 (got %s)" % P(boss, "o_aoecd"))
    sim.check(P(core, "o_addcd") == 69, "Varthen add timer starts at 70 then ticks to 69 (got %s)" % P(core, "o_addcd"))
    sim.check(any("Varthen awakens" in m for m in sim.msgs()), "boss wake message shown")
    hud = _hud(sim)
    sim.check(hud and "Defeat" in hud[-1] and "Varthen" in hud[-1], "dungeon HUD boss line: %r" % (hud[-1] if hud else None))
    sim.clear_log()

    # Varthen fight: slam (AoE within 5 blocks) and capped Trork Scout adds (2 every 70 slow ticks, max 4)
    p["pos"] = [39.0, 101.0, 0.0]
    hp0 = p["hp"]
    slow(sim, 23)
    sim.check(p["hp"] == hp0 and len(_hall_scouts(sim)) == 0, "no slam / adds before their timers (hp %s, hall scouts %d)" % (p["hp"], len(_hall_scouts(sim))))
    slow(sim)
    sim.check(p["hp"] == hp0 - 6, "Varthen slam hits a player within 5 blocks for 6 (hp %s -> %s)" % (hp0, p["hp"]))
    sim.check(any("slams the ground" in m for m in sim.msgs()), "slam warning shown")
    sim.check(P(boss, "o_aoecd") == 35, "slam timer resets to 35")
    sim.check(len(_hall_scouts(sim)) == 0, "no boss adds yet")
    sim.clear_log()
    slow(sim, 45)
    sim.check(len(_hall_scouts(sim)) == 2, "first boss add pair = 2 Trork Scouts in the arena (got %d)" % len(_hall_scouts(sim)))
    sim.check(P(core, "o_adds") == 2, "o_adds=2")
    slow(sim, 70)
    sim.check(len(_hall_scouts(sim)) == 4 and P(core, "o_adds") == 4, "second pair -> 4 adds, cap 4 (got %d/%s)" % (len(_hall_scouts(sim)), P(core, "o_adds")))
    slow(sim, 70)
    sim.check(len(_hall_scouts(sim)) == 4, "boss add cap respected: still 4")
    sim.clear_log()

    # Boss defeat: quest-5 reward (same values as v1.2), Warden's Heart, final chest appears
    coins_b, tokens_b, cxp_b, combat_b, wh_b = P(p, "o_coins"), P(p, "o_tokens"), P(p, "o_cxp"), P(p, "o_combat"), P(p, "o_wh")
    sim.entities.remove(boss)
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_quest") == 6, "boss dead -> quest 6 (got %s)" % P(p, "o_quest"))
    sim.check(P(p, "o_coins") == coins_b + 120 and P(p, "o_tokens") == tokens_b + 3, "boss reward: +120 coins, +3 tokens (got +%s/+%s)" % (P(p, "o_coins") - coins_b, P(p, "o_tokens") - tokens_b))
    sim.check(p["mainhand"] == ("netherite_sword", 1, 0) and p["ench"] == {"unbreaking": 3, "sharpness": 2}, "boss reward: Warden's Edge (got %s %s)" % (p["mainhand"], p["ench"]))
    sim.check(P(p, "o_wh") == wh_b + 1, "boss kill: +1 Warden's Heart for players in the hall (got +%s)" % (P(p, "o_wh") - wh_b))
    tot = cxp_b + 3
    sim.check(P(p, "o_combat") == combat_b + tot // 5 and P(p, "o_cxp") == tot % 5, "boss reward +3 cxp: combat %s -> %s, xp %s (got %s/%s)" % (combat_b, P(p, "o_combat"), P(p, "o_cxp"), P(p, "o_combat"), P(p, "o_cxp")))
    sim.check(sim.world["setblocks"].get((44, 101, 0)) == "chest", "final reward chest placed at (44,101,0)")
    sim.check(P(core, "o_bact") == 0 and P(core, "o_adds") == 0 and P(core, "o_dwv") == 5, "core after victory: o_bact=0, o_adds=0, o_dwv=5 (got %s/%s/%s)" % (P(core, "o_bact"), P(core, "o_adds"), P(core, "o_dwv")))
    sim.check(len(_hall_scouts(sim)) == 0 and len(_bt(sim, "orbis_dadd")) == 0, "leftover arena adds and scout adds killed")
    sim.check(any("Varthen has fallen" in m for m in sim.msgs()), "victory message shown")
    sim.clear_log()
    slow(sim)
    hud = _hud(sim)
    sim.check(hud and "final chest" in hud[-1], "dungeon HUD chest line: %r" % (hud[-1] if hud else None))
    sim.check(P(core, "o_dwv") == 5, "chest stays until a player claims it (dwv 5)")

    # Final chest: first clear (one-time) then re-arm
    p["pos"] = [44.0, 101.0, 0.0]
    coins_f, tokens_f, cxp_f, combat_f, wh_f = P(p, "o_coins"), P(p, "o_tokens"), P(p, "o_cxp"), P(p, "o_combat"), P(p, "o_wh")
    inv_ap, inv_sb = p["inv"].get("golden_apple", 0), p["inv"].get("snowball", 0)
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_dfc") == 1, "first clear: o_dfc=1")
    sim.check(P(p, "o_coins") == coins_f + 100 and P(p, "o_tokens") == tokens_f + 2, "first clear: +100 coins, +2 tokens (got +%s/+%s)" % (P(p, "o_coins") - coins_f, P(p, "o_tokens") - tokens_f))
    sim.check(P(p, "o_wh") == wh_f + 1, "first clear: +1 Warden's Heart (got +%s)" % (P(p, "o_wh") - wh_f))
    sim.check(p["inv"].get("golden_apple", 0) == inv_ap + 1 and p["inv"].get("snowball", 0) == inv_sb + 2, "first clear: golden apple + 2 Frost Mote items")
    tot = cxp_f + 2
    sim.check(P(p, "o_combat") == combat_f + tot // 5 and P(p, "o_cxp") == tot % 5, "first clear: +2 cxp (got combat %s, xp %s)" % (P(p, "o_combat"), P(p, "o_cxp")))
    sim.check(P(core, "o_dwv") == 1 and len(_bt(sim, "orbis_dadd")) == 3, "chest claim re-arms the arena at once: wave 1 spawns in the same tick (dwv %s, adds %d)" % (P(core, "o_dwv"), len(_bt(sim, "orbis_dadd"))))
    sim.check(sim.world["setblocks"].get((44, 101, 0)) == "air", "final chest removed after the claim")
    sim.check(any("first clear" in m for m in sim.msgs()), "first-clear message shown")
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dwv") == 1 and len(_bt(sim, "orbis_dadd")) == 3, "door still open -> wave 1 restarts after the claim (dwv %s, adds %d)" % (P(core, "o_dwv"), len(_bt(sim, "orbis_dadd"))))

    # Repeat clear: fight the 3 waves + Varthen again, then claim the smaller repeat reward
    p["pos"] = [28.0, 101.0, 0.0]
    _kill_tag(sim, "orbis_dadd")
    slow(sim)  # wave 2
    _kill_tag(sim, "orbis_dadd")
    slow(sim)  # wave 3
    _kill_tag(sim, "orbis_dadd")
    slow(sim)  # wake
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_bact") == 1 and P(core, "o_dwv") == 4 and len(sim.by_type("orbis:varthen")) == 1, "repeat run: Varthen wakes again (bact %s, dwv %s, boss %d)" % (P(core, "o_bact"), P(core, "o_dwv"), len(sim.by_type("orbis:varthen"))))
    slow(sim, 70)  # let one add pair spawn, then kill the boss
    sim.check(len(_hall_scouts(sim)) == 2, "repeat run: boss adds spawn again (got %d)" % len(_hall_scouts(sim)))
    sim.entities.remove(sim.by_type("orbis:varthen")[0])
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dwv") == 5 and sim.world["setblocks"].get((44, 101, 0)) == "chest", "repeat kill: final chest appears again (dwv %s, chest %s)" % (P(core, "o_dwv"), sim.world["setblocks"].get((44, 101, 0))))
    sim.check(P(p, "o_quest") == 6, "quest stays 6 on repeat kill")
    sim.check(len(_hall_scouts(sim)) == 0, "repeat kill clears the scout adds")
    p["pos"] = [44.0, 101.0, 0.0]
    coins_r, tokens_r, cxp_r, combat_r, wh_r = P(p, "o_coins"), P(p, "o_tokens"), P(p, "o_cxp"), P(p, "o_combat"), P(p, "o_wh")
    inv_sb = p["inv"].get("snowball", 0)
    sim.clear_log()
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_dfc") == 1, "repeat clear keeps o_dfc=1")
    sim.check(P(p, "o_coins") == coins_r + 35 and P(p, "o_tokens") == tokens_r, "repeat clear: +35 coins, no tokens (got +%s/+%s)" % (P(p, "o_coins") - coins_r, P(p, "o_tokens") - tokens_r))
    tot = cxp_r + 1
    sim.check(P(p, "o_cxp") == tot % 5 and P(p, "o_combat") == combat_r + tot // 5 and P(p, "o_wh") == wh_r, "repeat clear: +1 cxp, no Warden's Heart (got combat %s xp %s wh %s)" % (P(p, "o_combat"), P(p, "o_cxp"), P(p, "o_wh")))
    sim.check(p["inv"].get("snowball", 0) == inv_sb + 1, "repeat clear: 1 Frost Mote item")
    sim.check(any("repeat clear" in m for m in sim.msgs()), "repeat-clear message shown")
    sim.check(P(core, "o_dwv") == 1 and len(_bt(sim, "orbis_dadd")) == 3 and sim.world["setblocks"].get((44, 101, 0)) == "air", "repeat claim re-arms the arena too (dwv %s, adds %d, chest %s)" % (P(core, "o_dwv"), len(_bt(sim, "orbis_dadd")), sim.world["setblocks"].get((44, 101, 0))))

    # Leave cleanup mid-fight: mobs cleared, flags re-armed, key/chest flags kept
    slow(sim)  # door open -> wave 1 starts again
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dwv") == 1 and len(_bt(sim, "orbis_dadd")) == 3, "arena re-armed again for a leave test (dwv %s, adds %d)" % (P(core, "o_dwv"), len(_bt(sim, "orbis_dadd"))))
    p["pos"] = [0.0, 101.0, 7.0]
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(p, "o_dg") == 0 and P(core, "o_dgp") == 0, "leave: o_dg=0, o_dgp=0")
    sim.check(len(_bt(sim, "orbis_dg")) == 0 and len(_bt(sim, "orbis_dadd")) == 0, "leave: all dungeon mobs cleared (got %d/%d)" % (len(_bt(sim, "orbis_dg")), len(_bt(sim, "orbis_dadd"))))
    sim.check(P(core, "o_dwv") == 0 and P(core, "o_bact") == 0 and P(core, "o_adds") == 0 and P(core, "o_dgact") == 0, "leave: arena flags re-armed (dwv %s, bact %s, adds %s, dgact %s)" % (P(core, "o_dwv"), P(core, "o_bact"), P(core, "o_adds"), P(core, "o_dgact")))
    sim.check(P(p, "o_fkey") == 1 and P(p, "o_dc1") == 1 and P(p, "o_dc2") == 1 and P(p, "o_dfc") == 1, "leave: key + chest flags kept")
    sim.check(P(core, "o_door") == 1, "leave: opened door stays open")

    # Re-enter: packs respawn, waves restart because the door is open, no chest yet
    p["pos"] = [24.0, 101.0, 0.0]
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dgact") == 1 and len(_bt(sim, "orbis_dp1")) == 3 and len(_bt(sim, "orbis_dp2")) == 3 and len(_bt(sim, "orbis_dkey")) == 3, "re-enter: packs respawn (o_dgact %s, dp1/dp2/dkey %d/%d/%d)" % (P(core, "o_dgact"), len(_bt(sim, "orbis_dp1")), len(_bt(sim, "orbis_dp2")), len(_bt(sim, "orbis_dkey"))))
    sim.check(P(core, "o_dwv") == 0 and len(_bt(sim, "orbis_dadd")) == 0, "re-enter tick: packs are up, the wave starts on the next dungeon tick (dwv %s)" % P(core, "o_dwv"))
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dwv") == 1 and len(_bt(sim, "orbis_dadd")) == 3, "re-enter with the door open: wave 1 starts (dwv %s, adds %d)" % (P(core, "o_dwv"), len(_bt(sim, "orbis_dadd"))))
    sim.check(sim.world["setblocks"].get((44, 101, 0)) == "air", "no final chest until Varthen falls again")


def scenario_frost_dungeon_caps():
    print("== scenario: dungeon hard caps (arena adds 4 leapers + 3 wardens, whole hall 10 leapers + 6 wardens) ==")
    sim, p = _dungeon_sim()
    core = sim.by_type("orbis:core")[0]
    slow(sim)  # activation: 6 leapers + 3 wardens in the room packs
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dgact") == 1, "dungeon active")
    # Pile arena adds into the arena (tagged orbis_dadd + orbis_dg)
    for i in range(10):
        e = sim.mk_entity("orbis:frost_leaper", (40.0, 101.0, -3.0 + i * 0.5))
        e["tags"].update({"orbis_dadd", "orbis_dg"})
    for i in range(8):
        e = sim.mk_entity("orbis:ice_warden", (42.0, 101.0, -3.0 + i * 0.7))
        e["tags"].update({"orbis_dadd", "orbis_dg"})
    slow(sim)
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_dl") == 9 and P(core, "o_di") == 7, "first slow tick culls one leaper and one warden (dl %s, di %s)" % (P(core, "o_dl"), P(core, "o_di")))
    slow(sim, 15)
    core = sim.by_type("orbis:core")[0]
    dl = len([e for e in _bt(sim, "orbis_dadd") if e["etype"] == "orbis:frost_leaper"])
    di = len([e for e in _bt(sim, "orbis_dadd") if e["etype"] == "orbis:ice_warden"])
    sim.check(dl <= 4 and di <= 3, "arena add caps enforced: <=4 leapers, <=3 wardens (got %d/%d)" % (dl, di))
    sim.check(P(core, "o_dl") == dl and P(core, "o_di") == di, "core arena counts match live tagged adds (%s/%s vs %d/%d)" % (P(core, "o_dl"), P(core, "o_di"), dl, di))
    dpl = len([e for e in _bt(sim, "orbis_dg") if e["etype"] == "orbis:frost_leaper"])
    dpi = len([e for e in _bt(sim, "orbis_dg") if e["etype"] == "orbis:ice_warden"])
    sim.check(dpl <= 10 and dpi <= 6, "whole-hall caps enforced: <=10 leapers, <=6 wardens (got %d/%d)" % (dpl, dpi))
    sim.check(P(core, "o_dpl") == dpl and P(core, "o_dpi") == dpi, "core o_dpl/o_dpi match live tagged hall mobs (%s/%s vs %d/%d)" % (P(core, "o_dpl"), P(core, "o_dpi"), dpl, dpi))


def scenario_frost_all():
    scenario_frost_travel_gates()
    scenario_frost_yrsa_chain()
    scenario_frost_borea_mobs()
    scenario_frost_trader()
    scenario_frost_dungeon()
    scenario_frost_dungeon_caps()
