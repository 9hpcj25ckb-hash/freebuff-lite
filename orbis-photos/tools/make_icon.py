#!/usr/bin/env python3
"""Generate the Orbis Photos app icons.

Pure Python 3 (no third-party packages). Draws a night-sky "orbit" picture
with signed-distance shapes and 3x3 supersampling, then writes PNG files for
the iPad icon sizes listed in app/Info.plist (CFBundleIcons~ipad).
"""
import argparse
import math
import os
import struct
import sys
import zlib

# (file name, pixel side)
ICON_SPECS = [
    ("Icon-29.png", 29),
    ("Icon-29@2x.png", 58),
    ("Icon-40.png", 40),
    ("Icon-40@2x.png", 80),
    ("Icon-76.png", 76),
    ("Icon-76@2x.png", 152),
    ("Icon-83.5@2x.png", 167),
]

# Palette (0..1 floats).
COL_TOP = (0.035, 0.075, 0.185)
COL_MID = (0.070, 0.255, 0.470)
COL_LOW = (0.150, 0.520, 0.610)
WARM = (1.000, 0.720, 0.380)
SUN_TOP = (1.000, 0.870, 0.570)
SUN_BOTTOM = (1.000, 0.610, 0.310)
RING_COLOR = (0.950, 0.980, 1.000)
BACK_MOUNTAIN = (0.043, 0.173, 0.302)
FRONT_MOUNTAIN = (0.027, 0.106, 0.196)

SUN_X, SUN_Y, SUN_R = 0.63, 0.36, 0.165

# Orbit ellipse.
ORB_X, ORB_Y = 0.50, 0.47
ORB_RX, ORB_RY = 0.37, 0.14
ORB_ANGLE = math.radians(-22.0)
ORB_COS, ORB_SIN = math.cos(ORB_ANGLE), math.sin(ORB_ANGLE)
RING_T = 0.015

# A small "moon" dot on the orbit, upper right.
_DOT_U = math.radians(-15.0)
_DX = ORB_RX * math.cos(_DOT_U)
_DY = ORB_RY * math.sin(_DOT_U)
DOT_X = ORB_X + _DX * ORB_COS - _DY * ORB_SIN
DOT_Y = ORB_Y + _DX * ORB_SIN + _DY * ORB_COS
DOT_R = 0.024

STARS = [
    (0.14, 0.14, 0.007, 0.85),
    (0.30, 0.09, 0.005, 0.70),
    (0.86, 0.12, 0.007, 0.85),
    (0.93, 0.26, 0.004, 0.60),
    (0.08, 0.33, 0.004, 0.55),
    (0.45, 0.06, 0.004, 0.60),
    (0.20, 0.24, 0.004, 0.50),
]


def _lerp(a, b, t):
    if t <= 0.0:
        return a
    if t >= 1.0:
        return b
    return a + (b - a) * t


def _mix(c1, c2, t):
    return (_lerp(c1[0], c2[0], t), _lerp(c1[1], c2[1], t), _lerp(c1[2], c2[2], t))


def _clamp8(v):
    n = int(v * 255.0 + 0.5)
    if n < 0:
        return 0
    if n > 255:
        return 255
    return n


def _ridge_back(x):
    a = max(0.0, 1.0 - abs(x - 0.26) / 0.46)
    b = max(0.0, 1.0 - abs(x - 0.80) / 0.32)
    return 0.67 - 0.21 * a - 0.05 * b


def _ridge_front(x):
    a = max(0.0, 1.0 - abs(x - 0.70) / 0.52)
    b = max(0.0, 1.0 - abs(x - 0.08) / 0.30)
    return 0.81 - 0.20 * a - 0.055 * b


def _sample(x, y):
    # Sky gradient.
    if y < 0.55:
        col = _mix(COL_TOP, COL_MID, y / 0.55)
    else:
        col = _mix(COL_MID, COL_LOW, (y - 0.55) / 0.45)

    # Stars.
    for sx, sy, sr, sa in STARS:
        dx = x - sx
        dy = y - sy
        if dx * dx + dy * dy < sr * sr:
            col = _mix(col, (0.90, 0.95, 1.00), sa)
            break

    # Sun glow.
    dx = x - SUN_X
    dy = y - SUN_Y
    d2 = dx * dx + dy * dy
    if d2 < 0.75 * 0.75:
        glow = math.exp(-d2 / (0.30 * 0.30)) * 0.36
        if glow > 0.002:
            col = _mix(col, WARM, min(0.55, glow))

    # Sun disc.
    d = math.sqrt(d2)
    if d < SUN_R:
        t = (y - (SUN_Y - SUN_R)) / (2.0 * SUN_R)
        col = _mix(SUN_TOP, SUN_BOTTOM, t)

    # Orbit ring (first-order distance to the ellipse).
    px = x - ORB_X
    py = y - ORB_Y
    qx = px * ORB_COS - py * ORB_SIN
    qy = px * ORB_SIN + py * ORB_COS
    ux = qx / ORB_RX
    uy = qy / ORB_RY
    rho = math.hypot(ux, uy)
    if rho > 0.0001:
        grad = math.hypot(ux / ORB_RX, uy / ORB_RY) / rho
        dist = abs(rho - 1.0) / max(grad, 1e-6)
        if dist < RING_T:
            col = _mix(col, RING_COLOR, 0.88)

    # Moon dot on the orbit.
    ddx = x - DOT_X
    ddy = y - DOT_Y
    if ddx * ddx + ddy * ddy < DOT_R * DOT_R:
        col = (0.97, 0.99, 1.00)

    # Two mountain layers.
    r1 = _ridge_back(x)
    if y > r1:
        col = BACK_MOUNTAIN
        if y < r1 + 0.012:
            col = _mix(col, (0.16, 0.42, 0.52), 0.35)
    r2 = _ridge_front(x)
    if y > r2:
        col = FRONT_MOUNTAIN
        if y < r2 + 0.010:
            col = _mix(col, (0.10, 0.32, 0.42), 0.30)
    return col


def render(size, ss=3):
    """Return RGBA rows for a size x size icon."""
    inv = 1.0 / (size * ss)
    n = float(ss * ss)
    rows = []
    for py in range(size):
        row = bytearray()
        for px in range(size):
            r = g = b = 0.0
            for sy in range(ss):
                y = (py * ss + sy + 0.5) * inv
                for sx in range(ss):
                    x = (px * ss + sx + 0.5) * inv
                    cr, cg, cb = _sample(x, y)
                    r += cr
                    g += cg
                    b += cb
            row += bytes((_clamp8(r / n), _clamp8(g / n), _clamp8(b / n), 255))
        rows.append(row)
    return rows


def write_png(path, size, rows):
    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    raw = b"".join(b"\x00" + bytes(row) for row in rows)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(png)


def main():
    parser = argparse.ArgumentParser(description="Generate Orbis Photos icons.")
    parser.add_argument("--out-dir", help="Directory for the icon PNG files.")
    parser.add_argument("--preview", help="Also write one 256 px preview PNG at this path.")
    args = parser.parse_args()
    if not args.out_dir and not args.preview:
        parser.error("Give --out-dir, --preview, or both.")
    if args.out_dir:
        os.makedirs(args.out_dir, exist_ok=True)
        for name, size in ICON_SPECS:
            path = os.path.join(args.out_dir, name)
            write_png(path, size, render(size))
            print("icon %s (%dx%d)" % (name, size, size))
    if args.preview:
        parent = os.path.dirname(os.path.abspath(args.preview))
        if parent:
            os.makedirs(parent, exist_ok=True)
        write_png(args.preview, 256, render(256))
        print("preview %s" % args.preview)
    return 0


if __name__ == "__main__":
    sys.exit(main())
