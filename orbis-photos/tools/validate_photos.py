#!/usr/bin/env python3
"""Validate the Orbis Photos .deb and its sources. Pure Python 3 stdlib.

Checks the package structure, control fields, scripts, payload paths, app
Info.plist, icons, Mach-O executable, md5sums, and the source rules in
validate_photos_sources.py.
"""
import argparse
import hashlib
import io
import plistlib
import struct
import sys
import tarfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from validate_photos_sources import check_sources  # noqa: E402
from validate_photos_v12 import check_v12_sources  # noqa: E402
from validate_photos_v12_media import check_v12_media  # noqa: E402
from validate_photos_aux import check_aux  # noqa: E402

BUNDLE_ID = "com.nirab.orbisphotos"
APP_NAME = "OrbisPhotos"
DISPLAY_NAME = "Orbis Photos"
APP_PREFIX = "var/jb/Applications/OrbisPhotos.app/"
PREFS_BUNDLE_ID = "com.nirab.orbisphotos.prefs"
TWEAK_ID = "com.nirab.orbisphotos.tweak"
PREFS_PREFIX = "var/jb/Library/PreferenceBundles/OrbisPhotosPrefs.bundle/"
LOADER_PLIST = "var/jb/Library/PreferenceLoader/Preferences/OrbisPhotos.plist"
TWEAK_PREFIX = "var/jb/Library/MobileSubstrate/DynamicLibraries/"
TWEAK_DYLIB = TWEAK_PREFIX + "OrbisPhotos.dylib"
TWEAK_PLIST = TWEAK_PREFIX + "OrbisPhotos.plist"
EXPECTED_ICONS = {
    "Icon-29.png": 29,
    "Icon-29@2x.png": 58,
    "Icon-40.png": 40,
    "Icon-40@2x.png": 80,
    "Icon-76.png": 76,
    "Icon-76@2x.png": 152,
    "Icon-83.5@2x.png": 167,
}
ORIENTATIONS = [
    "UIInterfaceOrientationPortrait",
    "UIInterfaceOrientationPortraitUpsideDown",
    "UIInterfaceOrientationLandscapeLeft",
    "UIInterfaceOrientationLandscapeRight",
]
LIB_DIRS = ("/usr/lib/", "/System/Library/Frameworks/", "/System/Library/PrivateFrameworks/")


class Checker:
    def __init__(self):
        self.passed = 0
        self.errors = []

    def check(self, cond, message):
        if cond:
            self.passed += 1
        else:
            self.errors.append(message)
        return bool(cond)

    def eq(self, actual, expected, label):
        return self.check(actual == expected, "%s: expected %r, got %r" % (label, expected, actual))


def read_ar(data):
    if data[:8] != b"!<arch>\n":
        raise ValueError("not an ar archive")
    members = []
    pos = 8
    while pos < len(data):
        header = data[pos:pos + 60]
        if len(header) < 60:
            raise ValueError("short ar header")
        pos += 60
        name = header[:16].decode("ascii").strip().rstrip("/")
        size = int(header[48:58].decode("ascii").strip())
        members.append((name, data[pos:pos + size]))
        pos += size + (size % 2)
    return members


def read_tar_gz(data):
    entries = {}
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
        for info in tar.getmembers():
            name = info.name
            while name.startswith("./"):
                name = name[2:]
            name = name.rstrip("/")
            if not name:
                continue
            if info.isdir():
                entries[name] = {"type": "dir", "mode": info.mode, "data": b""}
            elif info.isfile():
                handle = tar.extractfile(info)
                entries[name] = {"type": "file", "mode": info.mode, "data": handle.read() if handle else b""}
            else:
                entries[name] = {"type": "other", "mode": info.mode, "data": b""}
    return entries


def check_icons(c, data_files, icon_files):
    c.check(len(icon_files) > 0, "CFBundleIcons~ipad lists icon files")
    c.check(isinstance(icon_files, list), "CFBundleIconFiles is an array")
    bases = icon_files if isinstance(icon_files, list) else []
    for base in bases:
        present = [name for name in EXPECTED_ICONS if name == base + ".png" or name == base + "@2x.png"]
        c.check(len(present) > 0, "icon base %r has a PNG file" % base)
    for name, side in EXPECTED_ICONS.items():
        entry = data_files.get(APP_PREFIX + name)
        if not c.check(entry is not None, "icon file missing: " + name):
            continue
        raw = entry["data"]
        ok = len(raw) > 33 and raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR"
        if not c.check(ok, "icon is a PNG: " + name):
            continue
        width, height = struct.unpack(">II", raw[16:24])
        c.eq((width, height), (side, side), "icon size " + name)


def check_macho(c, exe_entry):
    if not c.check(exe_entry is not None, "executable missing"):
        return []
    c.check((exe_entry["mode"] & 0o111) != 0, "executable mode bit is set")
    data = exe_entry["data"]
    c.check(100000 <= len(data) <= 8 * 1024 * 1024, "executable size is plausible (%d bytes)" % len(data))
    if not c.check(len(data) >= 32, "executable has a Mach-O header"):
        return []
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags, reserved = struct.unpack_from("<IIIIIIII", data, 0)
    c.eq(hex(magic), "0xfeedfacf", "Mach-O 64-bit magic")
    c.eq(cputype, 0x0100000C, "CPU type arm64")
    c.eq(filetype, 2, "Mach-O file type MH_EXECUTE")
    off = 32
    has_signature = False
    dylibs = []
    for _ in range(ncmds):
        if off + 8 > len(data):
            break
        cmd, cmdsize = struct.unpack_from("<II", data, off)
        if cmdsize < 8:
            break
        if cmd == 0x1D:
            has_signature = True
        elif cmd == 0x0C:  # LC_LOAD_DYLIB
            stroff = struct.unpack_from("<I", data, off + 8)[0]
            start = off + stroff
            end = data.find(b"\x00", start)
            if end > start:
                dylibs.append(data[start:end].decode("ascii", "replace"))
        off += cmdsize
    c.check(has_signature, "LC_CODE_SIGNATURE is present (signed)")
    c.check(data.find(BUNDLE_ID.encode("ascii")) >= 0, "signing identifier is embedded")
    for lib in dylibs:
        c.check(lib.startswith(LIB_DIRS), "only system libraries are linked: %r" % lib)
    c.check(any("UIKit.framework/UIKit" in lib for lib in dylibs), "links UIKit")
    c.check(any("Photos.framework/Photos" in lib for lib in dylibs), "links Photos")
    c.check(any("PhotosUI.framework/PhotosUI" in lib for lib in dylibs), "links PhotosUI")
    c.check(any("AVKit.framework/AVKit" in lib for lib in dylibs), "links AVKit")
    c.check(not any("swift" in lib.lower() for lib in dylibs), "no Swift runtime dependency")
    for key in ("platform-application", "com.apple.private.security.no-sandbox",
                "com.apple.private.security.container-required",
                "com.apple.private.security.storage.AppBundles",
                "com.apple.private.security.storage.AppDataContainers",
                "application-identifier", "keychain-access-groups"):
        c.check(data.find(key.encode("ascii")) >= 0, "embedded entitlement: " + key)
    return dylibs


def main():
    here = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(description="Validate an Orbis Photos .deb.")
    parser.add_argument("deb", help="Path to the .deb file.")
    parser.add_argument("--source-dir", default=str(here), help="orbis-photos folder (default: parent of tools/).")
    args = parser.parse_args()

    root = Path(args.source_dir).resolve()
    version = (root / "VERSION").read_text(encoding="utf-8").strip()
    deb = Path(args.deb)
    c = Checker()

    if not c.check(deb.is_file(), "deb file exists: %s" % deb):
        print("VALIDATION FAILED")
        for error in c.errors:
            print("  FAIL: " + error)
        return 1
    raw_deb = deb.read_bytes()
    print("Orbis Photos package validation")
    print("  deb:    %s" % deb)
    print("  size:   %d bytes" % len(raw_deb))
    print("  sha256: %s" % hashlib.sha256(raw_deb).hexdigest())

    try:
        members = read_ar(raw_deb)
    except Exception as error:  # noqa: BLE001 - report any parse error
        print("VALIDATION FAILED: cannot read ar archive: %s" % error)
        return 1
    names = [name for name, _ in members]
    mdict = dict(members)
    c.eq(names, ["debian-binary", "control.tar.gz", "data.tar.gz"], "deb member order")
    c.eq(mdict.get("debian-binary"), b"2.0\n", "debian-binary content")

    control_entries = {}
    data_entries = {}
    if c.check("control.tar.gz" in mdict, "control.tar.gz present"):
        control_entries = read_tar_gz(mdict["control.tar.gz"])
    if c.check("data.tar.gz" in mdict, "data.tar.gz present"):
        data_entries = read_tar_gz(mdict["data.tar.gz"])

    # --- control ---
    control_raw = control_entries.get("control", {}).get("data", b"")
    control = control_raw.decode("utf-8", "replace")
    fields = {}
    for line in control.splitlines():
        if not line or line[0] in " \t":
            continue
        if ":" in line:
            key, value = line.split(":", 1)
            fields[key.strip()] = value.strip()
    c.eq(fields.get("Package"), BUNDLE_ID, "control Package")
    c.eq(fields.get("Version"), version, "control Version matches VERSION")
    c.eq(fields.get("Architecture"), "iphoneos-arm64", "control Architecture (rootless)")
    c.check("firmware (>= 15.0)" in fields.get("Depends", ""), "control Depends has firmware (>= 15.0)")
    c.check(bool(fields.get("Name")), "control Name present")
    c.check(bool(fields.get("Description")), "control Description present")
    c.check(bool(fields.get("Maintainer")), "control Maintainer present")
    c.check(fields.get("Installed-Size", "").isdigit() and int(fields["Installed-Size"]) > 0,
            "control Installed-Size is a positive number")
    c.check("control" in control_entries and (control_entries["control"]["mode"] & 0o777) == 0o644,
            "control file mode 0644")

    postinst = control_entries.get("postinst", {})
    postinst_text = postinst.get("data", b"").decode("utf-8", "replace")
    c.check(bool(postinst), "postinst present")
    c.check((postinst.get("mode", 0) & 0o111) != 0, "postinst is executable")
    c.check(postinst_text.startswith("#!/bin/sh"), "postinst starts with #!/bin/sh")
    c.check("/var/jb/usr/bin/uicache -p /var/jb/Applications/OrbisPhotos.app" in postinst_text,
            "postinst runs /var/jb/usr/bin/uicache -p /var/jb/Applications/OrbisPhotos.app")
    c.check(postinst_text.rstrip().endswith("exit 0"), "postinst ends with exit 0")

    postrm = control_entries.get("postrm", {})
    postrm_text = postrm.get("data", b"").decode("utf-8", "replace")
    c.check(bool(postrm), "postrm present")
    c.check((postrm.get("mode", 0) & 0o111) != 0, "postrm is executable")
    c.check(BUNDLE_ID in postrm_text and postrm_text.rstrip().endswith("exit 0"),
            "postrm unregisters the bundle id and exits 0")

    # --- payload paths ---
    exe_name = APP_NAME
    allowed_app = {APP_PREFIX + "Info.plist", APP_PREFIX + exe_name}
    allowed_app.update(APP_PREFIX + name for name in EXPECTED_ICONS)
    allowed_prefs = {PREFS_PREFIX + "Info.plist", PREFS_PREFIX + "OrbisPhotosPrefs", PREFS_PREFIX + "icon.png"}
    allowed_tweak = {TWEAK_DYLIB, TWEAK_PLIST}
    allowed_files = allowed_app | allowed_prefs | allowed_tweak | {LOADER_PLIST}
    allowed_roots = (APP_PREFIX, PREFS_PREFIX, LOADER_PLIST, TWEAK_DYLIB, TWEAK_PLIST)
    data_files = {}
    for name, entry in data_entries.items():
        if entry["type"] == "file":
            data_files[name] = entry
            allowed_path = any(name == root or (root.endswith("/") and name.startswith(root)) for root in allowed_roots)
            c.check(allowed_path, "payload file under an allowed payload path: " + name)
            c.check(name in allowed_files, "payload file is an expected file: " + name)
        elif entry["type"] == "dir":
            parent_of_payload = any(path.startswith(name + "/") for path in allowed_files)
            c.check(parent_of_payload, "payload directory is a parent of a payload file: " + name)
        else:
            c.check(False, "unexpected payload entry type: " + name)
    for bad in (".DS_Store", "__MACOSX", ".toolchain", ".ref", "build/"):
        c.check(not any(bad in name for name in data_entries), "payload has no " + bad)
    c.check(not any("_CodeSignature" in name for name in data_entries),
            "no _CodeSignature folder (ldid signing only)")

    md5_text = control_entries.get("md5sums", {}).get("data", b"").decode("utf-8", "replace")
    listed = {}
    for line in md5_text.splitlines():
        if not line.strip():
            continue
        if "  " in line:
            digest, path = line.split("  ", 1)
            listed[path] = digest
    c.eq(sorted(listed), sorted(data_files), "md5sums lists every payload file")
    for name, entry in data_files.items():
        c.eq(hashlib.md5(entry["data"]).hexdigest(), listed.get(name), "md5 " + name)

    # --- Info.plist ---
    info_entry = data_files.get(APP_PREFIX + "Info.plist")
    info = {}
    if c.check(info_entry is not None, "Info.plist in the app bundle"):
        try:
            info = plistlib.loads(info_entry["data"])
        except Exception as error:  # noqa: BLE001
            c.check(False, "Info.plist parses: %s" % error)
    c.eq(info.get("CFBundleIdentifier"), BUNDLE_ID, "CFBundleIdentifier")
    c.eq(info.get("CFBundleExecutable"), APP_NAME, "CFBundleExecutable")
    c.eq(info.get("CFBundleDisplayName"), DISPLAY_NAME, "CFBundleDisplayName")
    c.eq(info.get("CFBundleName"), DISPLAY_NAME, "CFBundleName")
    c.eq(info.get("CFBundleShortVersionString"), version, "CFBundleShortVersionString matches VERSION")
    c.eq(info.get("CFBundleVersion"), version, "CFBundleVersion matches VERSION")
    c.eq(info.get("CFBundlePackageType"), "APPL", "CFBundlePackageType")
    c.eq(info.get("MinimumOSVersion"), "15.0", "MinimumOSVersion")
    c.eq(info.get("UIDeviceFamily"), [2], "UIDeviceFamily (iPad)")
    c.eq(info.get("CFBundleSupportedPlatforms"), ["iPhoneOS"], "CFBundleSupportedPlatforms")
    c.check(info.get("LSRequiresIPhoneOS") is True, "LSRequiresIPhoneOS")
    c.check(info.get("UIRequiresFullScreen") is True, "UIRequiresFullScreen")
    c.check("UILaunchScreen" in info, "UILaunchScreen present")
    c.check(info.get("UIViewControllerBasedStatusBarAppearance") is True,
            "UIViewControllerBasedStatusBarAppearance")
    c.eq(info.get("UIUserInterfaceStyle"), "Dark", "UIUserInterfaceStyle is Dark")
    usage = info.get("NSPhotoLibraryUsageDescription")
    c.check(isinstance(usage, str) and len(usage) > 10, "NSPhotoLibraryUsageDescription is set")
    add_usage = info.get("NSPhotoLibraryAddUsageDescription")
    c.check(isinstance(add_usage, str) and len(add_usage) > 10, "NSPhotoLibraryAddUsageDescription is set")
    c.check(info.get("PHPhotoLibraryPreventAutomaticLimitedAccessAlert") is True,
            "PHPhotoLibraryPreventAutomaticLimitedAccessAlert is true")
    url_types = info.get("CFBundleURLTypes", [])
    schemes = []
    if isinstance(url_types, list):
        for item in url_types:
            if isinstance(item, dict) and isinstance(item.get("CFBundleURLSchemes"), list):
                schemes.extend(item["CFBundleURLSchemes"])
    c.check("orbisphotos" in schemes, "Info.plist registers the orbisphotos URL scheme")
    orientations = info.get("UISupportedInterfaceOrientations~ipad", [])
    for orientation in ORIENTATIONS:
        c.check(orientation in orientations, "iPad orientation " + orientation)
    icons_block = info.get("CFBundleIcons~ipad", {})
    primary = icons_block.get("CFBundlePrimaryIcon", {}) if isinstance(icons_block, dict) else {}
    icon_files = primary.get("CFBundleIconFiles", []) if isinstance(primary, dict) else []
    check_icons(c, data_files, icon_files)

    # --- executable ---
    exe_name = info.get("CFBundleExecutable", APP_NAME)
    embedded = data_files.get(APP_PREFIX + exe_name, {}).get("data", b"")
    c.check(embedded.find(b"application-identifier") >= 0 and embedded.find(b"keychain-access-groups") >= 0,
            "app signature embeds Keychain entitlements")
    dylibs = check_macho(c, data_files.get(APP_PREFIX + exe_name))
    print("  dylibs: %d system libraries" % len(dylibs))
    for lib in dylibs:
        print("    " + lib)

    # --- app bundle contents ---
    for name in data_files:
        if name.startswith(APP_PREFIX):
            c.check(name in allowed_app, "unexpected file in the app bundle: " + name)

    # --- auxiliary payload (prefs bundle + tweak) ---
    check_aux(c, data_files, version)

    # --- sources ---
    if root.is_dir() and (root / "app").is_dir():
        check_sources(c, root)
        check_v12_sources(c, root)
        check_v12_media(c, root)
    else:
        c.check(False, "source folder not found: %s" % root)

    print("  checks: %d passed, %d failed" % (c.passed, len(c.errors)))
    if c.errors:
        print("VALIDATION FAILED")
        for error in c.errors:
            print("  FAIL: " + error)
        return 1
    print("VALIDATION PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
