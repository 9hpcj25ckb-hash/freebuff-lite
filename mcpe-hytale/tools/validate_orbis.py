"""Orbis Grove - static validator for the pure-JSON 1.18.12 addon.

Checks (no Minecraft needed):
  * every JSON file parses; manifests format_version 2; min_engine_version [1,18,0];
    unique UUIDs; no script modules; no experimental flags anywhere
  * every .mcfunction line is a pre-1.19.50 (1.18.12-safe) command: old execute
    syntax only, no hasitem, no bossbar, known commands/selectors/arguments
  * block ids + data values exist in 1.18.11/1.18.12; sounds, particles, effects,
    enchantments and items are from verified whitelists
  * every tellraw/titleraw argument is valid rawtext JSON and every clickEvent
    /function target exists
  * RP: entities, geometries, animations, render controllers, textures and lang keys
    are consistent with the BP; PNG dimensions match (items 16x16, entities 64x64,
    core 16x16, pack icons 128x128); geometry UV boxes fit their texture
  * BP: entity JSON structure/components, loot tables referenced + valid
  * .mcaddon zip has BP/RP manifests at pack roots and passes its CRC test
"""
import hashlib
import json
import os
import re
import struct
import sys
import uuid
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import orbis_defs as D  # noqa: E402

UUID_RE = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")
NUM_RE = re.compile(r"^-?\d+(?:\.\d+)?$")
REL_RE = re.compile(r"^[~^]-?\d*(?:\.\d+)?$")
INT_RE = re.compile(r"^-?\d+$")
TAG_RE = re.compile(r"^[a-z0-9_]+$")
NAME_RE = re.compile(r"^[A-Za-z0-9_:.\-]+$")
SEL_RE = re.compile(r"^@([aeprs])(?:\[(.*)\])?$", re.S)

ALLOWED_SEL_KEYS = {"x", "y", "z", "dx", "dy", "dz", "r", "rm", "c", "type", "type!",
                    "family", "family!", "tag", "tag!", "scores", "name", "l", "lm",
                    "rx", "rxm", "ry", "rym", "sort", "m"}
ALLOWED_FAMILIES = {"monster", "mob", "player", "npc", "trork", "kweebec", "beast", "guard", "boss",
                    "orbis", "critter", "animal", "sands", "skitter", "brute", "nomad", "wyrm",
                    "borea", "leaper", "warden", "strider"}
TITLE_TYPES = {"title", "subtitle", "actionbar"}
ITEM_SLOTS = {"slot.weapon.mainhand", "slot.armor.chest", "slot.armor.legs"}

# BP component names this pack is allowed to emit (verified 1.13-1.17 era JSON).
ALLOWED_BP_COMPONENTS = {
    "minecraft:type_family", "minecraft:collision_box", "minecraft:health",
    "minecraft:physics", "minecraft:pushable", "minecraft:knockback_resistance",
    "minecraft:persistent", "minecraft:damage_sensor", "minecraft:nameable",
    "minecraft:movement", "minecraft:movement.basic", "minecraft:navigation.walk",
    "minecraft:jump.static", "minecraft:follow_range", "minecraft:attack",
    "minecraft:loot", "minecraft:behavior.hurt_by_target",
    "minecraft:behavior.nearest_attackable_target", "minecraft:behavior.melee_attack",
    "minecraft:behavior.random_stroll", "minecraft:behavior.look_at_player",
    "minecraft:shooter", "minecraft:behavior.ranged_attack",
}

VANILLA_TYPE_OK = {"lightning_bolt", "item", "xp_orb"}


def png_size(path):
    with open(path, "rb") as f:
        d = f.read(33)
    if len(d) < 33 or d[:8] != b"\x89PNG\r\n\x1a\n" or d[12:16] != b"IHDR":
        raise ValueError("not a PNG: %s" % path)
    w, h = struct.unpack(">II", d[16:24])
    bit_depth, color_type = d[24], d[25]
    if bit_depth != 8 or color_type != 6:
        raise ValueError("expected 8-bit RGBA PNG: %s" % path)
    return w, h


def is_num(t):
    return bool(NUM_RE.match(t))


def is_coord(t):
    return bool(NUM_RE.match(t) or REL_RE.match(t))


def split_top(s, sep=","):
    """Split on sep at bracket depth 0 (respects {} and [])."""
    out = []
    depth = 0
    cur = []
    for ch in s:
        if ch in "{[":
            depth += 1
        elif ch in "}]":
            depth -= 1
        if ch == sep and depth == 0:
            out.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    out.append("".join(cur))
    return out


def split_tokens(s):
    """Split a command argument string on spaces, keeping {...} and [...] together."""
    out = []
    depth = 0
    cur = []
    for ch in s:
        if ch in "{[":
            depth += 1
        elif ch in "}]":
            depth -= 1
        if ch == " " and depth == 0:
            if cur:
                out.append("".join(cur))
                cur = []
        else:
            cur.append(ch)
    if cur:
        out.append("".join(cur))
    return out


class Validator(object):
    def __init__(self, bp_dir, rp_dir, zip_path=None):
        self.bp = bp_dir
        self.rp = rp_dir
        self.zip_path = zip_path
        self.errors = []
        self.stats = {}
        self.funcs = set()
        self.json_docs = {}
        self.rp_geometries = {}
        self.rp_animations = {}
        self.rp_controllers = set()
        self.bp_entities = {}
        self.rp_entities = {}
        self.used_commands = {}
        self.fn_calls = []
        self._cmd_ctx = []

    def err(self, msg):
        self.errors.append(msg)

    # ------------------------------------------------------------------ files
    def walk(self, root):
        out = []
        for base, _dirs, files in os.walk(root):
            for fn in sorted(files):
                out.append(os.path.join(base, fn))
        return sorted(out)

    def rel(self, path):
        if path.startswith(self.bp):
            return path[len(self.bp):].lstrip("/")
        if path.startswith(self.rp):
            return path[len(self.rp):].lstrip("/")
        return path

    def load_json(self, path):
        try:
            with open(path, "r", encoding="utf-8") as f:
                return json.load(f)
        except Exception as exc:  # noqa: BLE001
            self.err("JSON parse failed: %s: %s" % (self.rel(path), exc))
            return None

    # ------------------------------------------------------------------ step 1
    def check_json_files(self):
        count = 0
        for root, tag in ((self.bp, "BP"), (self.rp, "RP")):
            for path in self.walk(root):
                if path.endswith(".json"):
                    doc = self.load_json(path)
                    count += 1
                    if doc is not None:
                        self.json_docs[path] = doc
                        text = json.dumps(doc)
                        low = text.lower()
                        for bad in ("experimental_", "hasitem", "bossbar", "@minecraft/server", "minecraft/server"):
                            if bad in low:
                                self.err("forbidden token %r in %s" % (bad, self.rel(path)))
                        if '"script"' in low or "script_api" in low:
                            self.err("script-related key in %s" % self.rel(path))
                elif path.endswith((".mcfunction", ".lang", ".txt")):
                    with open(path, "r", encoding="utf-8") as f:
                        txt = f.read()
                    if path.endswith(".mcfunction"):
                        low = "\n".join(l for l in txt.splitlines() if not l.lstrip().startswith("#")).lower()
                        for bad in ("hasitem", "bossbar", "@minecraft/server"):
                            if bad in low:
                                self.err("forbidden token %r in %s" % (bad, self.rel(path)))
        self.stats["json_files"] = count

    # -------------------------------------------------------------- manifests
    def check_manifests(self):
        uuids = []
        manifests = {"BP": os.path.join(self.bp, "manifest.json"), "RP": os.path.join(self.rp, "manifest.json")}
        for tag, path in manifests.items():
            doc = self.json_docs.get(path)
            if doc is None:
                self.err("missing or unreadable manifest: %s" % tag)
                continue
            if doc.get("format_version") != 2:
                self.err("%s manifest format_version must be 2" % tag)
            header = doc.get("header", {})
            for key in ("name", "description", "uuid", "version", "min_engine_version"):
                if key not in header:
                    self.err("%s manifest header missing %s" % (tag, key))
            if header.get("min_engine_version") != D.MIN_ENGINE:
                self.err("%s manifest min_engine_version must be %s" % (tag, D.MIN_ENGINE))
            if header.get("version") != D.VERSION:
                self.err("%s manifest header version must be %s" % (tag, D.VERSION))
            if any("experimental" in k.lower() for k in header):
                self.err("%s manifest header has experimental fields" % tag)
            mods = doc.get("modules", [])
            if not mods:
                self.err("%s manifest has no modules" % tag)
            for mod in mods:
                mtype = mod.get("type")
                if mtype not in ("data", "resources"):
                    self.err("%s manifest has disallowed module type %r" % (tag, mtype))
                if mod.get("version") != D.VERSION:
                    self.err("%s module version must be %s" % (tag, D.VERSION))
                uuids.append(mod.get("uuid"))
            uuids.append(header.get("uuid"))
            if tag == "BP":
                deps = doc.get("dependencies", [])
                if not any(d.get("uuid") == D.UUIDS["rp_header"] and d.get("version") == D.VERSION for d in deps):
                    self.err("BP manifest must depend on the RP header uuid/version")
        seen = set()
        for u in uuids:
            if not isinstance(u, str) or not UUID_RE.match(u):
                self.err("bad uuid: %r" % (u,))
                continue
            try:
                uuid.UUID(u)
            except Exception:  # noqa: BLE001
                self.err("invalid uuid: %r" % (u,))
            if u in seen:
                self.err("duplicate uuid: %s" % u)
            seen.add(u)
        if len(seen) != 4:
            self.err("expected 4 unique uuids (2 headers + 2 modules), got %d" % len(seen))
        self.stats["uuids"] = len(seen)
        for root, tag in ((self.bp, "BP"), (self.rp, "RP")):
            icon = os.path.join(root, "pack_icon.png")
            if not os.path.exists(icon):
                self.err("%s pack_icon.png missing" % tag)

    # --------------------------------------------------------------- selectors
    def check_selector(self, sel, where):
        m = SEL_RE.match(sel)
        if not m:
            self.err("%s: invalid selector %r" % (where, sel))
            return
        body = m.group(2)
        if body is None:
            return
        args = split_top(body, ",")
        keys = []
        for a in args:
            if "=" not in a:
                self.err("%s: selector argument without '=': %r in %r" % (where, a, sel))
                continue
            k, v = a.split("=", 1)
            if k not in ALLOWED_SEL_KEYS:
                self.err("%s: disallowed selector key %r in %r" % (where, k, sel))
                continue
            keys.append(k)
            if k == "scores":
                if not (v.startswith("{") and v.endswith("}")):
                    self.err("%s: scores must be {...} in %r" % (where, sel))
                    continue
                for pair in split_top(v[1:-1], ","):
                    if "=" not in pair:
                        self.err("%s: bad scores entry %r" % (where, pair))
                        continue
                    o, val = pair.split("=", 1)
                    if o not in D.OBJECTIVES:
                        self.err("%s: unknown objective %r in selector %r" % (where, o, sel))
                    if not (re.match(r"^(?:-?\d+)?\.\.(?:-?\d+)?$", val) or INT_RE.match(val)):
                        self.err("%s: bad score range %r in %r" % (where, val, sel))
            elif k in ("type", "type!"):
                v2 = v[1:] if v.startswith("!") else v
                if v2 not in D.ENTITY_IDS and v2 not in VANILLA_TYPE_OK:
                    self.err("%s: unknown entity type %r in selector" % (where, v))
            elif k in ("family", "family!"):
                v2 = v[1:] if v.startswith("!") else v
                if v2 not in ALLOWED_FAMILIES:
                    self.err("%s: unknown family %r in selector" % (where, v))
            elif k in ("tag", "tag!"):
                v2 = v[1:] if v.startswith("!") else v
                if not TAG_RE.match(v2):
                    self.err("%s: bad tag %r in selector" % (where, v))
            elif k in ("x", "y", "z", "r", "rm", "dx", "dy", "dz", "l", "lm"):
                if not is_num(v):
                    self.err("%s: bad number %r for %s in selector" % (where, v, k))
            elif k == "name":
                if not NAME_RE.match(v):
                    self.err("%s: bad name %r in selector" % (where, v))
        if len(keys) != len(set(keys)):
            self.err("%s: duplicate selector key in %r" % (where, sel))

    # ----------------------------------------------------------------- rawtext
    def check_rawtext(self, obj, where):
        if not isinstance(obj, dict) or not isinstance(obj.get("rawtext"), list) or not obj["rawtext"]:
            self.err("%s: rawtext must be an object with a non-empty rawtext list" % where)
            return
        for el in obj["rawtext"]:
            if not isinstance(el, dict):
                self.err("%s: rawtext element is not an object" % where)
                continue
            if "text" in el:
                if not isinstance(el["text"], str):
                    self.err("%s: text must be a string" % where)
                    continue
                ce = el.get("clickEvent")
                if ce is not None:
                    if ce.get("action") != "run_command":
                        self.err("%s: clickEvent action must be run_command" % where)
                    val = ce.get("value", "")
                    if not val.startswith("/function "):
                        self.err("%s: clickEvent value must be /function ..." % where)
                    else:
                        fn = val[len("/function "):].strip()
                        if " " in fn:
                            self.err("%s: clickEvent function has arguments: %r" % (where, val))
                        elif fn not in self.funcs:
                            self.err("%s: clickEvent references unknown function %r" % (where, fn))
            elif "score" in el:
                sc = el["score"]
                if sc.get("name") != "*":
                    self.err("%s: score element name must be '*'" % where)
                if sc.get("objective") not in D.OBJECTIVES:
                    self.err("%s: unknown score objective %r" % (where, sc.get("objective")))
            elif "selector" in el:
                self.check_selector(el["selector"], where)
            else:
                self.err("%s: rawtext element has no text/score/selector: %r" % (where, el))

    # ---------------------------------------------------------------- commands
    def need_selector(self, tok, where):
        if not tok.startswith("@"):
            self.err("%s: expected selector, got %r" % (where, tok))
            return
        self.check_selector(tok, where)

    def check_cmd(self, line, where, depth=0):
        if depth > 6:
            self.err("%s: execute nesting too deep" % where)
            return
        toks = split_tokens(line)
        if not toks:
            return
        cmd = toks[0]
        self.used_commands[cmd] = self.used_commands.get(cmd, 0) + 1

        if cmd == "execute":
            if len(toks) < 6:
                self.err("%s: old-style execute needs 'execute <sel> <x> <y> <z> <cmd>'" % where)
                return
            self.need_selector(toks[1], where)
            for t in toks[2:5]:
                if not is_coord(t):
                    self.err("%s: bad execute coordinate %r" % (where, t))
            rest = line.split(None, 5)[5] if len(line.split(None, 5)) == 6 else ""
            first = rest.split(None, 1)[0] if rest else ""
            if first in ("if", "unless", "as", "at", "positioned", "rotated", "facing", "in", "anchored",
                         "align", "run"):
                self.err("%s: new execute syntax used (not valid in 1.18.12): %r" % (where, rest[:60]))
                return
            if first == "detect":
                dt = split_tokens(rest)
                if len(dt) < 8:
                    self.err("%s: malformed detect" % where)
                    return
                for t in dt[1:4]:
                    if not is_coord(t):
                        self.err("%s: bad detect coordinate %r" % (where, t))
                if dt[4] not in D.BLOCK_DATA:
                    self.err("%s: detect block %r not in 1.18 whitelist" % (where, dt[4]))
                idx = rest.split(None, 6)
                self._cmd_ctx.append(line)
                self.check_cmd(idx[6], where, depth + 1)
                self._cmd_ctx.pop()
                return
            self._cmd_ctx.append(line)
            self.check_cmd(rest, where, depth + 1)
            self._cmd_ctx.pop()
            return

        if cmd == "tellraw":
            if len(toks) < 2:
                self.err("%s: tellraw needs target + json" % where)
                return
            self.need_selector(toks[1], where)
            parts = line.split(None, 2)
            if len(parts) < 3:
                self.err("%s: tellraw missing json" % where)
                return
            try:
                js = json.loads(parts[2])
            except Exception as exc:  # noqa: BLE001
                self.err("%s: tellraw JSON invalid: %s" % (where, exc))
                return
            self.check_rawtext(js, where)
            return

        if cmd == "titleraw":
            if len(toks) < 2 or toks[2] not in TITLE_TYPES:
                self.err("%s: titleraw needs <target> <title|subtitle|actionbar> <json>" % where)
                return
            self.need_selector(toks[1], where)
            parts = line.split(None, 3)
            if len(parts) < 4:
                self.err("%s: titleraw missing json" % where)
                return
            try:
                js = json.loads(parts[3])
            except Exception as exc:  # noqa: BLE001
                self.err("%s: titleraw JSON invalid: %s" % (where, exc))
                return
            self.check_rawtext(js, where)
            return

        if cmd == "title":
            if len(toks) < 4 or toks[2] not in TITLE_TYPES:
                self.err("%s: title needs <target> <title|subtitle|actionbar> <text>" % where)
                return
            self.need_selector(toks[1], where)
            return

        if cmd == "playsound":
            if len(toks) < 3:
                self.err("%s: playsound needs sound + target" % where)
                return
            if toks[1] not in D.SOUNDS:
                self.err("%s: sound %r not in verified 1.18 list" % (where, toks[1]))
            self.need_selector(toks[2], where)
            rest = toks[3:]
            if len(rest) not in (3, 4, 5, 6):
                self.err("%s: playsound needs x y z [volume] [pitch] [minVolume]" % where)
                return
            for t in rest[:3]:
                if not is_coord(t):
                    self.err("%s: bad playsound coordinate %r" % (where, t))
            for t in rest[3:]:
                if not is_num(t):
                    self.err("%s: bad playsound number %r" % (where, t))
            return

        if cmd == "particle":
            if len(toks) != 5:
                self.err("%s: particle needs <namespaced id> <x y z>" % where)
                return
            if toks[1] not in D.PARTICLES:
                self.err("%s: particle %r not in verified list" % (where, toks[1]))
            for t in toks[2:5]:
                if not is_coord(t):
                    self.err("%s: bad particle coordinate %r" % (where, t))
            return

        if cmd == "effect":
            if len(toks) < 4:
                self.err("%s: effect needs <target> <effect> [seconds] [amplifier] [hide]" % where)
                return
            self.need_selector(toks[1], where)
            if toks[2] not in D.EFFECTS:
                self.err("%s: effect %r not in whitelist" % (where, toks[2]))
            if len(toks) >= 4 and not INT_RE.match(toks[3]):
                self.err("%s: bad effect duration %r" % (where, toks[3]))
            if len(toks) >= 5 and not INT_RE.match(toks[4]):
                self.err("%s: bad effect amplifier %r" % (where, toks[4]))
            if len(toks) >= 6 and toks[5] not in ("true", "false"):
                self.err("%s: bad effect hideParticles %r" % (where, toks[5]))
            if len(toks) > 6:
                self.err("%s: too many effect arguments" % where)
            return

        if cmd == "enchant":
            if len(toks) < 3:
                self.err("%s: enchant needs <player> <enchantment> [level]" % where)
                return
            self.need_selector(toks[1], where)
            if toks[2] not in D.ENCHANTS:
                self.err("%s: enchantment %r not in whitelist" % (where, toks[2]))
            if len(toks) >= 4 and not INT_RE.match(toks[3]):
                self.err("%s: bad enchant level %r" % (where, toks[3]))
            return

        if cmd == "give":
            if len(toks) < 3:
                self.err("%s: give needs <player> <item>" % where)
                return
            self.need_selector(toks[1], where)
            if toks[2] not in D.ITEM_IDS:
                self.err("%s: item %r not in 1.18.11 item whitelist" % (where, toks[2]))
            for t in toks[3:]:
                if not INT_RE.match(t):
                    self.err("%s: bad give amount/data %r" % (where, t))
            return

        if cmd == "replaceitem":
            if len(toks) != 8 or toks[1] != "entity":
                self.err("%s: replaceitem must be 'replaceitem entity <target> <slotType> <slotId> <item> <amount> <data>'" % where)
                return
            self.need_selector(toks[2], where)
            if toks[3] not in ITEM_SLOTS:
                self.err("%s: slot type %r not whitelisted" % (where, toks[3]))
            if not INT_RE.match(toks[4]):
                self.err("%s: bad slot id %r" % (where, toks[4]))
            if toks[5] not in D.ITEM_IDS:
                self.err("%s: item %r not in 1.18.11 item whitelist" % (where, toks[5]))
            for t in toks[6:8]:
                if not INT_RE.match(t):
                    self.err("%s: bad replaceitem amount/data %r" % (where, t))
            return

        if cmd == "summon":
            if len(toks) < 5:
                self.err("%s: summon needs <entity> <x> <y> <z>" % where)
                return
            if toks[1] not in D.ENTITY_IDS and toks[1] not in VANILLA_TYPE_OK:
                self.err("%s: summon unknown entity %r" % (where, toks[1]))
            for t in toks[2:5]:
                if not is_num(t):
                    self.err("%s: bad summon coordinate %r" % (where, t))
            if len(toks) > 5:
                self.err("%s: summon has unexpected extra arguments" % where)
            return

        if cmd == "kill":
            if len(toks) != 2:
                self.err("%s: kill needs one selector" % where)
                return
            self.need_selector(toks[1], where)
            return

        if cmd == "tp":
            if len(toks) < 5:
                self.err("%s: tp needs <target> <x> <y> <z>" % where)
                return
            self.need_selector(toks[1], where)
            for t in toks[2:5]:
                if not is_num(t):
                    self.err("%s: bad tp coordinate %r" % (where, t))
            for t in toks[5:]:
                if not is_num(t):
                    self.err("%s: bad tp rotation %r" % (where, t))
            return

        if cmd in ("fill", "setblock"):
            want = 7 if cmd == "fill" else 4
            if len(toks) < want + 1:
                self.err("%s: %s needs coordinates + block" % (where, cmd))
                return
            for t in toks[1:want]:
                if not INT_RE.match(t):
                    self.err("%s: bad %s coordinate %r" % (where, cmd, t))
                    return
            block = toks[want]
            if block not in D.BLOCK_DATA:
                self.err("%s: block %r not in 1.18.11 block whitelist" % (where, block))
                return
            if len(toks) > want + 1:
                data = toks[want + 1]
                if not INT_RE.match(data) or int(data) not in D.BLOCK_DATA[block]:
                    self.err("%s: block data %r invalid for %s" % (where, data, block))
            if len(toks) > want + 2:
                mode = toks[want + 2]
                if mode not in ("destroy", "hollow", "keep", "outline", "replace"):
                    self.err("%s: bad %s mode %r" % (where, cmd, mode))
            if len(toks) > want + 3:
                self.err("%s: too many %s arguments" % (where, cmd))
            if cmd == "fill":
                c = [int(t) for t in toks[1:7]]
                vol = (abs(c[3] - c[0]) + 1) * (abs(c[4] - c[1]) + 1) * (abs(c[5] - c[2]) + 1)
                if vol > 32768:
                    self.err("%s: fill volume %d exceeds 32768" % (where, vol))
            return

        if cmd == "gamerule":
            if len(toks) < 2 or toks[1] not in D.GAMERULES:
                self.err("%s: unknown/unsupported gamerule %r" % (where, toks[1] if len(toks) > 1 else ""))
            elif len(toks) >= 3 and toks[2] not in ("true", "false") and not INT_RE.match(toks[2]):
                self.err("%s: bad gamerule value %r" % (where, toks[2]))
            return

        if cmd == "difficulty":
            if len(toks) != 2 or toks[1] not in ("peaceful", "easy", "normal", "hard"):
                self.err("%s: bad difficulty command" % where)
            return

        if cmd == "time":
            if len(toks) != 3 or toks[1] not in ("set", "add") or toks[2] not in ("day", "night", "noon", "midnight", "sunrise", "sunset"):
                self.err("%s: bad time command" % where)
            return

        if cmd == "weather":
            if len(toks) < 2 or toks[1] not in ("clear", "rain", "thunder"):
                self.err("%s: bad weather command" % where)
            return

        if cmd == "setworldspawn":
            if len(toks) != 4 or not all(INT_RE.match(t) for t in toks[1:4]):
                self.err("%s: setworldspawn needs <x> <y> <z>" % where)
            return

        if cmd == "tag":
            if len(toks) != 4 or toks[2] not in ("add", "remove") or not TAG_RE.match(toks[3]):
                self.err("%s: tag must be 'tag <target> add|remove <name>'" % where)
                return
            self.need_selector(toks[1], where)
            return

        if cmd == "scoreboard":
            self.check_scoreboard(toks, where)
            return

        if cmd == "function":
            # v1.2: nested /function is only allowed for the gated zone-2 tick and the Sun Gate trigger.
            # grove/tick -> grove/sands/tick (selector must carry o_slow=4 AND o_zp=1)
            # grove/sands/tick -> grove/sands/* (already inside the sleeping, gated function)
            if len(toks) != 2:
                self.err("%s: function needs exactly one function name" % where)
                return
            self.fn_calls.append((where, self._cmd_ctx[-1] if self._cmd_ctx else line, toks[1]))
            return

        self.err("%s: command %r is not in the 1.18.12 whitelist" % (where, cmd))
