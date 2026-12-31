"""Orbis Grove - static validator, part 2a: shared constants and RP/BP checks (mixin for Validator)."""
from validate_orbis import *  # noqa: F401,F403

# v1 had 124 command lines in grove/tick; v1.1 and v1.2 must stay at or under that.
TICK_LINE_BUDGET = 124
# v1.2 ran 66 every-tick lines in grove/tick; v1.3 dropped it to 51 and v1.4 must not go above 51.
TICK_EVERY_TICK_BUDGET = 51
CRITTER_IDS = {"orbis:grove_rabbit", "orbis:meadow_fowl", "orbis:sunscale_skink"}
RANGED_IDS = {"orbis:sand_skitter"}
NEUTRAL_IDS = {"orbis:dune_nomad", "orbis:snow_strider"}
SHIELDED_IDS = {"orbis:ice_warden"}
LEAPER_IDS = {"orbis:frost_leaper"}
BOSS_IDS = {"orbis:varthen", "orbis:sand_wyrm"}



class _ValidatorMix(object):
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
                      "item.blaze_rod.name", "item.snowball.name", "item.iron_nugget.name",
                      "item.netherite_axe.name", "item.iron_leggings.name", "item.sweet_berries.name",
                      "item.lantern.name", "item.emerald.name",
                      "item.raw_iron.name", "item.raw_gold.name", "item.diamond.name",
                      "item.diamond_chestplate.name", "item.diamond_pickaxe.name", "item.gold_ingot.name"}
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
                    self.err("%s: neutral mob must not hunt players (no nearest_attackable_target)" % ident)
                if "minecraft:behavior.hurt_by_target" not in comps or "minecraft:behavior.melee_attack" not in comps:
                    self.err("%s: neutral mob must fight back when hurt" % ident)
                if "minecraft:shooter" in comps:
                    self.err("%s: neutral mob must not shoot" % ident)
            if ident in SHIELDED_IDS:
                fams = comps.get("minecraft:type_family", {}).get("family", [])
                if "monster" not in fams:
                    self.err("%s: shielded brute must be in the monster family" % ident)
                hp = comps.get("minecraft:health", {}).get("value", 0)
                if not isinstance(hp, (int, float)) or hp < 60:
                    self.err("%s: shielded brute must be heavy (health >= 60, got %r)" % (ident, hp))
                kb = comps.get("minecraft:knockback_resistance", {}).get("value", 0)
                if not isinstance(kb, (int, float)) or kb < 0.8:
                    self.err("%s: shielded brute needs high knockback resistance (>= 0.8, got %r)" % (ident, kb))
                if "minecraft:attack" not in comps:
                    self.err("%s: shielded brute needs a melee attack" % ident)
            if ident in LEAPER_IDS:
                fams = comps.get("minecraft:type_family", {}).get("family", [])
                if "monster" not in fams:
                    self.err("%s: frost leaper must be in the monster family" % ident)
                mv = comps.get("minecraft:movement", {}).get("value", 0)
                if not isinstance(mv, (int, float)) or mv < 0.4:
                    self.err("%s: frost leaper must be fast (movement >= 0.4, got %r)" % (ident, mv))
                if "minecraft:behavior.nearest_attackable_target" not in comps or "minecraft:behavior.melee_attack" not in comps:
                    self.err("%s: frost leaper must hunt and attack players" % ident)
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
