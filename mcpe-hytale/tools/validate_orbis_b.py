"""Orbis Grove - static validator, part 2: scoreboard, function, RP, BP, loot and zip checks, plus CLI.

Part 1 (constants, helpers and the first Validator methods) lives in
validate_orbis.py; this module extends that class and is the validator entry
point used by build_orbis.py (python3 mcpe-hytale/tools/validate_orbis_b.py).
"""
from validate_orbis import *  # noqa: F401,F403

# v1 had 124 command lines in grove/tick; v1.1 and v1.2 must stay at or under that.
TICK_LINE_BUDGET = 124
# v1.1 ran 70 every-tick lines in grove/tick; v1.2 must not add every-tick work.
TICK_EVERY_TICK_BUDGET = 70
CRITTER_IDS = {"orbis:grove_rabbit", "orbis:meadow_fowl", "orbis:sunscale_skink"}
RANGED_IDS = {"orbis:sand_skitter"}
NEUTRAL_IDS = {"orbis:dune_nomad"}
BOSS_IDS = {"orbis:varthen", "orbis:sand_wyrm"}


class Validator(Validator):  # noqa: F811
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
            # ---- v1.2 zone-2 sleep gate: static checks ----
            call = "execute @e[type=orbis:core,scores={o_slow=4,o_zp=1}] ~ ~ ~ function grove/sands/tick"
            if tick_lines.count(call) != 1:
                self.err("grove/tick must call grove/sands/tick exactly once through the o_slow=4,o_zp=1 gate line")
            for need in (
                "scoreboard players set @s o_z2 0" ,
                "scoreboard players set @a[scores={o_on=1},x=86,y=101,z=0,r=38] o_z2 1",
                "scoreboard players set @s o_zp 0",
                "scoreboard players set @e[type=orbis:core] o_zp 1",
            ):
                hits = [l for l in slow if need in l]
                if len(hits) != 1:
                    self.err("zone-2 gate line missing or duplicated in grove/tick slow block: %r" % need)
            for l in slow:
                if "o_z2 1" in l and "x=86,y=101,z=0,r=38" not in l:
                    self.err("o_z2=1 is only allowed from the zone-2 position check (x=86,y=101,z=0,r=38): %s" % l[:90])
            if any(l.startswith("tag ") or "tag @a" in l for l in tick_lines if "orbis_in_sands" in l):
                self.err("unexpected orbis_in_sands tag handling in grove/tick (zone 2 must stay score-gated)")
        # ---- nested function policy (grove/tick -> grove/sands/tick -> grove/sands/gate) ----
        for where, line, target in self.fn_calls:
            fn = where.split(":")[0]
            if fn.endswith(".mcfunction"):
                fn = fn[:-len(".mcfunction")]
            if target not in self.funcs:
                self.err("%s: function call to unknown function %r" % (where, target))
                continue
            if fn == "grove/tick":
                if target != "grove/sands/tick":
                    self.err("%s: grove/tick may only call grove/sands/tick" % where)
                if "o_slow=4" not in line or "o_zp=1" not in line or "execute @e[type=orbis:core" not in line:
                    self.err("%s: tick->zone-2 call must be gated by o_slow=4 AND o_zp=1 on the Grove Core" % where)
            elif fn == "grove/sands/tick":
                if not target.startswith("grove/sands/"):
                    self.err("%s: grove/sands/tick may only call grove/sands/* functions" % where)
            else:
                self.err("%s: nested /function is only allowed in grove/tick and grove/sands/tick" % where)
        sands_src = os.path.join(fdir, "grove", "sands", "tick.mcfunction")
        if os.path.exists(sands_src):
            with open(sands_src, "r", encoding="utf-8") as f:
                sands_lines = [l for l in f.read().splitlines() if l.strip() and not l.lstrip().startswith("#")]
            self.stats["sands_tick_lines"] = len(sands_lines)
            if any("o_slow" in l for l in sands_lines):
                self.err("grove/sands/tick must not re-check the slow clock (it is only called on slow ticks)")
        else:
            self.err("BP/functions/grove/sands/tick.mcfunction missing (zone-2 slow tick)")
        tick_path = os.path.join(fdir, "tick.json")
        if tick_path not in self.json_docs:
            self.err("BP/functions/tick.json missing or invalid")
        else:
            vals = self.json_docs[tick_path].get("values")
            if not isinstance(vals, list) or not vals:
                self.err("tick.json must have a non-empty values list")
            else:
                if vals != ["grove/tick"]:
                    self.err("tick.json must list only grove/tick (zone-2 work hangs off its gated call): got %r" % (vals,))
                for v in vals:
                    if v not in self.funcs:
                        self.err("tick.json references missing function %r" % v)
        self.stats["used_commands"] = sorted(self.used_commands)

    # --------------------------------------------------------------------- RP
    def check_rp(self):
        rp = self.rp
        # geometries
        gdir = os.path.join(rp, "models", "entity")
        geo_files = [p for p in self.walk(gdir) if p.endswith(".json")] if os.path.isdir(gdir) else []
        for p in geo_files:
            doc = self.json_docs.get(p)
            if doc is None:
                continue
            if doc.get("format_version") != "1.12.0":
                self.err("geometry %s format_version must be 1.12.0" % self.rel(p))
            geos = doc.get("minecraft:geometry")
            if not isinstance(geos, list) or not geos:
                self.err("geometry %s missing minecraft:geometry list" % self.rel(p))
                continue
            for g in geos:
                desc = g.get("description", {})
                ident = desc.get("identifier")
                if not ident or not ident.startswith("geometry.orbis."):
                    self.err("geometry %s has bad identifier %r" % (self.rel(p), ident))
                    continue
                tw, th = desc.get("texture_width"), desc.get("texture_height")
                if not isinstance(tw, int) or not isinstance(th, int) or tw <= 0 or th <= 0:
                    self.err("geometry %s has bad texture size" % ident)
                    continue
                for key in ("visible_bounds_width", "visible_bounds_height"):
                    if key not in desc:
                        self.err("geometry %s missing %s" % (ident, key))
                bones = g.get("bones")
                if not isinstance(bones, list) or not bones:
                    self.err("geometry %s has no bones" % ident)
                    continue
                for b in bones:
                    if not b.get("name"):
                        self.err("geometry %s has an unnamed bone" % ident)
                    for c in b.get("cubes", []):
                        origin, size, uv = c.get("origin"), c.get("size"), c.get("uv")
                        if not (isinstance(origin, list) and len(origin) == 3 and
                                isinstance(size, list) and len(size) == 3 and
                                isinstance(uv, list) and len(uv) == 2):
                            self.err("geometry %s has malformed cube in bone %s" % (ident, b.get("name")))
                            continue
                        w, h, d = size
                        bw, bh = 2 * d + 2 * w, d + h
                        if uv[0] < 0 or uv[1] < 0 or uv[0] + bw > tw or uv[1] + bh > th:
                            self.err("geometry %s cube in %s: UV box (%s,%s %sx%s) exceeds texture %sx%s"
                                     % (ident, b.get("name"), uv[0], uv[1], bw, bh, tw, th))
                self.rp_geometries[ident] = (tw, th)

        # animations
        anim_files = [p for p in self.walk(rp) if os.path.basename(p) == "orbis.animation.json"]
        if not anim_files:
            self.err("RP animations/orbis.animation.json missing")
        for p in anim_files:
            doc = self.json_docs.get(p)
            if doc is None:
                continue
            if doc.get("format_version") != "1.8.0":
                self.err("animations format_version must be 1.8.0")
            anims = doc.get("animations", {})
            if not anims:
                self.err("animations file has no animations")
            for name, body in anims.items():
                if not isinstance(body.get("bones"), dict) or not body.get("loop"):
                    self.err("animation %s needs loop:true and bones" % name)
                self.rp_animations[name] = set((body.get("bones") or {}).keys())

        # render controllers
        rc_files = [p for p in self.walk(rp) if os.path.basename(p) == "orbis.render_controllers.json"]
        if not rc_files:
            self.err("RP render_controllers/orbis.render_controllers.json missing")
        for p in rc_files:
            doc = self.json_docs.get(p)
            if doc is None:
                continue
            if doc.get("format_version") != "1.8.0":
                self.err("render controller format_version must be 1.8.0")
            for name, body in doc.get("render_controllers", {}).items():
                self.rp_controllers.add(name)
                for key in ("geometry", "materials", "textures"):
                    if key not in body:
                        self.err("render controller %s missing %s" % (name, key))

        # client entities
        edir = os.path.join(rp, "entity")
        ent_files = [p for p in self.walk(edir) if p.endswith(".entity.json")] if os.path.isdir(edir) else []
        for p in ent_files:
            doc = self.json_docs.get(p)
            if doc is None:
                continue
            if doc.get("format_version") != "1.10.0":
                self.err("client entity %s format_version must be 1.10.0" % self.rel(p))
            desc = doc.get("minecraft:client_entity", {}).get("description", {})
            ident = desc.get("identifier")
            if ident not in D.ENTITY_IDS:
                self.err("client entity %s has unknown identifier %r" % (self.rel(p), ident))
                continue
            if ident in self.rp_entities:
                self.err("duplicate client entity %s" % ident)
            self.rp_entities[ident] = desc
            mats = desc.get("materials", {})
            if mats.get("default") not in ("entity_alphatest", "entity"):
                self.err("%s: unexpected material %r" % (ident, mats.get("default")))
            for tname, tpath in desc.get("textures", {}).items():
                if not tpath.startswith("textures/entity/orbis/"):
                    self.err("%s: texture path %r must live under textures/entity/orbis/" % (ident, tpath))
                png = os.path.join(rp, tpath + ".png")
                if not os.path.exists(png):
                    self.err("%s: texture file missing: %s.png" % (ident, tpath))
                else:
                    w, h = png_size(png)
                    if (w, h) != (64, 64) and not (ident == "orbis:core" and (w, h) == (16, 16)):
                        self.err("%s: entity texture must be 64x64, got %dx%d" % (ident, w, h))
            for gname, gid in desc.get("geometry", {}).items():
                if gid not in self.rp_geometries:
                    self.err("%s: geometry %r not defined" % (ident, gid))
            for aname, aid in desc.get("animations", {}).items():
                if aid not in self.rp_animations:
                    self.err("%s: animation %r not defined" % (ident, aid))
            scripts = desc.get("scripts", {})
            for a in scripts.get("animate", []):
                if a not in desc.get("animations", {}):
                    self.err("%s: scripts.animate references unknown animation %r" % (ident, a))
            if "scale" in scripts and not is_num(str(scripts["scale"])):
                self.err("%s: scripts.scale must be numeric" % ident)
            for rc in desc.get("render_controllers", []):
                if rc not in self.rp_controllers:
                    self.err("%s: render controller %r not defined" % (ident, rc))
        self.stats["client_entities"] = len(self.rp_entities)

        # item textures
        idir = os.path.join(rp, "textures", "items")
        found_items = set()
        if os.path.isdir(idir):
            for p in self.walk(idir):
                if p.endswith(".png"):
                    found_items.add("textures/items/" + os.path.basename(p))
                    w, h = png_size(p)
                    if (w, h) != (16, 16):
                        self.err("item texture %s must be 16x16, got %dx%d" % (self.rel(p), w, h))
        for path in D.ITEM_TEXTURES:
            if path not in found_items:
                self.err("missing item texture %s" % path)
        extra = found_items - set(D.ITEM_TEXTURES)
        if extra:
            self.err("unexpected item textures: %s" % sorted(extra))
        self.stats["item_textures"] = len(found_items)

        # pack icons
        for root in (self.bp, self.rp):
            icon = os.path.join(root, "pack_icon.png")
            if os.path.exists(icon):
                w, h = png_size(icon)
                if (w, h) != (128, 128):
                    self.err("pack_icon.png in %s must be 128x128, got %dx%d" % (os.path.basename(root), w, h))

        # lang
        lang = os.path.join(rp, "texts", "en_US.lang")
        if not os.path.exists(lang):
            self.err("RP texts/en_US.lang missing")
        else:
            with open(lang, "r", encoding="utf-8") as f:
                lines = f.read().splitlines()
            keys = [l.split("=", 1)[0] for l in lines if l and not l.startswith("#") and "=" in l]
            for ident in sorted(D.ENTITY_IDS):
                if ("entity.%s.name" % ident) not in keys:
                    self.err("lang missing entity name key for %s" % ident)
            modern = {"item.diamond_sword.name", "item.iron_axe.name", "item.golden_sword.name",
                      "item.netherite_sword.name", "item.gold_nugget.name", "item.blaze_powder.name",
                      "item.nether_star.name", "item.iron_sword.name", "item.book.name",
                      "item.mushroom_stew.name", "item.cookie.name", "item.feather.name",
                      "item.egg.name", "item.leather.name", "item.diamond_axe.name", "item.bow.name",
                      "item.arrow.name", "item.trident.name", "item.iron_chestplate.name",
                      "item.honey_bottle.name", "item.prismarine_shard.name", "item.prismarine_crystals.name",
                      "item.blaze_rod.name"}
            for k in sorted(modern):
                if k not in keys:
                    self.err("lang missing item rename key %s" % k)
            self.stats["lang_keys"] = len(keys)

    # --------------------------------------------------------------------- BP
    def check_bp(self):
        edir = os.path.join(self.bp, "entities")
        ent_files = [p for p in self.walk(edir) if p.endswith(".json")] if os.path.isdir(edir) else []
        allowed_behavior_keys = {"priority", "speed_multiplier", "track_target", "must_see", "reselect_targets",
                                 "within_radius", "must_see_forget_duration", "entity_types", "look_distance",
                                 "probability", "attack_interval", "attack_radius", "attack_radius_min"}
        for p in ent_files:
            doc = self.json_docs.get(p)
            if doc is None:
                continue
            if doc.get("format_version") not in ("1.16.0", "1.17.0", "1.13.0"):
                self.err("BP entity %s format_version must be 1.13-1.17 era" % self.rel(p))
            ent = doc.get("minecraft:entity", {})
            desc = ent.get("description", {})
            ident = desc.get("identifier")
            if ident not in D.ENTITY_IDS:
                self.err("BP entity %s has unknown identifier %r" % (self.rel(p), ident))
                continue
            if ident in self.bp_entities:
                self.err("duplicate BP entity %s" % ident)
            self.bp_entities[ident] = ent
            if desc.get("is_experimental") is not False:
                self.err("%s: is_experimental must be false" % ident)
            if desc.get("is_spawnable") is not False or desc.get("is_summonable") is not True:
                self.err("%s: must be is_spawnable false, is_summonable true" % ident)
            comps = ent.get("components", {})
            for cname in comps:
                if cname not in ALLOWED_BP_COMPONENTS:
                    self.err("%s: component %r not in verified era whitelist" % (ident, cname))
            for req in ("minecraft:type_family", "minecraft:collision_box", "minecraft:health"):
                if req not in comps:
                    self.err("%s: missing required component %s" % (ident, req))
            fam = comps.get("minecraft:type_family", {}).get("family")
            if not isinstance(fam, list) or "orbis" not in fam:
                self.err("%s: type_family must include 'orbis'" % ident)
            hp = comps.get("minecraft:health", {})
            if hp.get("value") != hp.get("max") or not isinstance(hp.get("value"), (int, float)):
                self.err("%s: health must have equal numeric value/max" % ident)
            cb = comps.get("minecraft:collision_box", {})
            if not all(isinstance(cb.get(k), (int, float)) for k in ("width", "height")):
                self.err("%s: collision_box needs numeric width/height" % ident)
            ds = comps.get("minecraft:damage_sensor")
            if ds is not None:
                if not isinstance(ds.get("triggers"), list) or not ds["triggers"]:
                    self.err("%s: damage_sensor needs triggers" % ident)
                for tr in ds["triggers"]:
                    if tr.get("cause") != "all" or tr.get("deals_damage") is not False:
                        self.err("%s: damage_sensor trigger must be cause all / deals_damage false" % ident)
            for bname, bval in comps.items():
                if bname.startswith("minecraft:behavior."):
                    if not isinstance(bval.get("priority"), int):
                        self.err("%s: %s needs integer priority" % (ident, bname))
                    for k in bval:
                        if k not in allowed_behavior_keys:
                            self.err("%s: %s has unexpected key %r" % (ident, bname, k))
                    if bname == "minecraft:behavior.nearest_attackable_target":
                        ets = bval.get("entity_types")
                        if not isinstance(ets, list) or not ets:
                            self.err("%s: nearest_attackable_target needs entity_types" % ident)
                        else:
                            for et in ets:
                                flt = et.get("filters", {})
                                if flt.get("test") != "is_family" or flt.get("subject") != "other":
                                    self.err("%s: entity_types filter must be is_family/other" % ident)
            if ident in RANGED_IDS:
                if comps.get("minecraft:shooter", {}).get("def") not in ("minecraft:arrow", "minecraft:snowball"):
                    self.err("%s: ranged mob needs minecraft:shooter with a 1.18 projectile" % ident)
                ra = comps.get("minecraft:behavior.ranged_attack", {})
                if not ra:
                    self.err("%s: ranged mob needs minecraft:behavior.ranged_attack" % ident)
                if "minecraft:behavior.nearest_attackable_target" not in comps:
                    self.err("%s: ranged mob needs nearest_attackable_target" % ident)
                if isinstance(ra.get("attack_radius"), (int, float)) and isinstance(ra.get("attack_radius_min"), (int, float)):
                    if not ra["attack_radius_min"] < ra["attack_radius"]:
                        self.err("%s: ranged attack_radius_min must be below attack_radius" % ident)
            if ident in NEUTRAL_IDS:
                if "minecraft:behavior.nearest_attackable_target" in comps:
                    self.err("%s: neutral desert mob must not hunt players (no nearest_attackable_target)" % ident)
                if "minecraft:behavior.hurt_by_target" not in comps or "minecraft:behavior.melee_attack" not in comps:
                    self.err("%s: neutral desert mob must fight back when hurt" % ident)
                if "minecraft:shooter" in comps:
                    self.err("%s: neutral desert mob must not shoot" % ident)
            if ident in BOSS_IDS:
                fams = comps.get("minecraft:type_family", {}).get("family", [])
                if "boss" not in fams or "monster" not in fams:
                    self.err("%s: boss must be in families boss and monster" % ident)
            if ident in CRITTER_IDS:
                if "minecraft:attack" in comps:
                    self.err("%s: critter must not have an attack component" % ident)
                if "minecraft:behavior.nearest_attackable_target" in comps or "minecraft:behavior.melee_attack" in comps:
                    self.err("%s: critter must not have aggressive behaviours" % ident)
                if "minecraft:loot" not in comps:
                    self.err("%s: critter needs a loot table" % ident)
                fams = comps.get("minecraft:type_family", {}).get("family", [])
                if "critter" not in fams:
                    self.err("%s: critter type_family must include 'critter'" % ident)
            loot = comps.get("minecraft:loot")
            if loot is not None:
                table = loot.get("table", "")
                lp = os.path.join(self.bp, table)
                if not os.path.exists(lp):
                    self.err("%s: loot table missing: %s" % (ident, table))
                else:
                    ldoc = self.json_docs.get(lp)
                    if ldoc is None:
                        self.err("%s: loot table invalid JSON: %s" % (ident, table))
                    else:
                        self.check_loot(ldoc, "%s (%s)" % (table, ident))
        self.stats["bp_entities"] = len(self.bp_entities)

        for ident in sorted(D.ENTITY_IDS):
            if ident not in self.bp_entities:
                self.err("missing BP entity %s" % ident)
            if ident not in self.rp_entities:
                self.err("missing RP client entity %s" % ident)
            else:
                gid = "geometry.orbis." + ident.split(":")[1]
                if gid not in self.rp_geometries:
                    self.err("missing geometry %s" % gid)
                tpath = "textures/entity/orbis/" + ident.split(":")[1] + ".png"
                if not os.path.exists(os.path.join(self.rp, tpath)):
                    self.err("missing entity texture %s" % tpath)
        # animation bone names must exist in the matching geometry
        gdir = os.path.join(self.rp, "models", "entity")
        geo_bones = {}
        for p in self.walk(gdir) if os.path.isdir(gdir) else []:
            doc = self.json_docs.get(p)
            if not doc:
                continue
            for g in doc.get("minecraft:geometry", []):
                ident = g.get("description", {}).get("identifier")
                geo_bones[ident] = {b.get("name") for b in g.get("bones", [])}
        # every animation an entity uses must only move bones that its own geometry has
        for ident, desc in self.rp_entities.items():
            for _aname, aid in desc.get("animations", {}).items():
                bones = self.rp_animations.get(aid, set())
                for _gname, gid in desc.get("geometry", {}).items():
                    if gid in geo_bones and not bones.issubset(geo_bones[gid]):
                        self.err("%s: animation %s uses bones %s missing from %s"
                                 % (ident, aid, sorted(bones - geo_bones[gid]), gid))

        # loot tables must only reference whitelisted vanilla items
        ldir = os.path.join(self.bp, "loot_tables")
        for p in self.walk(ldir) if os.path.isdir(ldir) else []:
            if p.endswith(".json"):
                doc = self.json_docs.get(p)
                if doc is not None:
                    self.check_loot(doc, self.rel(p))
        self.stats["loot_tables"] = len([p for p in self.walk(ldir) if p.endswith(".json")]) if os.path.isdir(ldir) else 0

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
