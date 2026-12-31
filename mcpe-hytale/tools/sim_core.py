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
        self.world = {"gate_open": False, "boss_summoned": 0, "sgate_open": False, "wyrm_summoned": 0, "commands": 0,
                      "setblocks": {}, "fills": [], "blocks": {}}
        self.errors = []
        self.fn_calls = {}
        self.depth = 0
        ALL_SIMS.append(self)

    def mk_player(self, name="Nirab", pos=(0, 64, 0)):
        p = {"etype": "player", "name": name, "pos": list(pos), "scores": {}, "tags": set(),
             "hp": 20.0, "mainhand": None, "ench": {}, "inv": {}, "effects": {}, "armor": {}}
        self.entities.append(p)
        return p

    def mk_entity(self, etype, pos):
        short = etype.split(":")[1]
        e = {"etype": etype, "name": etype, "pos": [float(v) for v in pos], "scores": {}, "tags": set(),
             "hp": float(HP.get(short, 20)), "effects": {}, "armor": {}}
        self.entities.append(e)
        return e

    def by_type(self, etype):
        return [e for e in self.entities if e["etype"] == etype]

    def block_at(self, x, y, z):
        """Block name at an integer position (v1.4: fill/setblock are tracked; air is the default)."""
        return self.world["blocks"].get((int(x), int(y), int(z)), "air")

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
        ents = [e for e in self.entities if self.sel_match(e, sel, ctx)]
        m = V.SEL_RE.match(sel)
        c = None
        origin = list(ctx["pos"])
        if m and m.group(2):
            for a in V.split_top(m.group(2), ","):
                if a.startswith("c="):
                    c = int(a[2:])
                elif a.startswith("x="):
                    origin[0] = float(a[2:])
                elif a.startswith("y="):
                    origin[1] = float(a[2:])
                elif a.startswith("z="):
                    origin[2] = float(a[2:])
        if c is not None:
            def dist(e):
                p = e["pos"]
                return (p[0] - origin[0]) ** 2 + (p[1] - origin[1]) ** 2 + (p[2] - origin[2]) ** 2
            ents.sort(key=dist)
            ents = ents[:c] if c >= 0 else ents[c:]
        return ents

    def run_fn(self, name, player=None, ctx=None):
        if name not in self.funcs:
            self.errors.append("missing function " + name)
            return
        self.fn_calls[name] = self.fn_calls.get(name, 0) + 1
        if self.depth > 8:
            self.errors.append("function recursion too deep: " + name)
            return
        if ctx is None:
            ctx = {"executor": player, "pos": list(player["pos"]) if player else [0.0, 0.0, 0.0]}
        self.depth += 1
        try:
            for line in self.funcs[name]:
                self.run_cmd(line, ctx)
        finally:
            self.depth -= 1

    def tick(self, n=1):
        for _ in range(n):
            self.run_fn("grove/tick")

    def run_cmd(self, line, ctx):
        self.world["commands"] += 1
        if self.world["commands"] > 2500000:
            raise RuntimeError("command runaway")
        toks = V.split_tokens(line)
        if not toks:
            return
        cmd = toks[0]
        if cmd == "execute":
            # v1.4: old-style block check: execute <sel> <x> <y> <z> detect <bx> <by> <bz> <block> <data> <cmd>
            md = re.match(r"^execute (\S+) (\S+) (\S+) (\S+) detect (\S+) (\S+) (\S+) (\S+) (\S+) (.+)$", line)
            if md:
                block = self.block_at(md.group(5), md.group(6), md.group(7))
                if block == md.group(8):
                    for e in self.select(md.group(1), ctx):
                        self.run_cmd(md.group(10), {"executor": e, "pos": list(e["pos"])})
                return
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
                    e.setdefault("effects", {})[eff] = amp
                    if len(toks) > 3 and toks[3].isdigit():
                        e.setdefault("durations", {})[eff] = int(toks[3])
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
                if toks[3].startswith("slot.armor."):
                    e.setdefault("armor", {})[toks[3]] = (toks[5], int(toks[6]), int(toks[7]))
                else:
                    e["mainhand"] = (toks[5], int(toks[6]), int(toks[7]))
                    e["ench"] = {}
            return
        if cmd == "function":
            self.run_fn(toks[1], None, ctx)
            return
        if cmd == "summon":
            e = self.mk_entity(toks[1], (float(toks[2]), float(toks[3]), float(toks[4])))
            if toks[1] == "orbis:varthen":
                self.world["boss_summoned"] += 1
            if toks[1] == "orbis:sand_wyrm":
                self.world["wyrm_summoned"] += 1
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
            self.world["fills"].append((x1, y1, z1, x2, y2, z2, block))
            # v1.4: track the block world so detect checks behave like in game
            for bx in range(min(x1, x2), max(x1, x2) + 1):
                for by in range(min(y1, y2), max(y1, y2) + 1):
                    for bz in range(min(z1, z2), max(z1, z2) + 1):
                        if block == "air":
                            self.world["blocks"].pop((bx, by, bz), None)
                        else:
                            self.world["blocks"][(bx, by, bz)] = block
            if x1 == x2 == 30 and (y1, y2, z1, z2) == (101, 102, -1, 1):
                if block == "air":
                    self.world["gate_open"] = True
                elif block == "stonebrick":
                    self.world["gate_open"] = False
            if x1 == x2 == 108 and (y1, y2, z1, z2) == (101, 102, -1, 1):
                if block == "air":
                    self.world["sgate_open"] = True
                elif block.startswith("sandstone"):
                    self.world["sgate_open"] = False
            return
        if cmd == "setblock":
            key = (int(toks[1]), int(toks[2]), int(toks[3]))
            self.world["setblocks"][key] = toks[4]
            if toks[4] == "air":
                self.world["blocks"].pop(key, None)
            else:
                self.world["blocks"][key] = toks[4]
            return
        if cmd in ("gamerule", "difficulty", "time", "weather", "setworldspawn"):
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
