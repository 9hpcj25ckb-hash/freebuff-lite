"""Orbis Grove - static validator, part 2: scoreboard, function, RP, BP, loot and zip checks, plus CLI.

Constants and the RP/BP checks live in validate_orbis_c.py; part 1 (base helpers and the first
Validator methods) lives in validate_orbis.py; this module is the validator entry point used by
build_orbis.py (python3 mcpe-hytale/tools/validate_orbis_b.py).
"""
from validate_orbis import *  # noqa: F401,F403
from validate_orbis_c import *  # noqa: F401,F403
from validate_orbis_c import _ValidatorMix


class Validator(_ValidatorMix, Validator):  # noqa: F811
    def check_scoreboard(self, toks, where):
        if len(toks) >= 5 and toks[1] == "objectives" and toks[2] == "add":
            if toks[3] not in D.OBJECTIVES:
                self.err("%s: objective %r not declared in OBJECTIVES" % (where, toks[3]))
            if len(toks) < 5 or toks[4] != "dummy":
                self.err("%s: only dummy objectives are valid in 1.18.12" % where)
            return
        if len(toks) >= 6 and toks[1] == "players":
            sub = toks[2]
            if sub in ("set", "add", "remove"):
                if len(toks) != 6:
                    self.err("%s: scoreboard players %s needs <target> <objective> <count>" % (where, sub))
                    return
                self.need_selector(toks[3], where)
                if toks[4] not in D.OBJECTIVES:
                    self.err("%s: unknown objective %r" % (where, toks[4]))
                if not INT_RE.match(toks[5]):
                    self.err("%s: bad score count %r" % (where, toks[5]))
                return
            if sub == "operation":
                if len(toks) != 8:
                    self.err("%s: scoreboard players operation needs 8 tokens" % where)
                    return
                self.need_selector(toks[3], where)
                if toks[4] not in D.OBJECTIVES:
                    self.err("%s: unknown objective %r" % (where, toks[4]))
                if toks[5] not in ("=", "+=", "-=", "*=", "/=", "%=", "><", "<", ">"):
                    self.err("%s: bad operation %r" % (where, toks[5]))
                self.need_selector(toks[6], where)
                if toks[7] not in D.OBJECTIVES:
                    self.err("%s: unknown objective %r" % (where, toks[7]))
                return
        self.err("%s: unsupported scoreboard form: %s" % (where, " ".join(toks[:4])))

    # ---------------------------------------------------------------- functions
    def check_functions(self):
        fdir = os.path.join(self.bp, "functions")
        files = [p for p in self.walk(fdir) if p.endswith(".mcfunction")] if os.path.isdir(fdir) else []
        for p in files:
            rel = os.path.relpath(p, fdir).replace(os.sep, "/")
            self.funcs.add(rel[:-len(".mcfunction")])
        self.stats["functions"] = len(files)
        if not files:
            self.err("no .mcfunction files found in BP/functions")
            return
        lines_total = 0
        for p in files:
            rel = os.path.relpath(p, fdir).replace(os.sep, "/")
            with open(p, "r", encoding="utf-8") as f:
                lines = f.read().splitlines()
            for i, line in enumerate(lines, 1):
                if not line.strip() or line.lstrip().startswith("#"):
                    continue
                lines_total += 1
                if "\t" in line:
                    self.err("%s:%d: tab character in command" % (rel, i))
                where = "%s:%d" % (rel, i)
                self.check_cmd(line.strip(), where)
        self.stats["command_lines"] = lines_total
        tick_src = os.path.join(fdir, "grove", "tick.mcfunction")
        if os.path.exists(tick_src):
            with open(tick_src, "r", encoding="utf-8") as f:
                tick_lines = [l for l in f.read().splitlines() if l.strip() and not l.lstrip().startswith("#")]
            self.stats["tick_command_lines"] = len(tick_lines)
            if len(tick_lines) > TICK_LINE_BUDGET:
                self.err("grove/tick has %d command lines; budget is %d (same as v1)" % (len(tick_lines), TICK_LINE_BUDGET))
            # Lines that execute every tick do NOT carry the slow-clock selector matching o_slow=4.
            slow = [l for l in tick_lines if "scores={o_slow=4" in l]
            every = [l for l in tick_lines if "scores={o_slow=4" not in l]
            self.stats["tick_every_tick_lines"] = len(every)
            self.stats["tick_slow_lines"] = len(slow)
            if len(every) > TICK_EVERY_TICK_BUDGET:
                self.err("grove/tick has %d every-tick lines; budget is %d (v1.1)" % (len(every), TICK_EVERY_TICK_BUDGET))
            # ---- v1.3 sleep gates: static checks (zone 2 = o_z2/o_zp, zone 3 = o_z3/o_z3p, dungeon = o_dg/o_dgp) ----
            call = "execute @e[type=orbis:core,scores={o_slow=4}] ~ ~ ~ function grove/gates"
            if tick_lines.count(call) != 1:
                self.err("grove/tick must call grove/gates exactly once through the slow-gated core line: %s" % call)
            for l in tick_lines:
                for tok in ("o_z2 1", "o_z3 1", "o_dg 1"):
                    if tok in l:
                        self.err("grove/tick must not compute the sleep gates itself (found %r); grove/gates owns them" % tok)
            if any(l.startswith("tag ") or "tag @a" in l for l in tick_lines if "orbis_in_sands" in l):
                self.err("unexpected orbis_in_sands tag handling in grove/tick (zone 2 must stay score-gated)")
        gates_src = os.path.join(fdir, "grove", "gates.mcfunction")
        if os.path.exists(gates_src):
            with open(gates_src, "r", encoding="utf-8") as f:
                gate_lines = [l for l in f.read().splitlines() if l.strip() and not l.lstrip().startswith("#")]
            self.stats["gates_lines"] = len(gate_lines)
            if any("o_slow" in l for l in gate_lines):
                self.err("grove/gates must not re-check the slow clock (it is only called on slow ticks)")
            for need in (
                "execute @a[scores={o_on=1}] ~ ~ ~ scoreboard players set @s o_z2 0",
                "scoreboard players set @a[scores={o_on=1},x=86,y=101,z=0,r=38] o_z2 1",
                "execute @a[scores={o_on=1}] ~ ~ ~ scoreboard players set @s o_z3 0",
                "scoreboard players set @a[scores={o_on=1},x=0,y=101,z=-52,r=34] o_z3 1",
                "execute @a[scores={o_on=1}] ~ ~ ~ scoreboard players set @s o_dg 0",
                "scoreboard players set @a[scores={o_on=1},x=34,y=101,z=0,r=22] o_dg 1",
                "scoreboard players set @s o_zp 0",
                "execute @a[scores={o_on=1,o_z2=1}] ~ ~ ~ scoreboard players set @e[type=orbis:core] o_zp 1",
                "scoreboard players set @s o_z3p 0",
                "execute @a[scores={o_on=1,o_z3=1}] ~ ~ ~ scoreboard players set @e[type=orbis:core] o_z3p 1",
                "scoreboard players set @s o_dgp 0",
                "execute @a[scores={o_on=1,o_dg=1}] ~ ~ ~ scoreboard players set @e[type=orbis:core] o_dgp 1",
                "execute @s[scores={o_zp=1}] ~ ~ ~ function grove/sands/tick",
                "execute @s[scores={o_z3p=1}] ~ ~ ~ function grove/borea/tick",
                "execute @s[scores={o_dgp=1}] ~ ~ ~ function grove/dungeon/tick",
            ):
                if gate_lines.count(need) != 1:
                    self.err("grove/gates gate line missing or duplicated: %r" % need)
            for l in gate_lines:
                for flag, pos in (("o_z2 1", "x=86,y=101,z=0,r=38"), ("o_z3 1", "x=0,y=101,z=-52,r=34"), ("o_dg 1", "x=34,y=101,z=0,r=22")):
                    if flag in l and pos not in l and "scoreboard players set @a" in l:
                        self.err("%s is only allowed from its own position check (%s): %s" % (flag, pos, l[:90]))
                for flag, obj in (("o_zp 1", "o_z2=1"), ("o_z3p 1", "o_z3=1"), ("o_dgp 1", "o_dg=1")):
                    if ("scoreboard players set @e[type=orbis:core] %s" % flag) in l and obj not in l:
                        self.err("%s must be derived only from its own player flag %s: %s" % (flag, obj, l[:90]))
                if "o_z2 1" in l and "o_z3=1" in l:
                    self.err("zone-2 flag must not depend on zone 3: %s" % l[:90])
                if "o_z3 1" in l and "o_z2=1" in l:
                    self.err("zone-3 flag must not depend on zone 2: %s" % l[:90])
                if "o_dg 1" in l and ("o_z2=1" in l or "o_z3=1" in l):
                    self.err("dungeon flag must not depend on a zone flag: %s" % l[:90])
        else:
            self.err("BP/functions/grove/gates.mcfunction missing (zone 2 / zone 3 / dungeon sleep gates)")
        # ---- nested function policy ----
        # ---- nested function policy ----
        # grove/tick -> grove/gates (slow-gated core line) -> grove/sands/tick | grove/borea/tick | grove/dungeon/tick (flag-gated)
        # zone ticks may only call their own subtree.
        for where, line, target in self.fn_calls:
            fn = where.split(":")[0]
            if fn.endswith(".mcfunction"):
                fn = fn[:-len(".mcfunction")]
            if target not in self.funcs:
                self.err("%s: function call to unknown function %r" % (where, target))
                continue
            if fn == "grove/tick":
                if target != "grove/gates":
                    self.err("%s: grove/tick may only call grove/gates (zone ticks hang off grove/gates)" % where)
                if "o_slow=4" not in line or "execute @e[type=orbis:core" not in line:
                    self.err("%s: tick->gates call must be slow-gated on the Grove Core (o_slow=4)" % where)
            elif fn == "grove/gates":
                gates_map = {"grove/sands/tick": "o_zp=1", "grove/borea/tick": "o_z3p=1", "grove/dungeon/tick": "o_dgp=1"}
                if target not in gates_map:
                    self.err("%s: grove/gates may only call grove/sands/tick, grove/borea/tick and grove/dungeon/tick" % where)
                elif gates_map[target] not in line or not line.startswith("execute @s[scores={"):
                    self.err("%s: gates->%s call must be flag-gated on the core (%s): %s" % (where, target, gates_map[target], line[:90]))
                elif any(other in line for other in gates_map.values() if other != gates_map[target]):
                    self.err("%s: gates->%s call must not depend on another zone flag: %s" % (where, target, line[:90]))
            elif fn == "grove/sands/tick":
                if not target.startswith("grove/sands/"):
                    self.err("%s: grove/sands/tick may only call grove/sands/* functions" % where)
            elif fn == "grove/borea/tick":
                if not target.startswith("grove/borea/"):
                    self.err("%s: grove/borea/tick may only call grove/borea/* functions" % where)
            elif fn == "grove/dungeon/tick":
                if not target.startswith("grove/dungeon/"):
                    self.err("%s: grove/dungeon/tick may only call grove/dungeon/* functions" % where)
            else:
                self.err("%s: nested /function is only allowed in grove/tick, grove/gates, grove/sands/tick, grove/borea/tick and grove/dungeon/tick" % where)
        sands_src = os.path.join(fdir, "grove", "sands", "tick.mcfunction")
        if os.path.exists(sands_src):
            with open(sands_src, "r", encoding="utf-8") as f:
                sands_lines = [l for l in f.read().splitlines() if l.strip() and not l.lstrip().startswith("#")]
            self.stats["sands_tick_lines"] = len(sands_lines)
            if any("o_slow" in l for l in sands_lines):
                self.err("grove/sands/tick must not re-check the slow clock (it is only called on slow ticks)")
        else:
            self.err("BP/functions/grove/sands/tick.mcfunction missing (zone-2 slow tick)")
        for key, rel in (("borea_tick_lines", "grove/borea/tick"), ("dungeon_tick_lines", "grove/dungeon/tick")):
            src = os.path.join(fdir, rel + ".mcfunction")
            if os.path.exists(src):
                with open(src, "r", encoding="utf-8") as f:
                    zlines = [l for l in f.read().splitlines() if l.strip() and not l.lstrip().startswith("#")]
                self.stats[key] = len(zlines)
                if any("o_slow" in l for l in zlines):
                    self.err("%s must not re-check the slow clock (it is only called on slow ticks)" % rel)
                if not zlines:
                    self.err("%s is empty" % rel)
            else:
                self.err("BP/functions/%s.mcfunction missing" % rel)
        tick_path = os.path.join(fdir, "tick.json")
        if tick_path not in self.json_docs:
            self.err("BP/functions/tick.json missing or invalid")
        else:
            vals = self.json_docs[tick_path].get("values")
            if not isinstance(vals, list) or not vals:
                self.err("tick.json must have a non-empty values list")
            else:
                if vals != ["grove/tick"]:
                    self.err("tick.json must list only grove/tick (zone work hangs off its slow-gated gates call): got %r" % (vals,))
                for v in vals:
                    if v not in self.funcs:
                        self.err("tick.json references missing function %r" % v)
        self.stats["used_commands"] = sorted(self.used_commands)

    # --------------------------------------------------------------------- RP
    def check_loot(self, doc, where):
        pools = doc.get("pools")
        if not isinstance(pools, list) or not pools:
            self.err("%s: loot table needs a non-empty pools list" % where)
            return
        for pool in pools:
            if not isinstance(pool.get("rolls"), int) or pool["rolls"] < 1:
                self.err("%s: loot pool rolls must be a positive integer" % where)
            entries = pool.get("entries")
            if not isinstance(entries, list) or not entries:
                self.err("%s: loot pool needs entries" % where)
                continue
            for e in entries:
                if e.get("type") == "item":
                    name = e.get("name", "")
                    if not name.startswith("minecraft:") or name.split(":", 1)[1] not in D.LOOT_ITEM_IDS:
                        self.err("%s: loot item %r not whitelisted" % (where, name))
                    if not isinstance(e.get("weight", 1), int):
                        self.err("%s: loot entry weight must be an integer" % where)
                    for fn in e.get("functions", []):
                        if fn.get("function") == "set_count":
                            cnt = fn.get("count", {})
                            if not (isinstance(cnt.get("min"), int) and isinstance(cnt.get("max"), int)
                                    and 1 <= cnt["min"] <= cnt["max"]):
                                self.err("%s: bad set_count range %r" % (where, cnt))
                        else:
                            self.err("%s: unexpected loot function %r" % (where, fn.get("function")))
                elif e.get("type") == "empty":
                    continue
                else:
                    self.err("%s: unexpected loot entry type %r" % (where, e.get("type")))

    # -------------------------------------------------------------------- zip
    def check_zip(self):
        if not self.zip_path:
            return
        if not os.path.exists(self.zip_path):
            self.err("zip missing: %s" % self.zip_path)
            return
        with zipfile.ZipFile(self.zip_path) as z:
            names = z.namelist()
            if z.testzip() is not None:
                self.err("zip CRC test failed")
            for req in ("OrbisGrove_BP/manifest.json", "OrbisGrove_RP/manifest.json",
                        "OrbisGrove_BP/pack_icon.png", "OrbisGrove_RP/pack_icon.png",
                        "OrbisGrove_BP/functions/tick.json"):
                if req not in names:
                    self.err("zip missing %s" % req)
            disk = 0
            for root in (self.bp, self.rp):
                disk += len([p for p in self.walk(root)])
            if len([n for n in names if not n.endswith("/")]) != disk:
                self.err("zip entry count %d != file count %d" % (len(names), disk))
            self.stats["zip_entries"] = len([n for n in names if not n.endswith("/")])
        with open(self.zip_path, "rb") as f:
            data = f.read()
        self.stats["zip_size"] = len(data)
        self.stats["zip_sha256"] = hashlib.sha256(data).hexdigest()

    def run(self):
        self.check_json_files()
        self.check_functions()
        self.check_manifests()
        self.check_rp()
        self.check_bp()
        self.check_zip()
        return self.errors, self.stats

def validate_build(bp_dir, rp_dir, zip_path=None):
    return Validator(bp_dir, rp_dir, zip_path).run()


def main(argv):
    here = os.path.dirname(os.path.abspath(__file__))
    base = os.path.dirname(here)
    build = os.path.join(base, "build")
    bp = os.path.join(build, "OrbisGrove_BP")
    rp = os.path.join(build, "OrbisGrove_RP")
    zp = os.path.join(base, "dist", "OrbisGrove.mcaddon")
    if len(argv) >= 3:
        bp, rp = argv[1], argv[2]
        zp = argv[3] if len(argv) >= 4 else None
    errors, stats = validate_build(bp, rp, zp)
    print("== Orbis Grove validation ==")
    for k in ("json_files", "functions", "command_lines", "tick_command_lines", "tick_every_tick_lines",
              "tick_slow_lines", "sands_tick_lines", "bp_entities", "client_entities",
              "item_textures", "loot_tables", "lang_keys", "uuids"):
        if k in stats:
            print("  %-16s %s" % (k + ":", stats[k]))
    if "used_commands" in stats:
        print("  commands used:   %s" % ", ".join(stats["used_commands"]))
    if "zip_size" in stats:
        print("  zip entries:     %s" % stats.get("zip_entries"))
        print("  zip size:        %d bytes" % stats["zip_size"])
        print("  zip sha256:      %s" % stats["zip_sha256"])
    if errors:
        print("FAILED: %d validation error(s):" % len(errors))
        for e in errors:
            print("  - " + e)
        return 1
    print("ALL CHECKS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
