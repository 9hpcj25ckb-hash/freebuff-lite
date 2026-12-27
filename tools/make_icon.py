#!/usr/bin/env python3
"""Generate the Freebuff Lite app icon (1024x1024 PNG, no dependencies).

The mark is a pale-green tile with the dark-green "F" glyph, in the style of
the official Freebuff icon. Run from the repo root:
    python3 tools/make_icon.py
"""

import math
import os
import struct
import zlib

SIZE = 1024
BG = (0xEA, 0xF6, 0xE0)
FG = (0x3D, 0x5B, 0x34)


def sd_rounded_rect(px, py, cx, cy, hw, hh, r):
    dx = abs(px - cx) - (hw - r)
    dy = abs(py - cy) - (hh - r)
    outside = math.hypot(max(dx, 0.0), max(dy, 0.0))
    inside = min(max(dx, dy), 0.0)
    return outside + inside - r


# Each glyph part: (center_x, center_y, half_width, half_height, corner_radius)
PARTS = [
    (514.5, 354.0, 265.5, 61.0, 30.0),   # top bar
    (313.5, 544.5, 64.5, 251.5, 30.0),   # left stem
    (555.0, 519.5, 128.0, 59.5, 30.0),   # inner bar
    (490.5, 630.0, 63.5, 170.0, 30.0),   # inner stem
]


def coverage(px, py):
    dist = min(sd_rounded_rect(px, py, *part) for part in PARTS)
    return min(1.0, max(0.0, 0.5 - dist))


def make_png(path):
    rows = []
    for y in range(SIZE):
        row = bytearray([0])  # filter type 0
        for x in range(SIZE):
            # 2x2 supersampling for clean edges
            cov = 0.0
            for oy in (0.25, 0.75):
                for ox in (0.25, 0.75):
                    cov += coverage(x + ox, y + oy)
            cov /= 4.0
            r = round(BG[0] * (1 - cov) + FG[0] * cov)
            g = round(BG[1] * (1 - cov) + FG[1] * cov)
            b = round(BG[2] * (1 - cov) + FG[2] * cov)
            row += bytes((r, g, b))
        rows.append(bytes(row))

    raw = b"".join(rows)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path, len(png), "bytes")


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    make_png(os.path.join(root, "FreebuffLiteNative", "Assets.xcassets", "AppIcon.appiconset", "icon-1024.png"))
