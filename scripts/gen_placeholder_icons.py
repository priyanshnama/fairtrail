#!/usr/bin/env python3
"""Generates the PLACEHOLDER launcher icon and splash PNGs (no dependencies).

Brand: teal #0F4C4A ground, amber #F2B84B trend mark (same mark as the landing
page logo). Replace app/assets/icon/*.png with real artwork when it exists,
then run `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`.
"""
import math, os, struct, zlib

TEAL = (0x0F, 0x4C, 0x4A)
AMBER = (0xF2, 0xB8, 0x4B)
PTS = [(8, 21), (13, 15), (17, 18), (24, 9)]  # logo polyline, 32-unit box
CX, CY = 16, 15  # centre of the polyline


def seg_dist(px, py, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def cov(d):  # anti-aliased coverage from signed distance in pixels
    return max(0.0, min(1.0, 0.5 - d))


def render(size, mark_px, stroke_px, bg, tile_radius=None, tile_color=None):
    k = mark_px / 16.0  # polyline is 16 units wide
    pts = [(size / 2 + (x - CX) * k, size / 2 + (y - CY) * k) for x, y in PTS]
    half = stroke_px / 2
    rows = []
    for y in range(size):
        row = bytearray()
        for x in range(size):
            r, g, b, a = (0, 0, 0, 0) if bg is None else (*bg, 255)
            if tile_radius is not None:  # rounded tile of tile_color
                m = size / 2 - 1
                qx = abs(x - size / 2) - (m - tile_radius)
                qy = abs(y - size / 2) - (m - tile_radius)
                d = math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - tile_radius
                c = cov(d)
                if c > 0:
                    r, g, b, a = (*tile_color, int(255 * c))
            d = min(seg_dist(x, y, pts[i], pts[i + 1]) for i in range(3)) - half
            c = cov(d)
            if c > 0:
                if a == 0:
                    r, g, b, a = (*AMBER, int(255 * c))
                else:
                    r = int(r + (AMBER[0] - r) * c)
                    g = int(g + (AMBER[1] - g) * c)
                    b = int(b + (AMBER[2] - b) * c)
            row += bytes((r, g, b, a))
        rows.append(bytes(row))
    return rows


def write_png(path, size, rows):
    raw = b"".join(b"\x00" + r for r in rows)

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(
        b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    )
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    open(path, "wb").write(png)


out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "app", "assets", "icon")
os.makedirs(out, exist_ok=True)
S = 1024
# Legacy full-bleed icon: teal ground, amber mark.
write_png(f"{out}/icon.png", S, render(S, 480, 100, TEAL))
# Adaptive foreground: transparent, mark inside the 66% safe zone.
write_png(f"{out}/icon_foreground.png", S, render(S, 380, 80, None))
# Splash mark: rounded teal tile with the amber mark, on a transparent ground.
write_png(f"{out}/splash_logo.png", S, render(S, 480, 100, None, 230, TEAL))
print("wrote", os.path.abspath(out))
