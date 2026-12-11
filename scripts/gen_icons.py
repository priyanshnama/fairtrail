#!/usr/bin/env python3
"""Generates the Fairtrail launcher icon and splash PNGs (no dependencies).

Design: concept C "F monogram" from the design canvas: a rounded cream F on
brand teal with an amber middle bar (the trail). Output goes to app/assets/icon/.
Then run, from app/:
  dart run flutter_launcher_icons
  dart run flutter_native_splash:create
"""
import math, os, struct, zlib

TEAL = (0x0F, 0x4C, 0x4A)
CREAM = (0xFB, 0xF8, 0xF3)
AMBER = (0xF2, 0xB8, 0x4B)
SIZE = 1024
# Mark centred on the canvas: bbox x 330..710, y 240..780 in the design.
DX, DY = 512 - 520, 512 - 510
# (x, y, w, h, radius) in 1024 space, before centring.
STEM = (330, 240, 120, 540, 60)
TOP = (330, 240, 380, 120, 60)
BAR = (330, 470, 290, 110, 55)


def cov_rrect(px, py, rect):
    x, y, w, h, r = rect
    cx, cy = x + DX + w / 2, y + DY + h / 2
    qx = abs(px - cx) - (w / 2 - r)
    qy = abs(py - cy) - (h / 2 - r)
    d = math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r
    return max(0.0, min(1.0, 0.5 - d))  # 1px anti-aliased edge


def over(dst, src, a):
    """Composite colour src (alpha a) over dst RGBA."""
    r, g, b, da = dst
    if a <= 0:
        return dst
    oa = a + da / 255 * (1 - a)
    if oa == 0:
        return (0, 0, 0, 0)
    f = lambda s, d: (s * a + d * (da / 255) * (1 - a)) / oa
    return (f(src[0], r), f(src[1], g), f(src[2], b), oa * 255)


def render(bg, f_color, bar_color):
    rows = []
    for y in range(SIZE):
        row = bytearray()
        for x in range(SIZE):
            px, py = x + 0.5, y + 0.5
            c = (*bg, 255) if bg else (0, 0, 0, 0)
            c = over(c, f_color, max(cov_rrect(px, py, STEM), cov_rrect(px, py, TOP)))
            c = over(c, bar_color, cov_rrect(px, py, BAR))
            row += bytes(int(round(v)) for v in c)
        rows.append(bytes(row))
    return rows


def write_png(path, rows):
    raw = b"".join(b"\x00" + r for r in rows)

    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path)


out = os.path.join(os.path.dirname(__file__), "..", "app", "assets", "icon")
os.makedirs(out, exist_ok=True)
# Legacy / store icon: full bleed teal with the cream F and amber bar.
write_png(os.path.join(out, "icon.png"), render(TEAL, CREAM, AMBER))
# Adaptive foreground: transparent, the mark sits inside the 66% safe zone.
write_png(os.path.join(out, "icon_foreground.png"), render(None, CREAM, AMBER))
# Splash logo (shown on the cream ground): teal F with the amber bar.
write_png(os.path.join(out, "splash_logo.png"), render(None, TEAL, AMBER))
