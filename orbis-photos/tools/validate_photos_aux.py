"""Auxiliary payload checks for Orbis Photos: Settings app preference bundle and
SpringBoard Photos override tweak (Mach-O headers, signing, filters, plists)."""
import plistlib
import struct

PREFS_BUNDLE_ID = "com.nirab.orbisphotos.prefs"
TWEAK_ID = "com.nirab.orbisphotos.tweak"
PREFS_PREFIX = "var/jb/Library/PreferenceBundles/OrbisPhotosPrefs.bundle/"
LOADER_PLIST = "var/jb/Library/PreferenceLoader/Preferences/OrbisPhotos.plist"
TWEAK_PREFIX = "var/jb/Library/MobileSubstrate/DynamicLibraries/"
TWEAK_DYLIB = TWEAK_PREFIX + "OrbisPhotos.dylib"
TWEAK_PLIST = TWEAK_PREFIX + "OrbisPhotos.plist"
LIB_DIRS = ("/usr/lib/", "/System/Library/Frameworks/", "/System/Library/PrivateFrameworks/")


def parse_macho(data):
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags, reserved = struct.unpack_from("<IIIIIIII", data, 0)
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
        elif cmd == 0x0C:
            stroff = struct.unpack_from("<I", data, off + 8)[0]
            start = off + stroff
            end = data.find(b"\x00", start)
            if end > start:
                dylibs.append(data[start:end].decode("ascii", "replace"))
        off += cmdsize
    return magic, cputype, filetype, has_signature, dylibs


def check_aux_macho(c, entry, label, expected_filetype, identifier, required_dylibs):
    if not c.check(entry is not None, label + " binary present"):
        return []
    c.check((entry["mode"] & 0o111) != 0, label + " mode has executable bit")
    data = entry["data"]
    c.check(len(data) >= 4096, label + " size is plausible (%d bytes)" % len(data))
    if not c.check(len(data) >= 32, label + " has a Mach-O header"):
        return []
    magic, cputype, filetype, has_signature, dylibs = parse_macho(data)
    c.eq(hex(magic), "0xfeedfacf", label + " Mach-O 64-bit magic")
    c.eq(cputype, 0x0100000C, label + " CPU type arm64")
    c.eq(filetype, expected_filetype, label + " Mach-O file type")
    c.check(has_signature, label + " has LC_CODE_SIGNATURE (ldid signed)")
    c.check(data.find(identifier.encode("ascii")) >= 0, label + " signing identifier embedded: " + identifier)
    for lib in dylibs:
        c.check(lib.startswith(LIB_DIRS), label + " links only system libraries: %r" % lib)
    for wanted in required_dylibs:
        c.check(any(wanted in lib for lib in dylibs), label + " links " + wanted)
    return dylibs


def _plist(c, entry, label):
    if not c.check(entry is not None, label + " present"):
        return {}
    try:
        return plistlib.loads(entry["data"])
    except Exception as error:  # noqa: BLE001
        c.check(False, label + " parses: %s" % error)
        return {}


def check_aux(c, data_files, version):
    # --- Settings app preference bundle ---
    prefs_info = _plist(c, data_files.get(PREFS_PREFIX + "Info.plist"), "prefs bundle Info.plist")
    c.eq(prefs_info.get("CFBundleIdentifier"), PREFS_BUNDLE_ID, "prefs CFBundleIdentifier")
    c.eq(prefs_info.get("CFBundleExecutable"), "OrbisPhotosPrefs", "prefs CFBundleExecutable")
    c.eq(prefs_info.get("CFBundlePackageType"), "BNDL", "prefs CFBundlePackageType")
    c.eq(prefs_info.get("NSPrincipalClass"), "OrbisPhotosPrefsListController", "prefs NSPrincipalClass")
    c.eq(prefs_info.get("CFBundleShortVersionString"), version, "prefs CFBundleShortVersionString matches VERSION")
    c.eq(prefs_info.get("CFBundleVersion"), version, "prefs CFBundleVersion matches VERSION")
    prefs_icon = data_files.get(PREFS_PREFIX + "icon.png")
    c.check(prefs_icon is not None and prefs_icon["data"][:8] == b"\x89PNG\r\n\x1a\n", "prefs icon.png is a PNG")
    prefs_dylibs = check_aux_macho(c, data_files.get(PREFS_PREFIX + "OrbisPhotosPrefs"),
                                   "prefs bundle", 8, PREFS_BUNDLE_ID,
                                   ["UIKit.framework/UIKit", "Foundation.framework/Foundation"])
    loader = _plist(c, data_files.get(LOADER_PLIST), "PreferenceLoader plist")
    entry = loader.get("entry", {}) if isinstance(loader, dict) else {}
    c.eq(entry.get("bundle"), "OrbisPhotosPrefs", "PreferenceLoader bundle")
    c.eq(entry.get("cell"), "PSLinkCell", "PreferenceLoader cell")
    c.eq(entry.get("detail"), "OrbisPhotosPrefsListController", "PreferenceLoader detail")
    c.eq(entry.get("label"), "Orbis Photos", "PreferenceLoader label")
    c.eq(entry.get("icon"), "icon.png", "PreferenceLoader icon")
    c.check(entry.get("isController") is True, "PreferenceLoader isController")

    # --- SpringBoard tweak (Photos override) ---
    tweak_dylibs = check_aux_macho(c, data_files.get(TWEAK_DYLIB), "SpringBoard tweak", 6, TWEAK_ID,
                                   ["UIKit.framework/UIKit", "Foundation.framework/Foundation"])
    tweak_filter = _plist(c, data_files.get(TWEAK_PLIST), "tweak filter plist")
    bundles = tweak_filter.get("Filter", {}).get("Bundles", []) if isinstance(tweak_filter, dict) else []
    c.eq(bundles, ["com.apple.springboard"], "tweak filter loads only in SpringBoard")
    print("  prefs:  %d system libraries, tweak: %d system libraries" % (len(prefs_dylibs), len(tweak_dylibs)))
