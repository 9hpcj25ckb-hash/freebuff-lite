#!/usr/bin/env python3
"""Build Orbis Photos: compile the app, the Settings app preference bundle and
the SpringBoard tweak, sign with ldid, stage the rootless payload and package
the .deb.

Two toolchains are supported:
  zig    local Linux build with the toolchain in orbis-photos/.toolchain
         (zig cc + ldid; used for local checks)
  xcrun  macOS build with Xcode command line tools (xcrun clang + ldid;
         used by .github/workflows/orbis-photos.yml for the release)

The version comes from orbis-photos/VERSION (one source of truth).

Payload (rootless /var/jb):
  /var/jb/Applications/OrbisPhotos.app                 the app
  /var/jb/Library/PreferenceBundles/OrbisPhotosPrefs.bundle   Settings page
  /var/jb/Library/PreferenceLoader/Preferences/OrbisPhotos.plist
  /var/jb/Library/MobileSubstrate/DynamicLibraries/OrbisPhotos.dylib + .plist
"""
import argparse
import hashlib
import os
import plistlib
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent          # orbis-photos/
APP_NAME = "OrbisPhotos"
BUNDLE_ID = "com.nirab.orbisphotos"
PREFS_BUNDLE_ID = "com.nirab.orbisphotos.prefs"
TWEAK_ID = "com.nirab.orbisphotos.tweak"

SOURCES = [
    "main.m",
    "OPAppDelegate.m",
    "OPUtil.m",
    "OPDiag.m",
    "OPThumbnailCache.m",
    "OPStateView.m",
    "OPAssetCell.m",
    "OPGridSupport.m",
    "OPGridViewController.m",
    "OPGridViewController+Header.m",
    "OPGridViewController+Setup.m",
    "OPGridViewController+DataSource.m",
    "OPGridViewController+Loading.m",
    "OPGridViewController+Query.m",
    "OPGridViewController+Selection.m",
    "OPGridViewController+DragDrop.m",
    "OPDragDropSupport.m",
    "OPViewerCell.m",
    "OPViewerController.m",
    "OPViewerController+Chrome.m",
    "OPViewerController+Video.m",
    "OPInfoViewController.m",
    "OPMessageViewController.m",
    "OPSidebarView.m",
    "OPRootViewController.m",
    "OPAlbumsSupport.m",
    "OPAlbumsViewController.m",
    "OPLockManager.m",
    "OPPatternView.m",
    "OPLockViewController.m",
    "OPShareSupport.m",
    "OPEditorModel.m",
    "OPEditorCropView.m",
    "OPEditorViewController.m",
    "OPEditorViewController+Panels.m",
    "OPSettingsViewController.m",
    "OPSettingsViewController+Rows.m",
    "OPRootViewController+Sidebar.m",
]

SHARED_SOURCES = [
    "OPPrefs.m",
]

FRAMEWORKS = [
    "UIKit",
    "Foundation",
    "Photos",
    "PhotosUI",
    "AVKit",
    "AVFoundation",
    "UniformTypeIdentifiers",
    "CoreGraphics",
    "QuartzCore",
    "ImageIO",
    "CoreLocation",
    "CoreImage",
    "Metal",
    "Security",
]


def run(cmd):
    print("+ " + " ".join(str(part) for part in cmd), flush=True)
    subprocess.run([str(part) for part in cmd], check=True)


def read_version():
    version = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
    if not version:
        raise SystemExit("VERSION file is empty")
    return version


def zig_paths():
    toolchain = ROOT / ".toolchain"
    zig = toolchain / "zig-bin"
    sdk = toolchain / "sdks" / "iPhoneOS16.5.sdk"
    if not zig.exists() or not sdk.is_dir():
        raise SystemExit(
            "Local Zig toolchain not found in orbis-photos/.toolchain.\n"
            "Use --toolchain xcrun on macOS, or restore the local toolchain."
        )
    return zig, sdk


def compile_zig(build_dir):
    zig, sdk = zig_paths()
    binary = build_dir / APP_NAME
    cmd = [
        zig, "cc",
        "-target", "aarch64-ios.15.0",
        "-fobjc-arc", "-O2", "-Wall",
        "-Wno-deprecated-declarations",
        "-Wno-nullability-completeness",
        "-Wno-unguarded-availability-new",
        "-I", sdk / "usr" / "include",
        "-I", ROOT / "shared",
        "-F", sdk / "System" / "Library" / "Frameworks",
        "-L", sdk / "usr" / "lib",
    ]
    for framework in FRAMEWORKS:
        cmd += ["-framework", framework]
    cmd += [ROOT / "app" / source for source in SOURCES]
    cmd += [ROOT / "shared" / source for source in SHARED_SOURCES]
    cmd += ["-o", binary]
    run(cmd)
    return binary


def compile_xcrun(build_dir):
    if sys.platform != "darwin":
        raise SystemExit("--toolchain xcrun needs macOS (run it on the macOS workflow runner).")
    sdk = subprocess.check_output(
        ["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], text=True
    ).strip()
    binary = build_dir / APP_NAME
    cmd = [
        "xcrun", "--sdk", "iphoneos", "clang",
        "-arch", "arm64",
        "-miphoneos-version-min=15.0",
        "-fobjc-arc", "-O2", "-Wall",
        "-Wno-deprecated-declarations",
        "-I", ROOT / "shared",
        "-isysroot", sdk,
    ]
    for framework in FRAMEWORKS:
        cmd += ["-framework", framework]
    cmd += [ROOT / "app" / source for source in SOURCES]
    cmd += [ROOT / "shared" / source for source in SHARED_SOURCES]
    cmd += ["-o", binary]
    run(cmd)
    return binary


def compile_aux(toolchain, out_path, sources, frameworks, product):
    """Compile a Mach-O bundle (prefs) or dylib (tweak) with dynamic lookup."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    common = [
        "-fobjc-arc", "-O2", "-Wall",
        "-Wno-deprecated-declarations",
        "-Wno-nullability-completeness",
        "-Wno-unguarded-availability-new",
        "-I", ROOT / "shared",
    ]
    for framework in frameworks:
        common += ["-framework", framework]
    if toolchain == "zig":
        zig, sdk = zig_paths()
        cmd = [
            zig, "cc", "-target", "aarch64-ios.15.0",
            "-I", sdk / "usr" / "include",
            "-F", sdk / "System" / "Library" / "Frameworks",
            "-L", sdk / "usr" / "lib",
        ] + common
    else:
        sdk = subprocess.check_output(
            ["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], text=True
        ).strip()
        cmd = ["xcrun", "--sdk", "iphoneos", "clang", "-arch", "arm64", "-miphoneos-version-min=15.0",
               "-isysroot", sdk] + common
    if toolchain == "zig":
        # Zig's Mach-O linker has no -bundle mode. Link a dylib (and, for the
        # prefs bundle, set the Mach-O file type to MH_BUNDLE before signing).
        # The release build uses xcrun clang with a real -bundle link.
        cmd += ["-dynamiclib"]
    else:
        cmd += ["-bundle" if product == "bundle" else "-dynamiclib"]
    cmd += [str(path) for path in sources]
    cmd += ["-Wl,-undefined,dynamic_lookup", "-o", out_path]
    run(cmd)
    if product == "bundle" and toolchain == "zig":
        data = bytearray(out_path.read_bytes())
        if len(data) < 16 or data[:4] != b"\xcf\xfa\xed\xfe":
            raise SystemExit("Expected a 64-bit Mach-O file from zig cc")
        data[12:16] = (8).to_bytes(4, "little")
        out_path.write_bytes(bytes(data))


def find_ldid(toolchain):
    if toolchain == "zig":
        ldid = ROOT / ".toolchain" / "ldid"
        if not ldid.exists():
            raise SystemExit("ldid not found in orbis-photos/.toolchain")
        return ldid
    found = shutil.which("ldid")
    if not found:
        raise SystemExit("ldid not found in PATH (install with: brew install ldid-procursus)")
    return found


def write_info_plist(version, destination):
    with open(ROOT / "app" / "Info.plist", "rb") as handle:
        info = plistlib.load(handle)
    info["CFBundleShortVersionString"] = version
    info["CFBundleVersion"] = version
    with open(destination, "wb") as handle:
        plistlib.dump(info, handle, sort_keys=False)


def build_prefs_bundle(toolchain, build_dir, version, ldid, app_dir):
    bundle = build_dir / "OrbisPhotosPrefs.bundle"
    if bundle.exists():
        shutil.rmtree(bundle)
    bundle.mkdir(parents=True)
    binary = bundle / "OrbisPhotosPrefs"
    compile_aux(toolchain, binary, [ROOT / "prefs" / "OrbisPhotosPrefs.m", ROOT / "shared" / "OPPrefs.m"],
                ["UIKit", "Foundation"], "bundle")
    os.chmod(binary, 0o755)

    with open(ROOT / "prefs" / "Resources" / "Info.plist", "rb") as handle:
        info = plistlib.load(handle)
    info["CFBundleShortVersionString"] = version
    info["CFBundleVersion"] = version
    with open(bundle / "Info.plist", "wb") as handle:
        plistlib.dump(info, handle, sort_keys=False)
    os.chmod(bundle / "Info.plist", 0o644)

    icon_source = None
    for candidate in ("Icon-29@2x.png", "Icon-40@2x.png", "Icon-29.png"):
        if (app_dir / candidate).is_file():
            icon_source = app_dir / candidate
            break
    if icon_source is None:
        raise SystemExit("No generated app icon found for the preference bundle")
    shutil.copyfile(icon_source, bundle / "icon.png")
    os.chmod(bundle / "icon.png", 0o644)

    run([ldid, "-S", "-I" + PREFS_BUNDLE_ID, binary])
    return bundle


def build_tweak(toolchain, build_dir, ldid):
    tweak = build_dir / "OrbisPhotos.dylib"
    if tweak.exists():
        tweak.unlink()
    compile_aux(toolchain, tweak, [ROOT / "tweak" / "OPSpringBoardTweak.m", ROOT / "shared" / "OPPrefs.m"],
                ["Foundation", "UIKit"], "dynamiclib")
    os.chmod(tweak, 0o755)
    run([ldid, "-S", "-I" + TWEAK_ID, tweak])
    return tweak


def main():
    parser = argparse.ArgumentParser(description="Build Orbis Photos (app + prefs bundle + tweak) and the .deb.")
    parser.add_argument("--toolchain", choices=["auto", "zig", "xcrun"], default="auto")
    parser.add_argument("--clean", action="store_true", help="Remove orbis-photos/build before building.")
    args = parser.parse_args()

    version = read_version()
    toolchain = args.toolchain
    if toolchain == "auto":
        toolchain = "xcrun" if sys.platform == "darwin" else "zig"

    build_dir = ROOT / "build"
    if args.clean and build_dir.exists():
        shutil.rmtree(build_dir)
    build_dir.mkdir(parents=True, exist_ok=True)

    if toolchain == "zig":
        compiled = compile_zig(build_dir)
    else:
        compiled = compile_xcrun(build_dir)

    app_dir = build_dir / (APP_NAME + ".app")
    if app_dir.exists():
        shutil.rmtree(app_dir)
    app_dir.mkdir(parents=True)
    app_binary = app_dir / APP_NAME
    shutil.copyfile(compiled, app_binary)
    os.chmod(app_binary, 0o755)
    write_info_plist(version, app_dir / "Info.plist")

    run([sys.executable, ROOT / "tools" / "make_icon.py", "--out-dir", app_dir])
    for icon in sorted(app_dir.glob("*.png")):
        os.chmod(icon, 0o644)
    os.chmod(app_dir / "Info.plist", 0o644)

    # Sign the app executable with ldid and the rootless SpringBoard + Keychain
    # entitlements. No codesign _CodeSignature folder is created.
    entitlements = ROOT / "packaging" / "entitlements.plist"
    if not entitlements.is_file():
        raise SystemExit("Entitlements file not found: %s" % entitlements)
    ldid = find_ldid(toolchain)
    run([ldid, "-S" + str(entitlements), "-I" + BUNDLE_ID, app_binary])

    prefs_bundle = build_prefs_bundle(toolchain, build_dir, version, ldid, app_dir)
    tweak_dylib = build_tweak(toolchain, build_dir, ldid)

    # Stage the rootless payload.
    pkgroot = build_dir / "pkgroot"
    if pkgroot.exists():
        shutil.rmtree(pkgroot)
    apps_dir = pkgroot / "var" / "jb" / "Applications"
    apps_dir.mkdir(parents=True)
    staged_app = apps_dir / (APP_NAME + ".app")
    shutil.copytree(app_dir, staged_app)
    os.chmod(staged_app / APP_NAME, 0o755)

    prefs_parent = pkgroot / "var" / "jb" / "Library" / "PreferenceBundles"
    prefs_parent.mkdir(parents=True)
    staged_prefs = prefs_parent / "OrbisPhotosPrefs.bundle"
    shutil.copytree(prefs_bundle, staged_prefs)
    os.chmod(staged_prefs / "OrbisPhotosPrefs", 0o755)

    loader_dir = pkgroot / "var" / "jb" / "Library" / "PreferenceLoader" / "Preferences"
    loader_dir.mkdir(parents=True)
    shutil.copyfile(ROOT / "prefs" / "Preferences" / "OrbisPhotos.plist", loader_dir / "OrbisPhotos.plist")
    os.chmod(loader_dir / "OrbisPhotos.plist", 0o644)

    tweak_dir = pkgroot / "var" / "jb" / "Library" / "MobileSubstrate" / "DynamicLibraries"
    tweak_dir.mkdir(parents=True)
    shutil.copyfile(tweak_dylib, tweak_dir / "OrbisPhotos.dylib")
    shutil.copyfile(ROOT / "tweak" / "OrbisPhotos.plist", tweak_dir / "OrbisPhotos.plist")

    for path in pkgroot.rglob("*"):
        if path.is_dir():
            os.chmod(path, 0o755)
        elif path.name in ("OrbisPhotos", "OrbisPhotosPrefs", "OrbisPhotos.dylib"):
            os.chmod(path, 0o755)
        else:
            os.chmod(path, 0o644)

    bundle_bytes = sum(path.stat().st_size for path in staged_app.rglob("*") if path.is_file())
    payload_bytes = sum(path.stat().st_size for path in pkgroot.rglob("*") if path.is_file())
    installed_kb = max(1, (payload_bytes + 1023) // 1024)

    control_template = (ROOT / "packaging" / "control").read_text(encoding="utf-8")
    control_text = control_template.replace("@VERSION@", version).replace(
        "@INSTALLED_SIZE@", str(installed_kb)
    )
    control_path = build_dir / "control"
    control_path.write_text(control_text, encoding="utf-8")

    dist_dir = ROOT / "dist"
    dist_dir.mkdir(parents=True, exist_ok=True)
    deb_name = "%s_%s_iphoneos-arm64.deb" % (BUNDLE_ID, version)
    deb_path = dist_dir / deb_name
    if deb_path.exists():
        deb_path.unlink()

    run([
        sys.executable, ROOT / "tools" / "mkdeb.py",
        "--root", pkgroot,
        "--control", control_path,
        "--postinst", ROOT / "packaging" / "postinst",
        "--postrm", ROOT / "packaging" / "postrm",
        "--output", deb_path,
    ])

    data = deb_path.read_bytes()
    print("")
    print("Built:  %s" % data and deb_path)
    print("Size:   %d bytes" % len(data))
    print("SHA256: %s" % hashlib.sha256(data).hexdigest())
    print("App:    %s.app (%d bytes)" % (APP_NAME, bundle_bytes))
    print("Prefs:  OrbisPhotosPrefs.bundle + PreferenceLoader plist")
    print("Tweak:  OrbisPhotos.dylib (SpringBoard Photos override)")
    print("Payload: %d bytes, %d KB installed" % (payload_bytes, installed_kb))
    return 0


if __name__ == "__main__":
    sys.exit(main())
