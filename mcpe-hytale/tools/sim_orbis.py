#!/usr/bin/env python3
"""Headless logic simulator for Orbis Grove functions (dev test harness, not part of the addon).
Simulates the subset of 1.18.12 commands the pack uses and drives the quest chain,
shop, skills, mining, boss fight and reset. It is a logic check only - not MCPE."""
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import validate_orbis as V  # noqa: E402
import orbis_defs as D  # noqa: E402

FUNC_DIR = os.path.join(os.path.dirname(HERE), "build", "OrbisGrove_BP", "functions")

ALL_SIMS = []

HP = {e["short"]: e["hp"] for e in D.ENTITIES}
FAM = {e["id"]: set(e["families"]) for e in D.ENTITIES}


def load_funcs():
    funcs = {}
    for base, _d, files in os.walk(FUNC_DIR):
        for fn in files:
            if fn.endswith(".mcfunction"):
                p = os.path.join(base, fn)
                rel = os.path.relpath(p, FUNC_DIR).replace(os.sep, "/")[:-len(".mcfunction")]
                with open(p, encoding="utf-8") as f:
                    funcs[rel] = [l.strip() for l in f.read().splitlines() if l.strip() and not l.strip().startswith("#")]
    return funcs


class Sim:
    def __init__(self):
        self.funcs = load_funcs()
        self.entities = []
        self.objectives = set()
        self.log = []
        self.world = {"gate_open": False, "boss_summoned": 0, "commands": 0}
        self.errors = []
        ALL_SIMS.append(self)

    def mk_player(self, name="Nirab", pos=(0, 64, 0)):
        p = {"etype": "player", "name": name, "pos": list(pos), "scores": {}, "tags": set(),
             "hp": 20.0, "mainhand": None, "ench": {}, "inv": {}, "effects": {}}
        self.entities.append(p)
        return p

    def mk_entity(self, etype, pos):
        short = etype.split(":")[1]
        e = {"etype": etype, "name": etype, "pos": [float(v) for v in pos], "scores": {}, "tags": set(),
             "hp": float(HP.get(short, 20))}
        self.entities.append(e)
        return e

    def by_type(self, etype):
        return [e for e in self.entities if e["etype"] == etype]

    def msgs(self):
        return [m[1] for m in self.log]

    def clear_log(self):
        self.log = []

    def sel_match(self, e, sel, ctx):
        m = V.SEL_RE.match(sel)
        if not m:
            return False
        kind, body = m.group(1), m.group(2)
        if kind == "s":
            if e is not ctx.get("executor"):
                return False
        elif kind == "a":
            if e["etype"] != "player":
                return False
        elif kind == "p":
            return False
        elif kind == "e":
            if e["etype"] == "player":
                return False
        if not body:
            return True
        origin = list(ctx["pos"])
        dist_req = []
        for a in V.split_top(body, ","):
            if "=" not in a:
                return False
            k, v = a.split("=", 1)
            if k == "scores":
                for pair in V.split_top(v[1:-1], ","):
                    o, rng = pair.split("=", 1)
                    if o not in self.objectives or o not in e["scores"]:
                        return False
                    val = e["scores"][o]
                    if ".." in rng:
                        lo, hi = rng.split("..")
                        if lo and val < int(lo):
                            return False
                        if hi and val > int(hi):
                            return False
                    elif val != int(rng):
                        return False
            elif k == "tag":
                neg = v.startswith("!")
                v2 = v[1:] if neg else v
                if (v2 in e["tags"]) == neg:
                    return False
            elif k == "type":
                neg = v.startswith("!")
                v2 = v[1:] if neg else v
                if (e["etype"] == v2) == neg:
                    return False
            elif k == "family":
                neg = v.startswith("!")
                v2 = v[1:] if neg else v
                fam = set(FAM.get(e["etype"], set()))
                if e["etype"] == "player":
                    fam = {"player", "mob"}
                if (v2 in fam) == neg:
                    return False
            elif k in ("x", "y", "z"):
                origin["xyz".index(k)] = float(v)
            elif k in ("r", "rm"):
                dist_req.append((k, float(v)))
        for k, v in dist_req:
            dx = e["pos"][0] - origin[0]
            dy = e["pos"][1] - origin[1]
            dz = e["pos"][2] - origin[2]
            dist = math.sqrt(dx * dx + dy * dy + dz * dz)
            if k == "r" and dist > v + 1e-6:
                return False
            if k == "rm" and dist < v - 1e-6:
                return False
        return True

    def select(self, sel, ctx):
        return [e for e in self.entities if self.sel_match(e, sel, ctx)]

    def run_fn(self, name, player=None):
        if name not in self.funcs:
            self.errors.append("missing function " + name)
            return
        ctx = {"executor": player, "pos": list(player["pos"]) if player else [0.0, 0.0, 0.0]}
        for line in self.funcs[name]:
            self.run_cmd(line, ctx)

    def tick(self, n=1):
        for _ in range(n):
            self.run_fn("grove/tick")

    def run_cmd(self, line, ctx):
        self.world["commands"] += 1
        if self.world["commands"] > 400000:
            raise RuntimeError("command runaway")
        toks = V.split_tokens(line)
        if not toks:
            return
        cmd = toks[0]
        if cmd == "execute":
            m = re.match(r"^execute (\S+) (\S+) (\S+) (\S+) (.+)$", line)
            if not m:
                self.errors.append("bad execute: " + line[:80])
                return
            for e in self.select(m.group(1), ctx):
                self.run_cmd(m.group(5), {"executor": e, "pos": list(e["pos"])})
            return
        if cmd == "scoreboard":
            return self.cmd_scoreboard(toks, ctx)
        if cmd == "tag":
            for e in self.select(toks[1], ctx):
                if toks[2] == "add":
                    e["tags"].add(toks[3])
                else:
                    e["tags"].discard(toks[3])
            return
        if cmd == "tellraw":
            parts = line.split(None, 2)
            js = json.loads(parts[2])
            for e in self.select(toks[1], ctx):
                text = ""
                for el in js["rawtext"]:
                    if "text" in el:
                        text += el["text"]
                    elif "score" in el:
                        text += str(e["scores"].get(el["score"]["objective"], 0))
                self.log.append((e["name"], text))
            return
        if cmd == "titleraw":
            parts = line.split(None, 3)
            js = json.loads(parts[3])
            for e in self.select(toks[1], ctx):
                text = ""
                for el in js["rawtext"]:
                    if "text" in el:
                        text += el["text"]
                    elif "score" in el:
                        text += str(e["scores"].get(el["score"]["objective"], 0))
                self.log.append((e["name"], "[HUD %s] %s" % (toks[2], text)))
            return
        if cmd == "title":
            self.log.append(("title", "[%s] %s" % (toks[2], line.split(None, 3)[3])))
            return
        if cmd in ("playsound", "particle"):
            return
        if cmd == "effect":
            eff = toks[2]
            amp = int(toks[4]) if len(toks) > 4 else 0
            for e in self.select(toks[1], ctx):
                if eff == "instant_damage":
                    dmg = 6 * (2 ** amp)
                    e["hp"] -= dmg
                    if e["etype"] != "player" and e["hp"] <= 0:
                        self.entities.remove(e)
                elif eff == "instant_health":
                    if e["etype"] == "player":
                        e["hp"] = min(20.0, e["hp"] + 4 * (2 ** amp))
                        e["effects"]["instant_health"] = amp
                else:
                    if e["etype"] == "player":
                        e["effects"][eff] = amp
            return
        if cmd == "enchant":
            for e in self.select(toks[1], ctx):
                e["ench"][toks[2]] = int(toks[3]) if len(toks) > 3 else 1
            return
        if cmd == "give":
            for e in self.select(toks[1], ctx):
                amt = int(toks[3]) if len(toks) > 3 else 1
                e["inv"][toks[2]] = e["inv"].get(toks[2], 0) + amt
            return
        if cmd == "replaceitem":
            for e in self.select(toks[2], ctx):
                e["mainhand"] = (toks[5], int(toks[6]), int(toks[7]))
                e["ench"] = {}
            return
        if cmd == "summon":
            e = self.mk_entity(toks[1], (float(toks[2]), float(toks[3]), float(toks[4])))
            if toks[1] == "orbis:varthen":
                self.world["boss_summoned"] += 1
            return
        if cmd == "kill":
            for e in self.select(toks[1], ctx):
                if e["etype"] != "player":
                    self.entities.remove(e)
            return
        if cmd == "tp":
            for e in self.select(toks[1], ctx):
                e["pos"] = [float(toks[2]), float(toks[3]), float(toks[4])]
            return
        if cmd == "fill":
            x1, y1, z1, x2, y2, z2 = [int(t) for t in toks[1:7]]
            block = toks[7]
            if x1 == x2 == 30 and (y1, y2, z1, z2) == (101, 102, -1, 1):
                if block == "air":
                    self.world["gate_open"] = True
                elif block == "stonebrick":
                    self.world["gate_open"] = False
            return
        if cmd in ("setblock", "gamerule", "difficulty", "time", "weather", "setworldspawn"):
            return
        self.errors.append("unhandled command: " + cmd)

    def cmd_scoreboard(self, toks, ctx):
        if toks[1] == "objectives":
            if toks[2] == "add" and toks[4] == "dummy":
                self.objectives.add(toks[3])
            return
        if toks[1] == "players":
            sub = toks[2]
            if sub in ("set", "add", "remove"):
                obj = toks[4]
                if obj not in self.objectives:
                    return
                n = int(toks[5])
                for e in self.select(toks[3], ctx):
                    cur = e["scores"].get(obj, 0)
                    e["scores"][obj] = n if sub == "set" else (cur + n if sub == "add" else cur - n)
                return
            if sub == "operation":
                obj = toks[4]
                if obj not in self.objectives:
                    return
                srcs = self.select(toks[6], ctx)
                if not srcs:
                    return
                sval = srcs[0]["scores"].get(toks[7], 0)
                for e in self.select(toks[3], ctx):
                    cur = e["scores"].get(obj, 0)
                    if toks[5] == "=":
                        e["scores"][obj] = sval
                    elif toks[5] == "+=":
                        e["scores"][obj] = cur + sval
                    elif toks[5] == "-=":
                        e["scores"][obj] = cur - sval
                return
        self.errors.append("unhandled scoreboard: " + " ".join(toks[:4]))

    def kill_one(self, etype):
        lst = self.by_type(etype)
        assert lst, "no %s alive" % etype
        self.entities.remove(lst[0])

    def check(self, cond, msg):
        if not cond:
            self.errors.append("CHECK FAILED: " + msg)
            print("  FAIL:", msg)
        return cond


def P(p, obj):
    return p["scores"].get(obj)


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
    sim.check(P(p, "o_quest") == 5, "hall trigger -> quest 5 (got %s)" % P(p, "o_quest"))
    sim.check(sim.world["gate_open"], "gate opened")
    sim.check(len(sim.by_type("orbis:varthen")) == 1, "boss summoned")
    core = sim.by_type("orbis:core")[0]
    sim.check(P(core, "o_bact") == 1 and P(core, "o_breq") == 0, "core bact=1 breq=0")
    boss = sim.by_type("orbis:varthen")[0]
    sim.check(P(boss, "o_aoecd") == 99, "boss aoe cd initialised to 100 then ticked to 99 (got %s)" % P(boss, "o_aoecd"))
    sim.clear_log()

    p["pos"] = [39.0, 101.0, 0.0]
    hp0 = p["hp"]
    sim.tick(100)
    sim.check(p["hp"] == hp0 - 6, "boss AoE dealt 6 to player within 5 blocks (hp %s -> %s)" % (hp0, p["hp"]))
    sim.check(any("slams the ground" in m for m in sim.msgs()), "AoE warning message shown")
    sim.check(P(boss, "o_aoecd") == 139, "aoe cd reset to 140 then ticked to 139 (got %s)" % P(boss, "o_aoecd"))
    sim.check(len(sim.by_type("orbis:trork_scout")) == 0, "no adds yet at tick 100")
    hp1 = p["hp"]
    sim.tick(140)
    sim.check(p["hp"] == hp1 - 6, "second AoE after 140 ticks (hp %s -> %s)" % (hp1, p["hp"]))

    sim.tick(300)
    adds = len(sim.by_type("orbis:trork_scout"))
    sim.check(adds == 2, "first add wave = 2 scouts (got %d)" % adds)
    sim.check(P(core, "o_adds") == 2, "core adds = 2 (got %s)" % P(core, "o_adds"))
    sim.tick(280)
    sim.check(len(sim.by_type("orbis:trork_scout")) == 4, "second add wave -> 4 scouts (got %d)" % len(sim.by_type("orbis:trork_scout")))
    sim.check(P(core, "o_adds") == 4, "core adds = 4")
    sim.tick(280)
    sim.check(len(sim.by_type("orbis:trork_scout")) == 4, "add cap respected (still 4)")

    sim.entities.remove(boss)
    sim.clear_log()
    sim.tick(6)
    sim.check(P(p, "o_quest") == 6, "boss dead -> quest 6 (got %s)" % P(p, "o_quest"))
    sim.check(P(p, "o_coins") == 200, "boss reward coins 200 (got %s)" % P(p, "o_coins"))
    sim.check(P(p, "o_tokens") == 5, "boss reward tokens 5 (got %s)" % P(p, "o_tokens"))
    sim.check(p["mainhand"] == ("netherite_sword", 1, 0) and p["ench"].get("unbreaking") == 3 and p["ench"].get("sharpness") == 2,
              "boss reward: Warden's Edge (got %s %s)" % (p["mainhand"], p["ench"]))
    sim.check(len(sim.by_type("orbis:trork_scout")) == 0, "leftover arena adds killed")
    sim.check(P(core, "o_bact") == 0 and P(core, "o_adds") == 0, "core bact=0 adds=0 after victory")
    sim.check(P(p, "o_combat") == 3 and P(p, "o_cxp") == 2, "boss +3 cxp -> combat 3, cxp 2 (got %s/%s)" % (P(p, "o_combat"), P(p, "o_cxp")))
    sim.check(any("Varthen has fallen" in m for m in sim.msgs()), "victory message shown")
    sim.clear_log()
    sim.tick(10)
    hud = [m for m in sim.msgs() if "[HUD actionbar]" in m]
    sim.check(hud and "Grove saved" in hud[-1], "HUD quest 6 text")
    sim.check(not any("Varthen, Grove Warden" in m and "BOSS" in m for m in sim.msgs()), "boss banner gone after victory")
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
               "grove/npc/scout", "grove/npc/elder_accept", "grove/skills/boon", "grove/skills/slam"):
        sim.run_fn(fn, p)
    print("  main scenario done; commands: %d" % sim.world["commands"])
    return sim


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


def main():
    scenario_main()
    scenario_rearm_and_reset()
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
