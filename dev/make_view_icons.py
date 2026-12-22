"""Draws the co-op lobby's two view icons (coop8_stage.lua): reframework/data/coop8/view_fps.png (first person: an eye)
and view_tps.png (third person: a figure seen from behind, with the eye over its shoulder). 64x64 RGBA, the game's
off-white on a dark round badge so they read on the menu's snow. Standard library only; drawn 4x larger and averaged
down for smooth edges.

    python -I dev/make_view_icons.py [--preview DIR]   (--preview also writes both at 4x, side by side, for a look)
"""
import math
import os
import struct
import sys
import zlib

SIZE, SS = 64, 4
INK = (236, 231, 220)            # the menu's off-white
BADGE = (16, 16, 18, 190)        # the badge behind
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "reframework", "data", "coop8")


def png(path, w, h, px):
    raw = b"".join(b"\x00" + bytes(c for p in px[y * w:(y + 1) * w] for c in p) for y in range(h))
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(data)


# shapes as "is this point inside" tests, in icon units (0..64, y down)
def circle(cx, cy, r): return lambda x, y: (x - cx) ** 2 + (y - cy) ** 2 <= r * r
def ring(cx, cy, r, w): return lambda x, y: (r - w) ** 2 <= (x - cx) ** 2 + (y - cy) ** 2 <= r * r
def lens(cx, cy, half_w, half_h):
    # an almond: the overlap of two circles through (cx -+ half_w, cy)
    R = (half_w ** 2 + half_h ** 2) / (2 * half_h)
    return lambda x, y: (x - cx) ** 2 + (y - (cy + R - half_h)) ** 2 <= R * R and \
        (x - cx) ** 2 + (y - (cy - R + half_h)) ** 2 <= R * R
def minus(a, b): return lambda x, y: a(x, y) and not b(x, y)
def union(*fs): return lambda x, y: any(f(x, y) for f in fs)
def ellipse_top(cx, cy, rx, ry, bottom):   # an ellipse cut flat at y = bottom (shoulders)
    return lambda x, y: y <= bottom and ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1


def eye(cx, cy, s, w=3.2):
    """an eye outline (w thick) with its iris, s = its half width"""
    outer = lens(cx, cy, s, s * 0.62)
    inner = lens(cx, cy, s - w, s * 0.62 - w)
    return union(minus(outer, inner), circle(cx, cy, s * 0.62 - w - 1.6))


def fps():
    return eye(32, 32, 21)


def tps():
    # a figure from behind (head and shoulders), lower right; the eye small over its left shoulder, upper left
    head = circle(38, 30, 8.5)
    body = ellipse_top(38, 58, 17, 17, 52)
    small = eye(19, 20, 12, 2.2)
    gap = circle(38, 30, 11)                # a little space between the eye and the figure
    return union(head, body, minus(small, gap))


def render(shape):
    px = []
    for y in range(SIZE):
        for x in range(SIZE):
            ink = badge = 0
            for j in range(SS):
                for i in range(SS):
                    u, v = x + (i + 0.5) / SS, y + (j + 0.5) / SS
                    if (u - 32) ** 2 + (v - 32) ** 2 <= 31 ** 2:
                        badge += 1
                        if shape(u, v):
                            ink += 1
            n = SS * SS
            a_ink, a_badge = ink / n, badge / n * BADGE[3] / 255
            a = a_ink + a_badge * (1 - a_ink)
            if a <= 0:
                px.append((0, 0, 0, 0))
                continue
            rgb = tuple(round((INK[k] * a_ink + BADGE[k] * a_badge * (1 - a_ink)) / a) for k in range(3))
            px.append(rgb + (round(a * 255),))
    return px


def main():
    os.makedirs(OUT, exist_ok=True)
    icons = {"view_fps.png": render(fps()), "view_tps.png": render(tps())}
    for name, px in icons.items():
        png(os.path.join(OUT, name), SIZE, SIZE, px)
        print("wrote", os.path.join("reframework", "data", "coop8", name))
    if "--preview" in sys.argv:
        d = sys.argv[sys.argv.index("--preview") + 1]
        k, pad, bg = 4, 16, (120, 128, 140, 255)       # 4x, on a grey like the menu's snow under cloud
        W, H = 2 * SIZE * k + 3 * pad, SIZE * k + 2 * pad
        out = [bg] * (W * H)
        for n, px in enumerate(icons.values()):
            ox = pad + n * (SIZE * k + pad)
            for y in range(SIZE * k):
                for x in range(SIZE * k):
                    p = px[(y // k) * SIZE + x // k]
                    a = p[3] / 255
                    out[(pad + y) * W + ox + x] = tuple(round(p[c] * a + bg[c] * (1 - a)) for c in range(3)) + (255,)
        png(os.path.join(d, "view_icons_preview.png"), W, H, out)
        print("preview", os.path.join(d, "view_icons_preview.png"))


if __name__ == "__main__":
    main()
