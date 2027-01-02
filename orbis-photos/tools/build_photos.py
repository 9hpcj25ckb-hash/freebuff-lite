#!/usr/bin/env python3
"""Build Orbis Photos: compile, sign, make the app bundle, package the .deb.

Two toolchains are supported:
  zig    local Linux build with the toolchain in orbis-photos/.toolchain
         (zig cc + ldid; used for local checks)
  xcrun  macOS build with Xcode command line tools (xcrun clang + ldid;
         used by .github/workflows/orbis-photos.yml for the release)

The version comes from orbis-photos/VERSION (one source of truth).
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
]


def run(cmd):
    print("+ " + " ".join(str(part) for part in cmd), flush=True)
    subprocess.run([str(part) for part in cmd], check=True)


def read_version():
    version = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
    if not version:
        raise SystemExit("VERSION file is empty")
    return version


def compile_zig(build_dir):
    toolchain = ROOT / ".toolchain"
    zig = toolchain / "zig-bin"
    sdk = toolchain / "sdks" / "iPhoneOS16.5.sdk"
    if not zig.exists() or not sdk.is_dir():
        raise SystemExit(
            "Local Zig toolchain not found in orbis-photos/.toolchain.\n"
            "Use --toolchain xcrun on macOS, or restore the local toolchain."
        )
    binary = build_dir / APP_NAME
    cmd = [
        zig, "cc",
        "-target", "aarch64-ios.15.0",
        "-fobjc-arc", "-O2", "-Wall",
        "-Wno-deprecated-declarations",
        "-Wno-nullability-completeness",
        "-Wno-unguarded-availability-new",
        "-I", sdk / "usr" / "include",
        "-F", sdk / "System" / "Library" / "Frameworks",
        "-L", sdk / "usr" / "lib",
    ]
    for framework in FRAMEWORKS:
        cmd += ["-framework", framework]
    cmd += [ROOT / "app" / source for source in SOURCES]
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
        "-isysroot", sdk,
    ]
    for framework in FRAMEWORKS:
        cmd += ["-framework", framework]
    cmd += [ROOT / "app" / source for source in SOURCES]
    cmd += ["-o", binary]
    run(cmd)
    return binary


def write_info_plist(version, destination):
    with open(ROOT / "app" / "Info.plist", "rb") as handle:
        info = plistlib.load(handle)
    info["CFBundleShortVersionString"] = version
    info["CFBundleVersion"] = version
    with open(destination, "wb") as handle:
        plistlib.dump(info, handle, sort_keys=False)


def main():
    parser = argparse.ArgumentParser(description="Build the Orbis Photos app bundle and .deb.")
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

    # Sign the executable with ldid and the rootless SpringBoard entitlements.
    # Both toolchains use the same path. No codesign _CodeSignature folder is
    # created: working rootless apps on this device are ldid-signed.
    entitlements = ROOT / "packaging" / "entitlements.plist"
    if not entitlements.is_file():
        raise SystemExit("Entitlements file not found: %s" % entitlements)
    if toolchain == "zig":
        ldid = ROOT / ".toolchain" / "ldid"
        if not ldid.exists():
            raise SystemExit("ldid not found in orbis-photos/.toolchain")
    else:
        found = shutil.which("ldid")
        if not found:
            raise SystemExit("ldid not found in PATH (install with: brew install ldid-procursus)")
        ldid = found
    run([ldid, "-S" + str(entitlements), "-I" + BUNDLE_ID, app_binary])

    # Stage the rootless payload: /var/jb/Applications/OrbisPhotos.app
    pkgroot = build_dir / "pkgroot"
    if pkgroot.exists():
        shutil.rmtree(pkgroot)
    apps_dir = pkgroot / "var" / "jb" / "Applications"
    apps_dir.mkdir(parents=True)
    staged_app = apps_dir / (APP_NAME + ".app")
    shutil.copytree(app_dir, staged_app)
    os.chmod(staged_app / APP_NAME, 0o755)
    for path in staged_app.rglob("*"):
        if path.is_dir():
            os.chmod(path, 0o755)
        elif path.suffix == ".png" or path.name == "Info.plist":
            os.chmod(path, 0o644)

    bundle_bytes = 0
    for path in staged_app.rglob("*"):
        if path.is_file():
            bundle_bytes += path.stat().st_size
    installed_kb = max(1, (bundle_bytes + 1023) // 1024)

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
    print("Built:  %s" % deb_path)
    print("Size:   %d bytes" % len(data))
    print("SHA256: %s" % hashlib.sha256(data).hexdigest())
    print("App:    %s.app (%d bytes, %d KB installed)" % (APP_NAME, bundle_bytes, installed_kb))
    return 0


if __name__ == "__main__":
    sys.exit(main())
