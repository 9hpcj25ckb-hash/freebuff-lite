#!/usr/bin/env python3
"""Validate the Orbis Photos .deb and its sources. Pure Python 3 stdlib.

Checks the package structure, control fields, scripts, payload paths, app
Info.plist, icons, Mach-O executable, md5sums, and the low-memory rules in
the source (grid never requests full-size data).
"""
import argparse
import hashlib
import io
import os
import plistlib
import struct
import sys
import tarfile
from pathlib import Path

BUNDLE_ID = "com.nirab.orbisphotos"
APP_NAME = "OrbisPhotos"
DISPLAY_NAME = "Orbis Photos"
APP_PREFIX = "var/jb/Applications/OrbisPhotos.app/"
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
FRAMEWORK_DIR = "/System/Library/Frameworks/"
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
                "com.apple.private.security.storage.AppDataContainers"):
        c.check(data.find(key.encode("ascii")) >= 0, "embedded entitlement: " + key)
    return dylibs


def check_sources(c, root):
    app = root / "app"
    for name in ("OPGridViewController.m", "OPGridViewController+Private.h", "OPGridViewController+DataSource.m",
                 "OPGridViewController+Loading.m", "OPGridViewController+Query.m", "OPGridViewController+Selection.m",
                 "OPViewerController+Private.h", "OPViewerController+Chrome.m",
                 "OPViewerController+Video.m", "OPAlbumsSupport.h", "OPAlbumsSupport.m",
                 "OPGridSupport.h", "OPGridSupport.m",
                 "OPThumbnailWindow.h", "OPThumbnailWindow.m", "OPAssetCell.m", "OPViewerCell.m",
                 "OPViewerController.m", "OPUtil.m", "OPInfoViewController.m", "OPAlbumsViewController.m",
                 "OPStateView.m", "OPAppDelegate.m", "OPAppDelegate.h", "OPGridViewController.h",
                 "OPDiag.h", "OPDiag.m"):
        c.check((app / name).is_file(), "source present: " + name)

    def read_app(name):
        return (app / name).read_text(encoding="utf-8")

    grid = ""
    for name in ("OPGridViewController.m", "OPGridViewController+DataSource.m", "OPGridViewController+Loading.m",
                 "OPGridViewController+Query.m", "OPGridViewController+Selection.m", "OPGridSupport.m",
                 "OPThumbnailWindow.m"):
        grid += read_app(name)
    cell = read_app("OPAssetCell.m")
    viewer_all = (read_app("OPViewerController.m") + read_app("OPViewerController+Video.m")
                  + read_app("OPViewerCell.m"))
    util = read_app("OPUtil.m")
    albums = read_app("OPAlbumsViewController.m") + read_app("OPAlbumsSupport.m")
    info = read_app("OPInfoViewController.m")

    # Low-memory rules for the grid.
    c.check("PHImageManager defaultManager" not in grid, "grid does not use PHImageManager.defaultManager")
    c.check("PHImageManager defaultManager" not in cell, "grid cell does not use PHImageManager.defaultManager")
    c.check("PHCachingImageManager" not in viewer_all, "viewer does not use the grid caching manager")
    c.check("PHImageManager defaultManager" in viewer_all, "viewer uses PHImageManager.defaultManager")
    c.check("requestImageDataAndOrientationForAsset" not in grid
            and "requestImageDataAndOrientationForAsset" not in cell,
            "grid and cell never request full image data")
    c.check("deliveryMode = PHImageRequestOptionsDeliveryModeFastFormat" in util
            and "resizeMode = PHImageRequestOptionsResizeModeExact" in util,
            "grid options use FastFormat + Exact (one right-sized thumbnail)")
    c.check("OPGridImageOptions()" in cell and "PHImageContentModeAspectFill" in cell,
            "grid cell requests an aspect-fill thumbnail with OPGridImageOptions")
    c.check("loadThumbnailWithManager" in grid and "targetSize:[self op_thumbnailTargetSize]" in grid,
            "grid passes the cell pixel target size")
    c.check("startCachingImagesForAssets" in grid and "stopCachingImagesForAssets" in grid,
            "grid uses a bounded caching window")
    c.check("cancelThumbnailRequest" in cell and "didEndDisplayingCell" in grid,
            "grid cancels thumbnail work on reuse and off-screen")
    c.check("viewWillDisappear" in grid and "op_stopCaching" in grid,
            "grid stops thumbnail caching when covered")
    c.check("OPFilterAssets" in grid and "OPBuildDisplaySections" in grid,
            "grid search filter and day sections are wired")
    c.check("MIN(2048.0" in viewer_all and "OPViewerImageOptions()" in viewer_all,
            "viewer requests screen-sized images, capped at 2048 px")
    c.check("PHImageContentModeAspectFit" in viewer_all and "cancelImageRequest" in viewer_all,
            "viewer fits the image and cancels off-screen requests")
    c.check("requestPlayerItemForVideo" in viewer_all and "AVPlayerViewController" in viewer_all,
            "video plays through the system player")
    c.check("presentLimitedLibraryPickerFromViewController" in grid
            and "presentLimitedLibraryPickerFromViewController" in albums,
            "limited photo access picker is wired in grid and albums")
    c.check("OPDeleteAssets" in util and "OPSetFavorite" in util, "favorite and delete go through PhotoKit")
    c.check("fetchAssetCollectionsContainingAsset" in info, "info sheet reads album membership")
    c.check("PHAssetResourceManager" in util and "requestDataForAssetResource" in util,
            "share streams video data to disk")
    c.check("viewDidLoad: start" in read_app("OPGridViewController.m")
            and "viewDidLoad: end" in read_app("OPGridViewController.m")
            and "op_refreshAccess: before" in read_app("OPGridViewController.m")
            and "op_refreshAccess: after" in read_app("OPGridViewController.m"),
            "grid viewDidLoad and op_refreshAccess milestones are logged")
    c.check("OPDiagInstallExceptionHandler" in read_app("main.m")
            and "NSSetUncaughtExceptionHandler" in read_app("OPDiag.m")
            and "orbis-crash.log" in read_app("OPDiag.m"),
            "uncaught exception handler writes orbis-crash.log")
    c.check("OPDiagLog" in albums and "OPDiagLog" in util and "OPDiagLog" in read_app("OPAppDelegate.m"),
            "milestone logging is present in albums and OPRequestPhotoAccess")

    # Entitlements for rootless SpringBoard launch.
    ent_path = root / "packaging" / "entitlements.plist"
    ent_text = ent_path.read_text(encoding="utf-8") if ent_path.is_file() else ""
    for key in ("platform-application", "com.apple.private.security.no-sandbox",
                "com.apple.private.security.container-required",
                "com.apple.private.security.storage.AppBundles",
                "com.apple.private.security.storage.AppDataContainers"):
        c.check(key in ent_text, "entitlements file has " + key)

    # License and credit.
    license_path = root / "LICENSE"
    notice_path = root / "NOTICE"
    lic_ok = license_path.is_file() and "GNU GENERAL PUBLIC LICENSE" in license_path.read_text(encoding="utf-8") \
        and "Version 3, 29 June 2007" in license_path.read_text(encoding="utf-8")
    c.check(lic_ok, "GPL-3.0 license text is present")
    notice = notice_path.read_text(encoding="utf-8") if notice_path.is_file() else ""
    c.check("MacStatusBarAndDock" in notice and "BesiktasliSeba" in notice and "GPL-3.0-or-later" in notice,
            "NOTICE credits MacStatusBarAndDock and states GPL-3.0-or-later")

    for path in sorted(app.glob("*.[hm]")):
        text = path.read_text(encoding="utf-8")
        c.check("SPDX-License-Identifier: GPL-3.0-or-later" in text, "GPL header in " + path.name)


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
    data_files = {}
    for name, entry in data_entries.items():
        if entry["type"] == "file":
            data_files[name] = entry
            c.check(name.startswith(APP_PREFIX), "payload file under the app bundle: " + name)
        elif entry["type"] == "dir":
            parent_of_app = APP_PREFIX.startswith(name + "/")
            c.check(parent_of_app, "payload directory is a parent of the app bundle: " + name)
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
    usage = info.get("NSPhotoLibraryUsageDescription")
    c.check(isinstance(usage, str) and len(usage) > 10, "NSPhotoLibraryUsageDescription is set")
    add_usage = info.get("NSPhotoLibraryAddUsageDescription")
    c.check(isinstance(add_usage, str) and len(add_usage) > 10, "NSPhotoLibraryAddUsageDescription is set")
    c.check(info.get("PHPhotoLibraryPreventAutomaticLimitedAccessAlert") is True,
            "PHPhotoLibraryPreventAutomaticLimitedAccessAlert is true")
    orientations = info.get("UISupportedInterfaceOrientations~ipad", [])
    for orientation in ORIENTATIONS:
        c.check(orientation in orientations, "iPad orientation " + orientation)
    icons_block = info.get("CFBundleIcons~ipad", {})
    primary = icons_block.get("CFBundlePrimaryIcon", {}) if isinstance(icons_block, dict) else {}
    icon_files = primary.get("CFBundleIconFiles", []) if isinstance(primary, dict) else []
    check_icons(c, data_files, icon_files)

    # --- executable ---
    exe_name = info.get("CFBundleExecutable", APP_NAME)
    dylibs = check_macho(c, data_files.get(APP_PREFIX + exe_name))
    print("  dylibs: %d system libraries" % len(dylibs))
    for lib in dylibs:
        print("    " + lib)

    # --- bundle contents ---
    allowed = {APP_PREFIX + "Info.plist", APP_PREFIX + exe_name}
    allowed.update(APP_PREFIX + name for name in EXPECTED_ICONS)
    for name in data_files:
        c.check(name in allowed, "unexpected file in the app bundle: " + name)

    # --- sources ---
    if root.is_dir() and (root / "app").is_dir():
        check_sources(c, root)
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
