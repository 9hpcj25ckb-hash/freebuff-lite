#!/usr/bin/env python3
"""Generate the Cloud VM app icon (1024x1024 PNG, no dependencies).

The mark is a blue terminal screen with a prompt, on the same dark
background as the Cloud VM site. Run from the repo root:
    python3 CloudVM/tools/make_icon.py
"""

import math
import os
import struct
import zlib

SIZE = 1024
BG = (0x0A, 0x0A, 0x0F)
SCREEN = (0x11, 0x18, 0x27)
BLUE = (0x0A, 0x84, 0xFF)
WHITE = (0xF5, 0xF5, 0xF7)


def sd_rounded_rect(px, py, cx, cy, hw, hh, r):
    dx = abs(px - cx) - (hw - r)
    dy = abs(py - cy) - (hh - r)
    outside = math.hypot(max(dx, 0.0), max(dy, 0.0))
    inside = min(max(dx, dy), 0.0)
    return outside + inside - r


def sd_segment(px, py, ax, ay, bx, by):
    pax, pay = px - ax, py - ay
    bax, bay = bx - ax, by - ay
    denom = bax * bax + bay * bay
    h = 0.0 if denom == 0.0 else max(0.0, min(1.0, (pax * bax + pay * bay) / denom))
    return math.hypot(pax - bax * h, pay - bay * h)


def blend(dst, src, cov):
    return (
        dst[0] + (src[0] - dst[0]) * cov,
        dst[1] + (src[1] - dst[1]) * cov,
        dst[2] + (src[2] - dst[2]) * cov,
    )


def coverage(dist, half_width):
    """Anti-aliased coverage for a shape with the given signed distance."""
    return min(1.0, max(0.0, 0.5 + half_width - dist))


def make_png(path):
    rows = []
    for y in range(SIZE):
        row = bytearray([0])  # filter type 0
        for x in range(SIZE):
            color = (float(BG[0]), float(BG[1]), float(BG[2]))

            # Monitor: blue rounded frame, dark screen, blue stand.
            frame = sd_rounded_rect(x, y, 512.0, 468.0, 330.0, 230.0, 56.0)
            inner = sd_rounded_rect(x, y, 512.0, 468.0, 288.0, 188.0, 34.0)
            stand = min(
                sd_rounded_rect(x, y, 512.0, 726.0, 62.0, 34.0, 12.0),
                sd_rounded_rect(x, y, 512.0, 770.0, 190.0, 24.0, 16.0),
            )

            color = blend(color, SCREEN, coverage(inner, 0.0))
            color = blend(color, BLUE, coverage(stand, 0.0))
            color = blend(color, BLUE, coverage(frame, 0.0) * (1.0 - coverage(inner, 0.0)))

            # Terminal prompt: ">" and "_".
            chevron = min(
                sd_segment(x, y, 432.0, 404.0, 500.0, 468.0),
                sd_segment(x, y, 500.0, 468.0, 432.0, 532.0),
            )
            underscore = sd_segment(x, y, 548.0, 516.0, 646.0, 516.0)
            prompt = min(chevron, underscore)
            color = blend(color, WHITE, coverage(prompt, 13.0))

            row += bytes((
                max(0, min(255, round(color[0]))),
                max(0, min(255, round(color[1]))),
                max(0, min(255, round(color[2]))),
            ))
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
    make_png(os.path.join(root, "Assets.xcassets", "AppIcon.appiconset", "icon-1024.png"))
