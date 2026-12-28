#!/usr/bin/env python3
"""Tests for the BuffyBlob tweak package and its example config.

Checks the built .deb (control fields, file list, SpringBoard-only filter,
arm64 dylib, embedded default settings) and the example JSON config.
Exit code 0 means all checks passed.
"""

import argparse
import json
import os
import plistlib
import re
import struct
import subprocess
import sys
import tempfile

FAILURES = []
CHECKS = 0

DYNAMIC_DIR = os.path.join("var", "jb", "Library", "MobileSubstrate", "DynamicLibraries")
DYLIB_NAME = "BuffyBlob.dylib"
PLIST_NAME = "BuffyBlob.plist"


def check(condition, label, detail=""):
    global CHECKS
    CHECKS += 1
    if condition:
        print("ok   " + label)
    else:
        print("FAIL " + label + (": " + str(detail) if detail else ""))
        FAILURES.append(label)
    return bool(condition)


def dpkg_field(deb_path, field):
    out = subprocess.run(
        ["dpkg-deb", "-f", deb_path, field],
        capture_output=True, text=True, check=True,
    )
    return out.stdout.strip()


def macho_arm64_dylib(data):
    """Return (is_64bit_macho, cputype, filetype, is_fat)."""
    if len(data) < 16:
        return (False, 0, 0, False)
    magic_le = struct.unpack_from("<I", data, 0)[0]
    if magic_le in (0xfeedfacf, 0xfeedface):
        _magic, cputype, _sub, filetype = struct.unpack_from("<IIII", data, 0)
        return (magic_le == 0xfeedfacf, cputype, filetype, False)
    magic_be = struct.unpack_from(">I", data, 0)[0]
    if magic_be in (0xfeedfacf, 0xfeedface):
        _magic, cputype, _sub, filetype = struct.unpack_from(">IIII", data, 0)
        return (magic_be == 0xfeedfacf, cputype, filetype, False)
    if magic_le in (0xcafebabe, 0xbebafeca):
        return (True, 0, 0, True)
    return (False, 0, 0, False)


def test_deb(deb_path):
    name = os.path.basename(deb_path)
    match = re.match(r"^com\.nirab\.buffyblobtweak_([^_]+)_iphoneos-arm64\.deb$", name)
    check(match is not None,
          "deb file name is com.nirab.buffyblobtweak_<version>_iphoneos-arm64.deb", name)
    check(dpkg_field(deb_path, "Package") == "com.nirab.buffyblobtweak",
          "Package is com.nirab.buffyblobtweak")
    check(dpkg_field(deb_path, "Name") == "BuffyBlob", "Display name is BuffyBlob")
    check(dpkg_field(deb_path, "Architecture") == "iphoneos-arm64",
          "Architecture is iphoneos-arm64")
    version = dpkg_field(deb_path, "Version")
    if match:
        check(version == match.group(1), "Version matches the deb file name", version)
    depends = dpkg_field(deb_path, "Depends")
    check("ellekit | mobilesubstrate" in depends,
          "Depends includes ellekit | mobilesubstrate", depends)
    check("firmware (>= 17.0)" in depends, "Depends includes firmware (>= 17.0)", depends)

    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["dpkg-deb", "-x", deb_path, tmp], check=True)
        files = []
        for root, _dirs, names in os.walk(tmp):
            for item in names:
                files.append(os.path.relpath(os.path.join(root, item), tmp))
        check(len(files) == 2, "deb holds exactly two files", files)
        check(not any("BuffyAsk" in p for p in files),
              "deb does not touch the BuffyAsk tweak", files)

        dylib_path = os.path.join(tmp, DYNAMIC_DIR, DYLIB_NAME)
        plist_path = os.path.join(tmp, DYNAMIC_DIR, PLIST_NAME)
        check(os.path.isfile(dylib_path), DYNAMIC_DIR + "/" + DYLIB_NAME + " is present")
        check(os.path.isfile(plist_path), DYNAMIC_DIR + "/" + PLIST_NAME + " is present")
        if not (os.path.isfile(dylib_path) and os.path.isfile(plist_path)):
            return None, None

        with open(plist_path, "rb") as handle:
            filter_plist = plistlib.load(handle)
        check(filter_plist == {"Filter": {"Bundles": ["com.apple.springboard"]}},
              "filter plist injects only into com.apple.springboard", filter_plist)

        with open(dylib_path, "rb") as handle:
            dylib = handle.read()
        is64, cputype, filetype, is_fat = macho_arm64_dylib(dylib)
        check(is64 and not is_fat, "dylib is a thin 64-bit Mach-O")
        check(cputype == 0x0100000C, "dylib cputype is arm64", hex(cputype))
        check(filetype == 6, "dylib filetype is MH_DYLIB", filetype)

        required = [
            b"buffy_btw_nirabkc77",
            b"buffy_blob_reply_nirabkc77",
            b"buffy blob chat",
            b"com.nirab.buffyblobtweak.json",
            b"com.nirab.buffyblobtweak",
            b"hotZone", b"width", b"height", b"top", b"centerXOffset",
            b"windowLevelExtra", b"chatInputStyle", b"brightnessLevel",
            b"ntfyServer", b"sendTopic", b"replyTopic", b"sendTitle",
            b"apps", b"bundleID", b"inline", b"alert",
            b"BuffyBlob",
        ]
        for needle in required:
            check(needle in dylib, "dylib contains " + needle.decode("ascii"))
        check(b"buffy_ask_nirabkc77" not in dylib,
              "dylib does not use the BuffyAsk ask topic")
        return dylib, version


def test_config(config_path, dylib):
    with open(config_path, "r", encoding="utf-8") as handle:
        cfg = json.load(handle)
    check(isinstance(cfg, dict), "example config is a JSON object")
    if not isinstance(cfg, dict):
        return
    check(cfg.get("ntfyServer") == "https://ntfy.sh", "ntfyServer default", cfg.get("ntfyServer"))
    check(cfg.get("sendTopic") == "buffy_btw_nirabkc77", "sendTopic default", cfg.get("sendTopic"))
    check(cfg.get("replyTopic") == "buffy_blob_reply_nirabkc77",
          "replyTopic default", cfg.get("replyTopic"))
    check(cfg.get("sendTitle") == "buffy blob chat", "sendTitle default", cfg.get("sendTitle"))

    zone = cfg.get("hotZone")
    check(isinstance(zone, dict), "hotZone is an object")
    if isinstance(zone, dict):
        for key, low, high in (("width", 44, 800), ("height", 16, 240)):
            value = zone.get(key)
            check(isinstance(value, (int, float)) and low <= value <= high,
                  "hotZone." + key + " is between %d and %d" % (low, high), value)
        check(isinstance(zone.get("top"), (int, float)) and 0 <= zone["top"] <= 800,
              "hotZone.top is between 0 and 800", zone.get("top"))
        check(isinstance(zone.get("centerXOffset"), (int, float))
              and -4000 <= zone["centerXOffset"] <= 4000,
              "hotZone.centerXOffset is between -4000 and 4000", zone.get("centerXOffset"))
    check(isinstance(cfg.get("windowLevelExtra"), (int, float))
          and 1 <= cfg["windowLevelExtra"] <= 500000,
          "windowLevelExtra is a number between 1 and 500000", cfg.get("windowLevelExtra"))
    check(cfg.get("chatInputStyle") in ("inline", "alert"),
          "chatInputStyle is inline or alert", cfg.get("chatInputStyle"))
    check(isinstance(cfg.get("brightnessLevel"), (int, float))
          and 0.05 <= cfg["brightnessLevel"] <= 1.0,
          "brightnessLevel is between 0.05 and 1.0", cfg.get("brightnessLevel"))

    apps = cfg.get("apps")
    check(isinstance(apps, list) and 1 <= len(apps) <= 5,
          "apps is a list with 1 to 5 entries", len(apps) if isinstance(apps, list) else apps)
    if isinstance(apps, list):
        for index, entry in enumerate(apps):
            ok = False
            if isinstance(entry, str):
                ok = entry.strip() != ""
            elif isinstance(entry, dict):
                bid = entry.get("bundleID")
                app_name = entry.get("name")
                ok = (isinstance(bid, str) and bid.strip() != "") or (
                    isinstance(app_name, str) and app_name.strip() != "")
            check(ok, "apps[%d] is a string or has bundleID/name" % index, entry)

    if dylib is not None:
        for key in ("ntfyServer", "sendTopic", "replyTopic", "sendTitle"):
            value = cfg.get(key)
            if isinstance(value, str):
                check(value.encode("utf-8") in dylib,
                      "example value for " + key + " is in the dylib defaults", value)
        for key in ("hotZone", "width", "height", "top", "centerXOffset", "windowLevelExtra",
                    "chatInputStyle", "brightnessLevel", "apps"):
            check(key.encode("utf-8") in dylib, "dylib has the " + key + " config key")
        for style in ("inline", "alert"):
            check(style.encode("utf-8") in dylib, "dylib supports chatInputStyle " + style)
    else:
        print("skip example-vs-dylib checks: dylib was not available")


def main():
    parser = argparse.ArgumentParser(description="Test the BuffyBlob tweak package")
    parser.add_argument("deb", help="path to the built .deb")
    parser.add_argument("--config", default=None, help="path to config.example.json")
    args = parser.parse_args()

    dylib, version = test_deb(args.deb)
    print("deb version: " + str(version))
    if args.config:
        test_config(args.config, dylib)

    print("")
    if FAILURES:
        print("%d of %d checks failed:" % (len(FAILURES), CHECKS))
        for item in FAILURES:
            print(" - " + item)
        return 1
    print("All %d checks passed." % CHECKS)
    return 0


if __name__ == "__main__":
    sys.exit(main())
