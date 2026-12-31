#!/usr/bin/env python3
"""Build Orbis Grove (Minecraft Bedrock 1.18.12 pure-JSON addon).

Usage (from the repo root or anywhere):
    python3 mcpe-hytale/tools/build_orbis.py

Outputs:
    mcpe-hytale/build/OrbisGrove_BP/...   behavior pack source tree
    mcpe-hytale/build/OrbisGrove_RP/...   resource pack source tree
    mcpe-hytale/assets/...                original art (items, pack icon)
    mcpe-hytale/dist/OrbisGrove.mcaddon   BP + RP zipped together
It then runs validate_orbis.py on the result and exits non-zero on any error.
"""
import json
import os
import shutil
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.dirname(HERE)          # mcpe-hytale/
REPO = os.path.dirname(BASE)
sys.path.insert(0, HERE)

import orbis_art as A          # noqa: E402
import orbis_art_deep          # noqa: E402,F401  (v1.4: registers the six Deepworks item icons in orbis_art)
import orbis_defs as D         # noqa: E402
import orbis_funcs_b as F      # noqa: E402
import validate_orbis_b as V   # noqa: E402

BUILD = os.path.join(BASE, "build")
BP = os.path.join(BUILD, "OrbisGrove_BP")
RP = os.path.join(BUILD, "OrbisGrove_RP")
DIST = os.path.join(BASE, "dist")
ZIP_PATH = os.path.join(DIST, "OrbisGrove.mcaddon")
ASSETS = os.path.join(BASE, "assets")

FORBIDDEN_COMMAND_TOKENS = ("hasitem",)


def write_text(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def write_json(path, obj):
    write_text(path, json.dumps(obj, indent=2, ensure_ascii=False) + "\n")


def write_func(path, lines):
    text = "\n".join(lines).rstrip() + "\n"
    write_text(path, text)


def build():
    if os.path.isdir(BUILD):
        shutil.rmtree(BUILD)
    os.makedirs(BP)
    os.makedirs(RP)
    os.makedirs(DIST, exist_ok=True)
    os.makedirs(ASSETS, exist_ok=True)

    specs = A.build_entity_specs()
    icon = A.pack_icon_image()

    # ------------------------------------------------------------------ BP
    write_json(os.path.join(BP, "manifest.json"), D.bp_manifest())
    A.write_png(os.path.join(BP, "pack_icon.png"), icon)
    for ent in D.ENTITIES:
        write_json(os.path.join(BP, "entities", ent["short"] + ".json"), D.bp_entity(ent))
    for name, table in D.LOOT_TABLES.items():
        write_json(os.path.join(BP, "loot_tables", "entities", name + ".json"), table)
    funcs = F.build_functions()
    for name, lines in sorted(funcs.items()):
        write_func(os.path.join(BP, "functions", name + ".mcfunction"), lines)
    write_json(os.path.join(BP, "functions", "tick.json"), D.TICK_JSON)

    # ------------------------------------------------------------------ RP
    write_json(os.path.join(RP, "manifest.json"), D.rp_manifest())
    A.write_png(os.path.join(RP, "pack_icon.png"), icon)
    write_json(os.path.join(RP, "render_controllers", "orbis.render_controllers.json"), D.RENDER_CONTROLLER)
    write_json(os.path.join(RP, "animations", "orbis.animation.json"), D.ANIMATIONS)
    for ent in D.ENTITIES:
        short = ent["short"]
        write_json(os.path.join(RP, "entity", short + ".entity.json"), D.client_entity(ent))
        write_json(os.path.join(RP, "models", "entity", "orbis", short + ".geo.json"), A.geometry_json(specs[short]))
        tex = A.paint_entity_texture(specs[short])
        A.write_png(os.path.join(RP, "textures", "entity", "orbis", short + ".png"), tex)
    for tpath, artist in D.ITEM_TEXTURES.items():
        A.write_png(os.path.join(RP, tpath), A.item_image(artist))
    write_text(os.path.join(RP, "texts", "en_US.lang"), "\n".join(D.LANG_LINES) + "\n")

    # ------------------------------------------------------- standalone art
    for artist, rel in D.ASSET_COPIES.items():
        A.write_png(os.path.join(BASE, rel), A.item_image(artist))
    A.write_png(os.path.join(ASSETS, "pack_icon.png"), icon)

    # ------------------------------------------------------------------ zip
    files = []
    for root, prefix in ((BP, "OrbisGrove_BP"), (RP, "OrbisGrove_RP")):
        for p in sorted(V.Validator(root, RP).walk(root)):
            arc = prefix + "/" + os.path.relpath(p, root).replace(os.sep, "/")
            files.append((p, arc))
    if os.path.exists(ZIP_PATH):
        os.remove(ZIP_PATH)
    with zipfile.ZipFile(ZIP_PATH, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for p, arc in sorted(files, key=lambda t: t[1]):
            zi = zipfile.ZipInfo(arc, date_time=(2026, 1, 1, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = 0o644 << 16
            with open(p, "rb") as f:
                z.writestr(zi, f.read())

    return funcs, len(files)


def main():
    funcs, nfiles = build()
    errors, stats = V.validate_build(BP, RP, ZIP_PATH)
    print("== Orbis Grove build ==")
    print("  packs written:   %d files (%d functions)" % (nfiles, len(funcs)))
    print("  JSON files:      %s" % stats.get("json_files"))
    print("  command lines:   %s" % stats.get("command_lines"))
    print("  tick lines:      %s (budget 124: %s every tick, %s slow-gated; v1.1 was 124 / 70 / 54)" % (
        stats.get("tick_command_lines"), stats.get("tick_every_tick_lines"), stats.get("tick_slow_lines")))
    print("  sands tick:      %s lines (zone-2 slow tick, sleeps unless o_zp=1)" % stats.get("sands_tick_lines"))
    print("  BP entities:     %s / RP client entities: %s" % (stats.get("bp_entities"), stats.get("client_entities")))
    print("  item textures:   %s / loot tables: %s" % (stats.get("item_textures"), stats.get("loot_tables")))
    print("  unique UUIDs:    %s" % stats.get("uuids"))
    print("  commands used:   %s" % ", ".join(stats.get("used_commands", [])))
    print("  zip entries:     %s" % stats.get("zip_entries"))
    print("  zip size:        %s bytes" % stats.get("zip_size"))
    print("  zip sha256:      %s" % stats.get("zip_sha256"))
    print("  zip path:        %s" % ZIP_PATH)
    if errors:
        print("VALIDATION FAILED: %d error(s)" % len(errors))
        for e in errors:
            print("  - " + e)
        return 1
    print("VALIDATION PASSED: all checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
