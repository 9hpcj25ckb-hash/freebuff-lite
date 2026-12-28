#!/usr/bin/env python3
"""Tests for the BuffyAsk tweak package (v2: SpringBoard tweak + settings bundle).

Checks the built .deb (control fields, file layout, SpringBoard-only filter,
arm64 binaries, preference bundle plists, embedded endpoints and keys).
Exit code 0 means all checks passed.
"""

import argparse
import os
import plistlib
import re
import struct
import subprocess
import sys
import tempfile

FAILURES = []
CHECKS = 0

JB = "var/jb"
DYLIB_DIR = os.path.join(JB, "Library", "MobileSubstrate", "DynamicLibraries")
PREFS_BUNDLE = os.path.join(JB, "Library", "PreferenceBundles", "BuffyAskPrefs.bundle")
ENTRY_PLIST = os.path.join(JB, "Library", "PreferenceLoader", "Preferences", "BuffyAsk.plist")
DYLIB_NAME = "BuffyAsk.dylib"
FILTER_NAME = "BuffyAsk.plist"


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


def macho_info(data):
    """Return (is_64bit_thin, cputype, filetype, is_fat)."""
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


def read_bytes(path):
    with open(path, "rb") as handle:
        return handle.read()


def test_deb(deb_path):
    name = os.path.basename(deb_path)
    match = re.match(r"^com\.nirab\.buffyasktweak_([^_]+)_iphoneos-arm64\.deb$", name)
    check(match is not None,
          "deb file name is com.nirab.buffyasktweak_<version>_iphoneos-arm64.deb", name)
    check(dpkg_field(deb_path, "Package") == "com.nirab.buffyasktweak",
          "Package is com.nirab.buffyasktweak")
    check(dpkg_field(deb_path, "Name") == "BuffyAsk", "Display name is BuffyAsk")
    check(dpkg_field(deb_path, "Architecture") == "iphoneos-arm64",
          "Architecture is iphoneos-arm64")
    version = dpkg_field(deb_path, "Version")
    if match:
        check(version == match.group(1), "Version matches the deb file name", version)
    check(version == "0.2.0", "Version is 0.2.0", version)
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
        files.sort()

        required_files = [
            os.path.join(DYLIB_DIR, DYLIB_NAME),
            os.path.join(DYLIB_DIR, FILTER_NAME),
            os.path.join(PREFS_BUNDLE, "BuffyAskPrefs"),
            os.path.join(PREFS_BUNDLE, "Info.plist"),
            ENTRY_PLIST,
        ]
        for rel in required_files:
            check(rel in files, "deb contains " + rel)
        check(not any("BuffyBlob" in p or "buffyblob" in p.lower() for p in files),
              "deb does not contain the dropped BuffyBlob tweak", files)
        unexpected = [p for p in files if p not in required_files]
        check(len(unexpected) == 0, "deb holds only the expected files", unexpected)

        dylib_path = os.path.join(tmp, DYLIB_DIR, DYLIB_NAME)
        filter_path = os.path.join(tmp, DYLIB_DIR, FILTER_NAME)
        prefs_bin = os.path.join(tmp, PREFS_BUNDLE, "BuffyAskPrefs")
        prefs_info = os.path.join(tmp, PREFS_BUNDLE, "Info.plist")
        entry_path = os.path.join(tmp, ENTRY_PLIST)
        if not all(os.path.isfile(p) for p in (dylib_path, filter_path, prefs_bin, prefs_info, entry_path)):
            return None, version

        # Filter: SpringBoard only.
        filter_plist = plistlib.loads(read_bytes(filter_path))
        check(filter_plist == {"Filter": {"Bundles": ["com.apple.springboard"]}},
              "filter plist injects only into com.apple.springboard", filter_plist)

        # Tweak binary.
        dylib = read_bytes(dylib_path)
        is64, cputype, filetype, is_fat = macho_info(dylib)
        check(is64 and not is_fat, "tweak dylib is a thin 64-bit Mach-O")
        check(cputype == 0x0100000C, "tweak dylib cputype is arm64", hex(cputype))
        check(filetype == 6, "tweak dylib filetype is MH_DYLIB", filetype)

        tweak_strings = [
            b"buffy_ask_nirabkc77",
            b"buffy_btw_nirabkc77",
            b"buffy popup answer",
            b"9hpcj25ckb-hash",
            b"pt-inbox",
            b"api.github.com",
            b"from: pt reply ",
            b"from: pt compose",
            b"media: ",
            b"pt: ",
            b"Type your own reply",
            b"githubToken",
            b"githubOwner",
            b"githubRepo",
            b"ntfyPromptTopic",
            b"showReplyBox",
            b"input",
            b"com.nirab.buffyasktweak",
        ]
        for needle in tweak_strings:
            check(needle in dylib, "tweak dylib contains " + needle.decode("ascii"))
        check(b"litterbox" not in dylib, "tweak dylib has no media upload code")

        # Settings bundle binary.
        prefs = read_bytes(prefs_bin)
        is64, cputype, filetype, is_fat = macho_info(prefs)
        check(is64 and not is_fat, "prefs binary is a thin 64-bit Mach-O")
        check(cputype == 0x0100000C, "prefs binary cputype is arm64", hex(cputype))
        check(filetype in (6, 8), "prefs binary is MH_DYLIB or MH_BUNDLE", filetype)

        prefs_strings = [
            b"BuffyAskPrefsListController",
            b"api.github.com",
            b"9hpcj25ckb-hash",
            b"pt-inbox",
            b"from: pt compose",
            b"media: ",
            b"pt: ",
            b"litterbox.catbox.moe",
            b"catbox.moe/user/api.php",
            b"72h",
            b"githubToken",
            b"githubOwner",
            b"githubRepo",
            b"ntfyPromptTopic",
            b"showReplyBox",
            b"buffy_ask_nirabkc77",
            b"com.nirab.buffyasktweak",
            b"Test connection",
            b"Send to Buffy",
            b"Pick image or video from Photos",
            b"Message Buffy",
            b"public.image",
            b"public.movie",
        ]
        for needle in prefs_strings:
            check(needle in prefs, "prefs binary contains " + needle.decode("ascii"))

        # Bundle Info.plist.
        info = plistlib.loads(read_bytes(prefs_info))
        check(info.get("CFBundleIdentifier") == "com.nirab.buffyasktweak.prefs",
              "prefs bundle identifier", info.get("CFBundleIdentifier"))
        check(info.get("CFBundleExecutable") == "BuffyAskPrefs",
              "prefs bundle executable name", info.get("CFBundleExecutable"))
        check(info.get("NSPrincipalClass") == "BuffyAskPrefsListController",
              "prefs principal class", info.get("NSPrincipalClass"))
        usage = info.get("NSPhotoLibraryUsageDescription")
        check(isinstance(usage, str) and len(usage) > 10,
              "prefs Info.plist has NSPhotoLibraryUsageDescription", usage)

        # PreferenceLoader entry.
        entry = plistlib.loads(read_bytes(entry_path))
        entry_dict = entry.get("entry") if isinstance(entry, dict) else None
        check(isinstance(entry_dict, dict), "PreferenceLoader plist has an entry dict", entry)
        if isinstance(entry_dict, dict):
            check(entry_dict.get("bundle") == "BuffyAskPrefs",
                  "entry bundle is BuffyAskPrefs", entry_dict.get("bundle"))
            check(entry_dict.get("detail") == "BuffyAskPrefsListController",
                  "entry detail class is BuffyAskPrefsListController", entry_dict.get("detail"))
            check(entry_dict.get("cell") == "PSLinkCell", "entry cell is PSLinkCell",
                  entry_dict.get("cell"))
            check(entry_dict.get("label") == "BuffyAsk", "entry label is BuffyAsk",
                  entry_dict.get("label"))
        return dylib, version


def main():
    parser = argparse.ArgumentParser(description="Test the BuffyAsk tweak package")
    parser.add_argument("deb", help="path to the built .deb")
    args = parser.parse_args()

    dylib, version = test_deb(args.deb)
    print("deb version: " + str(version))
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
