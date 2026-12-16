"""Generate twelve original rendered pilot portraits for Orebound.

Draws soft-shaded, painterly 3D-style head-and-shoulders pilot renders with
mixed skin tones, genders, ages, hair styles, facial hair, glasses, scars and
uniform accents. Pure PIL + numpy procedural art; no external images.
"""
from __future__ import annotations

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "portraits")
SIZE = 1024
FINAL = 512


def hexc(text):
    return tuple(int(text[i:i + 2], 16) / 255.0 for i in (1, 3, 5))


def rgb(c):
    return tuple(int(max(0, min(255, round(v * 255.0)))) for v in c)


def lighten(c, amount):
    return tuple(min(1.0, v + (1.0 - v) * amount) for v in c)


def darken(c, amount):
    return tuple(max(0.0, v * (1.0 - amount)) for v in c)


def mix(a, b, t):
    return tuple(a[i] * (1.0 - t) + b[i] * t for i in range(3))


def catmull(points, samples=12, closed=True):
    pts = list(points)
    m = len(pts)
    if closed:
        pts = [pts[-1]] + pts + [pts[0], pts[1]]
        indices = range(1, m + 1)
    else:
        pts = [pts[0]] + pts + [pts[-1]]
        indices = range(1, m)
    out = []
    for i in indices:
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        for s in range(samples):
            t = s / float(samples)
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t
                       + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2
                       + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t
                       + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2
                       + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    return out


def background(spec, rng):
    n = SIZE
    yy = np.linspace(0.0, 1.0, n, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, n, dtype=np.float32)[None, :]
    top = np.array(hexc("#06131f"), dtype=np.float32)
    bot = np.array(hexc("#0e2a3a"), dtype=np.float32)
    arr = top[None, None, :] * (1.0 - yy[..., None]) + bot[None, None, :] * yy[..., None]
    arr = np.broadcast_to(arr, (n, n, 3)).copy()
    # soft studio glow behind the head
    glow = np.exp(-(((xx - 0.45) / 0.34) ** 2 + ((yy - 0.34) / 0.36) ** 2))
    arr += np.array(hexc("#2a748f"), dtype=np.float32)[None, None, :] * glow[..., None] * 0.45
    img = Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    # blurred background hangar shapes / bokeh
    layer = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    accent = spec["accent"]
    for i in range(8):
        x = rng.uniform(0.05, 0.95) * n
        y = rng.uniform(0.08, 0.75) * n
        r = rng.uniform(0.02, 0.07) * n
        col = rgb(lighten(accent, 0.1)) + (rng.randint(14, 42),)
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)
    for i in range(5):
        x = rng.uniform(0.05, 0.95) * n
        y = rng.uniform(-0.1, 0.35) * n
        w = rng.uniform(0.015, 0.04) * n
        h = rng.uniform(0.3, 0.7) * n
        d.rectangle((x, y, x + w, y + h), fill=(90, 170, 190, rng.randint(10, 26)))
    layer = layer.filter(ImageFilter.GaussianBlur(22))
    img = Image.alpha_composite(img, layer)
    return img


def draw_uniform(img, spec, rng):
    n = SIZE
    layer = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    accent = spec["accent"]
    base = mix(hexc("#12313f"), accent, 0.18)
    dark = darken(base, 0.42)
    light = lighten(base, 0.28)
    # torso / shoulders
    shoulder_y = 742
    pts = [
        (150, n + 20), (175, 905), (270, 815), (395, 772), (512, 758),
        (629, 772), (754, 815), (849, 905), (874, n + 20),
    ]
    poly = catmull(pts, 14, closed=True)
    d.polygon(poly, fill=rgb(base) + (255,))
    # shoulder shading
    d.polygon(catmull([(560, 770), (760, 820), (850, 910), (860, n),
                       (640, n), (590, 900)], 10), fill=rgb(darken(base, 0.25)) + (170,))
    d.polygon(catmull([(220, 850), (360, 790), (470, 775), (430, 920),
                       (300, n), (160, n)], 10), fill=rgb(light) + (95,))
    # collar and undersuit
    collar = [
        (398, 760), (512, 868), (626, 760), (676, 806), (570, 900),
        (512, 928), (454, 900), (348, 806),
    ]
    d.polygon(catmull(collar, 10, closed=True), fill=rgb(dark) + (255,))
    inner = [(438, 770), (512, 852), (586, 770), (612, 798), (512, 898), (412, 798)]
    d.polygon(catmull(inner, 10, closed=True), fill=rgb(lighten(dark, 0.15)) + (255,))
    # zipper / seam and chest piping
    d.line((512, 862, 512, n), fill=rgb(light) + (190,), width=7)
    d.line((506, 870, 506, n), fill=rgb(dark) + (170,), width=3)
    d.line((260, 960, 420, 810), fill=rgb(lighten(accent, 0.1)) + (180,), width=8)
    d.line((764, 960, 604, 810), fill=rgb(lighten(accent, 0.1)) + (160,), width=8)
    # shoulder plates
    d.rounded_rectangle((180, 838, 350, 932), radius=26, fill=rgb(darken(accent, 0.45)) + (230,))
    d.rounded_rectangle((186, 846, 344, 922), radius=22, outline=rgb(lighten(accent, 0.25)) + (150,), width=5)
    d.rounded_rectangle((676, 838, 846, 932), radius=26, fill=rgb(darken(accent, 0.45)) + (230,))
    d.rounded_rectangle((682, 846, 840, 922), radius=22, outline=rgb(lighten(accent, 0.25)) + (150,), width=5)
    # collar tabs / rank lights
    d.polygon([(352, 800), (404, 780), (430, 818), (374, 838)], fill=rgb(lighten(accent, 0.15)) + (235,))
    d.polygon([(672, 800), (620, 780), (594, 818), (650, 838)], fill=rgb(lighten(accent, 0.15)) + (235,))
    for i in range(3):
        y = 842 + i * 26
        d.rounded_rectangle((286, y, 326, y + 12), radius=5,
                            fill=rgb(lighten(accent, 0.35)) + (220,))
        d.ellipse((300, y - 2, 314, y + 12), fill=rgb(lighten(accent, 0.55)) + (245,))
    # chest insignia
    d.rounded_rectangle((700, 956, 806, 1014), radius=10, fill=rgb(dark) + (230,))
    d.line((716, 974, 790, 974), fill=rgb(lighten(accent, 0.35)) + (220,), width=5)
    d.line((716, 994, 766, 994), fill=rgb(lighten(accent, 0.35)) + (160,), width=4)
    layer = layer.filter(ImageFilter.GaussianBlur(0.6))
    return Image.alpha_composite(img, layer)


def draw_neck(img, spec, cx, cy, hw, skin):
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    neck_col = darken(skin, 0.16)
    pts = [
        (cx - hw * 0.56, cy + 165), (cx + hw * 0.56, cy + 165),
        (cx + hw * 0.68, cy + 410), (cx - hw * 0.68, cy + 410),
    ]
    d.polygon(pts, fill=rgb(neck_col) + (255,))
    # under-chin shadow
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse((cx - hw * 0.62, cy + 180, cx + hw * 0.62, cy + 315),
               fill=rgb(darken(skin, 0.55)) + (170,))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    layer = Image.alpha_composite(layer, shadow)
    # collarbone highlights
    d = ImageDraw.Draw(layer)
    d.arc((cx - hw * 0.55, cy + 295, cx - hw * 0.05, cy + 430), 200, 330,
          fill=rgb(lighten(skin, 0.22)) + (75,), width=8)
    d.arc((cx + hw * 0.05, cy + 295, cx + hw * 0.55, cy + 430), 210, 340,
          fill=rgb(lighten(skin, 0.22)) + (55,), width=8)
    return Image.alpha_composite(img, layer)


def head_outline(cx, cy, hw, jaw):
    pts = [
        (cx, cy - 238),
        (cx + hw * 0.46, cy - 226),
        (cx + hw * 0.80, cy - 170),
        (cx + hw * 0.97, cy - 84),
        (cx + hw * 1.0, cy + 8),
        (cx + hw * 0.91, cy + 104),
        (cx + hw * 0.74 * jaw, cy + 186),
        (cx + hw * 0.42 * jaw, cy + 240),
        (cx, cy + 258),
        (cx - hw * 0.42 * jaw, cy + 240),
        (cx - hw * 0.74 * jaw, cy + 186),
        (cx - hw * 0.91, cy + 104),
        (cx - hw * 1.0, cy + 8),
        (cx - hw * 0.97, cy - 84),
        (cx - hw * 0.80, cy - 170),
        (cx - hw * 0.46, cy - 226),
    ]
    return catmull(pts, 14, closed=True)


def draw_ears(img, spec, cx, cy, hw, skin):
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for side in (-1, 1):
        ex = cx + side * hw * 1.02
        ey = cy + 15
        ew = 30
        eh = 70
        col = darken(skin, 0.10 if side < 0 else 0.24)
        d.ellipse((ex - ew, ey - eh, ex + ew, ey + eh), fill=rgb(col) + (255,))
        d.arc((ex - ew * 0.7, ey - eh * 0.65, ex + ew * 0.5, ey + eh * 0.7),
              120 if side > 0 else -60, 300 if side > 0 else 120,
              fill=rgb(darken(skin, 0.4)) + (140,), width=7)
        d.ellipse((ex - 10, ey - 18, ex + 12, ey + 22),
                  fill=rgb(darken(skin, 0.32)) + (120,))
    return Image.alpha_composite(img, layer)


def draw_hair_behind(img, spec, cx, cy, hw, hair):
    style = spec["hair_style"]
    rng = random.Random(spec["seed"] + 55)
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    col = rgb(hair) + (255,)
    dark = rgb(darken(hair, 0.3)) + (255,)
    hi = rgb(lighten(hair, 0.18)) + (105,)
    if style == "bob":
        pts = [(cx - hw * 1.24, cy - 150), (cx - hw * 1.38, cy + 40),
               (cx - hw * 1.28, cy + 220), (cx - hw * 0.88, cy + 285),
               (cx + hw * 0.88, cy + 285), (cx + hw * 1.28, cy + 220),
               (cx + hw * 1.38, cy + 40), (cx + hw * 1.24, cy - 150),
               (cx + hw * 0.86, cy - 260), (cx - hw * 0.86, cy - 260)]
        d.polygon(catmull(pts, 12, closed=True), fill=col)
        # side strands and highlights
        for i in range(24):
            side = -1 if i % 2 == 0 else 1
            x0 = cx + side * hw * (0.90 + rng.uniform(0.0, 0.28))
            y0 = cy - 130 + rng.uniform(-60, 250)
            d.line((x0, y0, x0 + side * rng.uniform(-14, 10), y0 + rng.uniform(45, 110)),
                   fill=hi if i % 4 == 0 else dark, width=rng.randint(2, 5))
    elif style in ("long_tied", "bun"):
        # hair behind neck and bun at rear crown
        d.ellipse((cx - hw * 0.95, cy - 280, cx + hw * 0.95, cy + 80), fill=col)
        if style == "bun":
            d.ellipse((cx - hw * 0.64, cy - 372, cx + hw * 0.18, cy - 244), fill=col)
            d.arc((cx - hw * 0.58, cy - 360, cx + hw * 0.12, cy - 250), 130, 330,
                  fill=hi, width=6)
        else:
            d.polygon(catmull([(cx - hw * 0.55, cy + 190), (cx - hw * 0.78, cy + 320),
                               (cx - hw * 0.16, cy + 380), (cx + hw * 0.20, cy + 370),
                               (cx + hw * 0.70, cy + 310), (cx + hw * 0.50, cy + 190)], 10),
                      fill=dark)
    elif style in ("wavy", "braids"):
        pts = [
            (cx - hw * 1.22, cy - 150), (cx - hw * 1.46, cy + 50),
            (cx - hw * 1.42, cy + 230), (cx - hw * 1.10, cy + 350),
            (cx - hw * 0.55, cy + 390), (cx + hw * 0.55, cy + 390),
            (cx + hw * 1.10, cy + 350), (cx + hw * 1.42, cy + 230),
            (cx + hw * 1.46, cy + 50), (cx + hw * 1.22, cy - 150),
            (cx + hw * 0.82, cy - 262), (cx - hw * 0.82, cy - 262),
        ]
        d.polygon(catmull(pts, 12, closed=True), fill=col)
        if style == "wavy":
            for i in range(14):
                t = i / 13.0
                y0 = cy - 100 + t * 440
                xl = cx - hw * (1.22 - 0.38 * abs(math.sin(t * 4.0 + 0.6)))
                xr = cx + hw * (1.22 - 0.38 * abs(math.sin(t * 4.0 + 1.4)))
                fill = hi if i % 3 == 0 else dark
                d.arc((xl - 42, y0 - 45, xl + 42, y0 + 55), 60, 260, fill=fill, width=7)
                d.arc((xr - 42, y0 - 45, xr + 42, y0 + 55), -80, 120, fill=fill, width=7)
        else:
            # braids falling over both shoulders
            for side in (-1, 1):
                for b in range(3):
                    bx = cx + side * hw * (0.72 + 0.20 * b)
                    for k in range(11):
                        by = cy + 120 + k * 34 + b * 18
                        off = (8 if k % 2 == 0 else -8)
                        d.ellipse((bx + off - 22, by - 20, bx + off + 22, by + 22),
                                  fill=col)
                        d.arc((bx + off - 18, by - 16, bx + off + 18, by + 18),
                              30 if k % 2 == 0 else 210, 250 if k % 2 == 0 else 430,
                              fill=hi if (k + b) % 3 == 0 else dark, width=4)
    elif style in ("curly", "curly_long", "short", "buzz"):
        # back hair volume for curls/short cuts
        d.ellipse((cx - hw * 1.12, cy - 266, cx + hw * 1.12, cy + 60), fill=col)
        if style in ("curly", "curly_long"):
            for i in range(46):
                ang = rng.uniform(math.pi, 2 * math.pi)
                rr = rng.uniform(0.76, 1.16)
                x = cx + math.cos(ang) * hw * rr
                y = cy - 52 + math.sin(ang) * 220 * rr
                r = rng.uniform(28, 52)
                d.ellipse((x - r, y - r, x + r, y + r),
                          fill=rgb(mix(hair, darken(hair, 0.35), rng.random() * 0.45)) + (255,))
        if style == "curly_long":
            for side in (-1, 1):
                for k in range(9):
                    x = cx + side * hw * rng.uniform(0.95, 1.35)
                    y = cy + 40 + k * rng.uniform(22, 38)
                    r = rng.uniform(26, 44)
                    d.ellipse((x - r, y - r, x + r, y + r),
                              fill=rgb(mix(hair, darken(hair, 0.28), rng.random() * 0.35)) + (255,))
    layer = layer.filter(ImageFilter.GaussianBlur(0.8))
    return Image.alpha_composite(img, layer)


def draw_hair_front(img, spec, cx, cy, hw, hair):
    style = spec["hair_style"]
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    col = rgb(hair) + (255,)
    dark = rgb(darken(hair, 0.32)) + (255,)
    hi = rgb(lighten(hair, 0.18)) + (105,)
    rng = random.Random(spec["seed"] + 77)
    hairline = cy - 128
    if style in ("bob", "wavy", "long_tied", "bun", "braids"):
        # temple/side frame panels
        for side in (-1, 1):
            pts = [
                (cx + side * hw * 0.55, cy - 250),
                (cx + side * hw * 1.15, cy - 180),
                (cx + side * hw * 1.26, cy - 30),
                (cx + side * hw * 1.10, cy + 110),
                (cx + side * hw * 0.90, cy + 40),
                (cx + side * hw * 0.95, cy - 90),
            ]
            d.polygon(catmull(pts, 10, closed=True), fill=col)
        # top cap
        cap = [
            (cx - hw * 1.02, cy - 190), (cx - hw * 0.72, cy - 272),
            (cx, cy - 300), (cx + hw * 0.72, cy - 272),
            (cx + hw * 1.02, cy - 190), (cx + hw * 0.86, cy - 148),
            (cx + hw * 0.42, cy - 184), (cx, cy - 172),
            (cx - hw * 0.42, cy - 184), (cx - hw * 0.86, cy - 148),
        ]
        d.polygon(catmull(cap, 12, closed=True), fill=col)
        # part / sweeping highlight strands
        for i in range(12):
            x0 = cx + hw * (-0.82 + i * 0.15)
            y0 = cy - 262 + abs(i - 6) * 4.0
            d.line((x0, y0, x0 + hw * 0.35, y0 + 78 + (i % 3) * 8),
                   fill=hi if i % 3 == 0 else dark, width=5 if i % 3 else 6)
        # fringe if bob
        if style == "bob":
            fringe = [
                (cx - hw * 0.86, cy - 170), (cx - hw * 0.50, cy - 220),
                (cx + hw * 0.26, cy - 222), (cx + hw * 0.82, cy - 170),
                (cx + hw * 0.92, cy - 118), (cx + hw * 0.20, cy - 146),
                (cx - hw * 0.42, cy - 138), (cx - hw * 0.90, cy - 116),
            ]
            d.polygon(catmull(fringe, 12, closed=True), fill=col)
            for i in range(8):
                d.line((cx - hw * 0.7 + i * hw * 0.2, cy - 200,
                        cx - hw * 0.62 + i * hw * 0.2, cy - 136),
                       fill=hi if i % 2 == 0 else dark, width=4)
        elif style in ("long_tied", "bun"):
            # clean swept sides framing temples
            for side in (-1, 1):
                d.arc((cx + side * hw * 0.35 - 80, cy - 290, cx + side * hw * 0.35 + 80, cy - 90),
                      120, 300, fill=hi, width=5)
            # top shine
            d.arc((cx - hw * 0.62, cy - 292, cx + hw * 0.42, cy - 214), 200, 330,
                  fill=hi, width=7)
    elif style == "curly":
        for i in range(54):
            ang = rng.uniform(math.pi * 1.02, math.pi * 1.98)
            rr = rng.uniform(0.72, 1.16)
            x = cx + math.cos(ang) * hw * rr
            y = cy - 76 + math.sin(ang) * 190 * rr
            if y > cy - 120 and abs(x - cx) < hw * 0.82:
                continue
            r = rng.uniform(24, 46)
            base_col = mix(hair, darken(hair, 0.35), rng.random() * 0.4)
            d.ellipse((x - r, y - r, x + r, y + r), fill=rgb(base_col) + (255,))
            d.arc((x - r * 0.8, y - r * 0.8, x + r * 0.8, y + r * 0.8),
                  200, 320, fill=hi if i % 3 == 0 else dark, width=5)
    elif style == "curly_long":
        for i in range(36):
            ang = rng.uniform(math.pi * 1.05, math.pi * 1.95)
            rr = rng.uniform(0.7, 1.08)
            x = cx + math.cos(ang) * hw * rr
            y = cy - 96 + math.sin(ang) * 175 * rr
            if y > cy - 124 and abs(x - cx) < hw * 0.78:
                continue
            r = rng.uniform(24, 44)
            d.ellipse((x - r, y - r, x + r, y + r),
                      fill=rgb(mix(hair, darken(hair, 0.3), rng.random() * 0.4)) + (255,))
    elif style == "short":
        cap = [
            (cx - hw * 1.0, cy - 178), (cx - hw * 0.74, cy - 250),
            (cx, cy - 276), (cx + hw * 0.74, cy - 250),
            (cx + hw * 1.0, cy - 178), (cx + hw * 0.88, cy - 126),
            (cx + hw * 0.55, cy - 154), (cx, cy - 162),
            (cx - hw * 0.55, cy - 154), (cx - hw * 0.88, cy - 126),
        ]
        d.polygon(catmull(cap, 12, closed=True), fill=col)
        for i in range(28):
            x = cx + rng.uniform(-0.86, 0.86) * hw
            y = cy - 240 + abs(x - cx) * 0.28 + rng.uniform(-16, 36)
            d.line((x, y, x + rng.uniform(-10, 10), y + rng.uniform(22, 46)),
                   fill=dark if i % 3 else hi, width=3)
    elif style == "buzz":
        cap = [
            (cx - hw * 0.98, cy - 168), (cx - hw * 0.72, cy - 238),
            (cx, cy - 262), (cx + hw * 0.72, cy - 238),
            (cx + hw * 0.98, cy - 168), (cx + hw * 0.86, cy - 132),
            (cx + hw * 0.55, cy - 154), (cx, cy - 162),
            (cx - hw * 0.55, cy - 154), (cx - hw * 0.86, cy - 132),
        ]
        d.polygon(catmull(cap, 12, closed=True), fill=rgb(mix(hair, (0.42, 0.39, 0.36), 0.25)) + (235,))
        # subtle hairline noise strokes
        for i in range(70):
            x = cx + rng.uniform(-0.86, 0.86) * hw
            y = cy - 244 + abs(x - cx) * 0.3 + rng.uniform(-6, 20)
            d.line((x, y, x + rng.uniform(-4, 4), y + rng.uniform(4, 12)),
                   fill=dark, width=2)
    elif style == "bald":
        # low side hair around the ears only
        side_col = rgb(mix(hair, (0.46, 0.46, 0.47), 0.35)) + (215,)
        for side in (-1, 1):
            x = cx + side * hw * 0.98
            d.ellipse((x - 18, cy + 30, x + 18, cy + 148), fill=side_col)
            for i in range(6):
                y = cy + 44 + i * 16
                d.line((x - side * 4, y, x + side * 4, y + 15),
                       fill=hi, width=3)
    layer = layer.filter(ImageFilter.GaussianBlur(0.7))
    return Image.alpha_composite(img, layer)


def draw_eye(base, cx, cy, ew, eh, iris_col, spec, side):
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    top = [(cx - ew, cy + 2), (cx - ew * 0.55, cy - eh * 0.82),
           (cx - ew * 0.12, cy - eh), (cx + ew * 0.5, cy - eh * 0.72),
           (cx + ew, cy + 2)]
    bottom = [(cx + ew * 0.62, cy + eh * 0.62), (cx + ew * 0.05, cy + eh * 0.82),
              (cx - ew * 0.55, cy + eh * 0.58)]
    outline = catmull(top + bottom, 10, closed=False)
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    # sclera slightly shaded
    d.polygon(outline, fill=rgb(mix((0.92, 0.89, 0.85), spec["skin"], 0.12)) + (255,))
    # shadow top of sclera
    d.arc((cx - ew, cy - eh * 1.2, cx + ew, cy + eh * 1.4), 195, 345,
          fill=rgb(darken(spec["skin"], 0.45)) + (105,), width=7)
    # iris
    ix = cx + (-2 if side < 0 else 2)
    iy = cy - 1
    ir = eh * 0.86
    d.ellipse((ix - ir, iy - ir, ix + ir, iy + ir), fill=rgb(darken(iris_col, 0.38)) + (255,))
    d.ellipse((ix - ir * 0.84, iy - ir * 0.84, ix + ir * 0.84, iy + ir * 0.84),
              fill=rgb(iris_col) + (255,))
    d.ellipse((ix - ir * 0.55, iy - ir * 0.48, ix + ir * 0.55, iy + ir * 0.62),
              fill=rgb(lighten(iris_col, 0.28)) + (170,))
    d.ellipse((ix - ir * 0.40, iy - ir * 0.40, ix + ir * 0.40, iy + ir * 0.40),
              fill=(10, 9, 9, 255))
    d.ellipse((ix - ir * 0.45, iy - ir * 0.55, ix - ir * 0.08, iy - ir * 0.18),
              fill=(250, 250, 250, 235))
    # composite eye through almond mask
    base.alpha_composite(Image.composite(layer, Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0)), mask))
    d2 = ImageDraw.Draw(base)
    # upper lash line
    upper = catmull(top, 10, closed=False)
    d2.line(upper, fill=rgb(darken(spec["hair"], 0.55)) + (235,), width=7 if spec["sex"] == "f" else 6)
    lower = catmull(bottom, 10, closed=False)
    d2.line(lower, fill=rgb(mix(spec["skin"], (0.32, 0.22, 0.18), 0.45)) + (160,), width=4)
    # lash flicks for women
    if spec["sex"] == "f":
        sign = -1 if side < 0 else 1
        for k in range(3):
            x0 = cx + sign * (ew * 0.78 + k * 5)
            y0 = cy - eh * 0.18 - k * 4
            d2.line((x0, y0, x0 + sign * 10, y0 - 10 - k * 2),
                    fill=(26, 20, 20, 200), width=3)
    # eyelid crease
    d2.arc((cx - ew * 1.08, cy - eh * 2.0, cx + ew * 1.08, cy + eh * 0.85), 205, 335,
           fill=rgb(darken(spec["skin"], 0.35)) + (120,), width=5)


def draw_features(img, spec, cx, cy, hw, skin, hair, iris_col):
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    sm = spec["sex"]
    age = spec["age"]
    eye_y = cy - 34
    eye_ew = hw * 0.30
    eye_eh = hw * 0.145
    eye_dx = hw * 0.44
    draw_eye(img, cx - eye_dx, eye_y, eye_ew, eye_eh, iris_col, spec, -1)
    draw_eye(img, cx + eye_dx, eye_y, eye_ew, eye_eh, iris_col, spec, 1)
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # eye bags / age creases
    if age >= 42:
        for side in (-1, 1):
            ex = cx + side * eye_dx
            d.arc((ex - eye_ew * 0.95, eye_y + eye_eh * 0.35,
                   ex + eye_ew * 0.95, eye_y + eye_eh * 2.2), 25, 155,
                  fill=rgb(darken(skin, 0.34)) + (105,), width=5)
    # eyebrows
    brow_col = rgb(darken(hair, 0.22)) + (235,)
    brow_y = eye_y - hw * 0.36
    for side in (-1, 1):
        ex = cx + side * eye_dx
        thick = hw * (0.085 if sm == "f" else 0.11) * (1.0 + (age - 35) * 0.001)
        pts_top = [
            (ex - side * eye_ew * 1.05, brow_y + 8),
            (ex - side * eye_ew * 0.35, brow_y - thick * 0.4),
            (ex + side * eye_ew * 0.50, brow_y - thick * 0.85),
            (ex + side * eye_ew * 1.05, brow_y - thick * 0.25),
        ]
        pts_bottom = [(p[0], p[1] + thick) for p in reversed(pts_top)]
        d.polygon(catmull(pts_top + pts_bottom, 8, closed=True), fill=brow_col)
        # brow hair strokes
        for k in range(8):
            t = k / 7.0
            bx = ex - side * eye_ew * (1.0 - t * 2.0)
            by = brow_y - thick * 0.25 + (t - 0.5) * 3
            d.line((bx, by, bx + side * 8, by - 8),
                   fill=rgb(lighten(hair, 0.12)) + (110,), width=2)
    # nose
    nose_y = cy + 100
    nose_w = hw * (0.26 if sm == "f" else 0.31)
    soft = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(soft)
    # bridge side shadow on right
    sd.line((cx + nose_w * 0.22, eye_y + 18, cx + nose_w * 0.34, nose_y - 8),
            fill=rgb(darken(skin, 0.36)) + (145,), width=11)
    sd.line((cx - nose_w * 0.10, eye_y + 24, cx - nose_w * 0.14, nose_y - 18),
            fill=rgb(lighten(skin, 0.30)) + (130,), width=9)
    sd.ellipse((cx - nose_w * 0.56, nose_y - 20, cx + nose_w * 0.56, nose_y + 22),
               fill=rgb(lighten(skin, 0.16)) + (130,))
    soft = soft.filter(ImageFilter.GaussianBlur(8))
    img = Image.alpha_composite(img, soft)
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # nostrils and under-nose shadow
    d.ellipse((cx - nose_w * 0.42, nose_y + 6, cx - nose_w * 0.12, nose_y + 22),
              fill=rgb(darken(skin, 0.55)) + (165,))
    d.ellipse((cx + nose_w * 0.12, nose_y + 6, cx + nose_w * 0.42, nose_y + 22),
              fill=rgb(darken(skin, 0.55)) + (165,))
    d.arc((cx - nose_w * 0.55, nose_y - 2, cx + nose_w * 0.55, nose_y + 34), 20, 160,
          fill=rgb(darken(skin, 0.44)) + (160,), width=6)
    d.ellipse((cx - nose_w * 0.16, nose_y - 20, cx + nose_w * 0.12, nose_y - 8),
              fill=rgb(lighten(skin, 0.38)) + (110,))
    # cheeks blush and nasolabial hints
    if age >= 40 or spec.get("rosy"):
        cheeks = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        cd = ImageDraw.Draw(cheeks)
        for side in (-1, 1):
            ex = cx + side * hw * 0.55
            cd.ellipse((ex - hw * 0.25, cy + 30, ex + hw * 0.25, cy + 118),
                       fill=rgb(mix(skin, (0.82, 0.38, 0.32), 0.42)) + (70 if age >= 40 else 45,))
            if age >= 38:
                sx = cx + side * hw * (nose_w / hw * 0.55 + 0.24)
                cd.arc((sx - hw * 0.24, nose_y + 20, sx + hw * 0.24, nose_y + 150),
                       20, 160, fill=rgb(darken(skin, 0.40)) + (105,), width=5)
        cheeks = cheeks.filter(ImageFilter.GaussianBlur(9))
        img = Image.alpha_composite(img, cheeks)
        layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
    # mouth
    mouth_y = cy + 152
    mouth_w = hw * (0.40 if sm == "f" else 0.45)
    lip_red = mix(skin, (0.62, 0.22, 0.22), 0.46 if sm == "f" else 0.26)
    lip_col = mix(skin, lip_red, 0.72)
    upper_pts = [
        (cx - mouth_w, mouth_y - 2),
        (cx - mouth_w * 0.46, mouth_y - 17),
        (cx - mouth_w * 0.14, mouth_y - 24),
        (cx, mouth_y - 15),
        (cx + mouth_w * 0.14, mouth_y - 24),
        (cx + mouth_w * 0.46, mouth_y - 17),
        (cx + mouth_w, mouth_y - 2),
        (cx + mouth_w * 0.45, mouth_y + 2),
        (cx, mouth_y + 4),
        (cx - mouth_w * 0.45, mouth_y + 2),
    ]
    d.polygon(catmull(upper_pts, 8, closed=True), fill=rgb(lip_col) + (235,))
    lower_pts = [
        (cx - mouth_w * 0.96, mouth_y - 1),
        (cx - mouth_w * 0.50, mouth_y + 3),
        (cx, mouth_y + 5),
        (cx + mouth_w * 0.50, mouth_y + 3),
        (cx + mouth_w * 0.96, mouth_y - 1),
        (cx + mouth_w * 0.62, mouth_y + 24),
        (cx + mouth_w * 0.20, mouth_y + 37),
        (cx, mouth_y + 39),
        (cx - mouth_w * 0.20, mouth_y + 37),
        (cx - mouth_w * 0.62, mouth_y + 24),
    ]
    d.polygon(catmull(lower_pts, 8, closed=True), fill=rgb(lighten(lip_col, 0.08)) + (240,))
    # lip line, corner shadows, highlight
    d.line(catmull([(cx - mouth_w * 0.98, mouth_y - 1), (cx - mouth_w * 0.4, mouth_y + 2),
                    (cx, mouth_y + 4), (cx + mouth_w * 0.4, mouth_y + 2),
                    (cx + mouth_w * 0.98, mouth_y - 1)], 8, closed=False),
           fill=rgb(darken(lip_col, 0.48)) + (220,), width=5)
    d.ellipse((cx - mouth_w * 0.25, mouth_y + 14, cx + mouth_w * 0.25, mouth_y + 23),
              fill=rgb(lighten(lip_col, 0.45)) + (95,))
    d.arc((cx - mouth_w * 0.8, mouth_y + 22, cx + mouth_w * 0.8, mouth_y + 46), 20, 160,
          fill=rgb(darken(skin, 0.38)) + (100,), width=5)
    # freckles
    if spec.get("freckles"):
        for _ in range(110):
            ang = rng_angle(spec["seed"], _)
            fx = cx + math.cos(ang) * hw * (0.28 + 0.46 * ((_ * 37) % 100) / 100.0)
            fy = cy + 16 + math.sin(ang) * 46 + ((_ * 13) % 30)
            r = 2.4 + ((_ * 7) % 3)
            d.ellipse((fx - r, fy - r, fx + r, fy + r),
                      fill=rgb(mix(skin, (0.34, 0.22, 0.16), 0.55)) + (85,))
    # scar
    if spec.get("scar"):
        cx0 = cx + hw * 0.44
        cy0 = cy + 26
        d.line((cx0, cy0, cx0 + hw * 0.16, cy0 + hw * 0.24),
               fill=rgb(lighten(skin, 0.40)) + (150,), width=9)
        d.line((cx0 + 5, cy0, cx0 + hw * 0.16 + 5, cy0 + hw * 0.24),
               fill=rgb(darken(skin, 0.42)) + (120,), width=5)
    # wrinkles
    if age >= 48:
        wr = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        wd = ImageDraw.Draw(wr)
        for k in range(3):
            y = cy - 154 - k * 20
            wd.arc((cx - hw * 0.58, y - 10, cx + hw * 0.58, y + 26), 200, 340,
                   fill=rgb(darken(skin, 0.42)) + (95 - k * 12,), width=5)
        for side in (-1, 1):
            ex = cx + side * (eye_dx + eye_ew + 16)
            for k in range(3):
                wd.line((ex, eye_y - 12 + k * 10, ex + side * 24, eye_y - 22 + k * 16),
                        fill=rgb(darken(skin, 0.42)) + (95,), width=4)
        wr = wr.filter(ImageFilter.GaussianBlur(1.4))
        img = Image.alpha_composite(img, wr)
    img = Image.alpha_composite(img, layer)
    # facial hair
    if spec.get("beard"):
        img = draw_facial_hair(img, spec, cx, cy, hw, hair, mouth_y)
    if spec.get("glasses"):
        img = draw_glasses(img, spec, cx, eye_y, eye_dx, eye_ew, eye_eh)
    return img


def rng_angle(seed, i):
    return ((seed * 97 + i * 137) % 360) * math.pi / 180.0


def draw_facial_hair(img, spec, cx, cy, hw, hair, mouth_y):
    style = spec["beard"]
    beard_col = hair
    if style == "gray":
        beard_col = mix(hair, (0.72, 0.73, 0.74), 0.55)
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    col = rgb(beard_col) + (190,)
    if style in ("short", "gray", "full"):
        jaw = [
            (cx - hw * 0.86, cy + 102), (cx - hw * 0.64, cy + 190),
            (cx - hw * 0.30, cy + 250), (cx, cy + 262),
            (cx + hw * 0.30, cy + 250), (cx + hw * 0.64, cy + 190),
            (cx + hw * 0.86, cy + 102), (cx + hw * 0.72, cy + 76),
            (cx + hw * 0.52, cy + 152), (cx + hw * 0.25, cy + 184),
            (cx - hw * 0.25, cy + 184), (cx - hw * 0.52, cy + 152),
            (cx - hw * 0.72, cy + 76),
        ]
        d.polygon(catmull(jaw, 10, closed=True), fill=col)
        # moustache
        m = [
            (cx - hw * 0.42, mouth_y - 30), (cx - hw * 0.15, mouth_y - 48),
            (cx, mouth_y - 36), (cx + hw * 0.15, mouth_y - 48),
            (cx + hw * 0.42, mouth_y - 30), (cx + hw * 0.34, mouth_y - 14),
            (cx + hw * 0.10, mouth_y - 24), (cx, mouth_y - 20),
            (cx - hw * 0.10, mouth_y - 24), (cx - hw * 0.34, mouth_y - 14),
        ]
        d.polygon(catmull(m, 8, closed=True), fill=col)
        # short hair strokes for texture
        rng = random.Random(spec["seed"] + 311)
        for _ in range(150):
            side = -1 if rng.random() < 0.5 else 1
            bx = cx + side * rng.uniform(0.18, 0.82) * hw
            by = cy + rng.uniform(90, 252)
            d.line((bx, by, bx + rng.uniform(-4, 4), by + rng.uniform(12, 24)),
                   fill=rgb(lighten(beard_col, 0.22)) + (75,), width=2)
    elif style == "stubble":
        jaw = [
            (cx - hw * 0.84, cy + 100), (cx - hw * 0.62, cy + 186),
            (cx - hw * 0.28, cy + 242), (cx, cy + 254),
            (cx + hw * 0.28, cy + 242), (cx + hw * 0.62, cy + 186),
            (cx + hw * 0.84, cy + 100), (cx + hw * 0.68, cy + 88),
            (cx + hw * 0.46, cy + 152), (cx, cy + 172),
            (cx - hw * 0.46, cy + 152), (cx - hw * 0.68, cy + 88),
        ]
        d.polygon(catmull(jaw, 10, closed=True), fill=rgb(mix(hair, spec["skin"], 0.25)) + (120,))
        m = [(cx - hw * 0.36, mouth_y - 28), (cx, mouth_y - 42),
             (cx + hw * 0.36, mouth_y - 28), (cx + hw * 0.28, mouth_y - 18),
             (cx, mouth_y - 26), (cx - hw * 0.28, mouth_y - 18)]
        d.polygon(catmull(m, 8, closed=True), fill=rgb(mix(hair, spec["skin"], 0.25)) + (130,))
    elif style == "goatee":
        chin = [(cx - hw * 0.26, mouth_y + 28), (cx + hw * 0.26, mouth_y + 28),
                (cx + hw * 0.20, mouth_y + 86), (cx, mouth_y + 104),
                (cx - hw * 0.20, mouth_y + 86)]
        d.polygon(catmull(chin, 8, closed=True), fill=col)
    layer = layer.filter(ImageFilter.GaussianBlur(1.2))
    return Image.alpha_composite(img, layer)


def draw_glasses(img, spec, cx, eye_y, eye_dx, ew, eh):
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    frame = rgb(darken(spec["hair"], 0.35)) + (235,)
    for side in (-1, 1):
        ex = cx + side * eye_dx
        rx = ew * 1.28
        ry = eh * 1.66
        d.rounded_rectangle((ex - rx, eye_y - ry, ex + rx, eye_y + ry),
                            radius=int(eh * 1.1), outline=frame, width=8)
        # lens glare
        d.arc((ex - rx * 0.8, eye_y - ry * 0.8, ex + rx * 0.2, eye_y + ry * 0.2),
              180, 270, fill=(210, 240, 250, 80), width=7)
        d.line((ex + side * rx, eye_y - 6, cx + side * 1.76 * eye_dx, eye_y - 8),
               fill=frame, width=8)
    d.arc((cx - eye_dx * 0.45, eye_y - 16, cx + eye_dx * 0.45, eye_y + 12), 200, 340,
          fill=frame, width=8)
    return Image.alpha_composite(img, layer)


def render_portrait(spec):
    rng = random.Random(spec["seed"])
    n = SIZE
    img = background(spec, rng)
    cx, cy = 512, 442
    hw = 172.0 * spec["face_width"]
    skin = spec["skin"]
    hair = spec["hair"]
    accent = spec["accent"]

    img = draw_neck(img, spec, cx, cy, hw, skin)
    img = draw_uniform(img, spec, rng)
    img = draw_hair_behind(img, spec, cx, cy, hw, hair)

    # ---- head base + smooth studio lighting
    head = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    hd = ImageDraw.Draw(head)
    outline = head_outline(cx, cy, hw, spec["jaw"])
    hd.polygon(outline, fill=rgb(skin) + (255,))
    # subtle skin variation / texture
    arr = np.asarray(head, dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    nx = (xx - cx) / hw
    ny = (yy - cy) / 240.0
    # light from upper-left with right/bottom shadow, cheek highlights, rim from right
    key = np.exp(-((nx + 0.42) ** 2 * 0.85 + (ny + 0.30) ** 2 * 1.1))
    cheek = np.exp(-((nx + 0.50) ** 2 * 4.0 + (ny - 0.10) ** 2 * 6.0))
    edge = np.clip((np.abs(nx) ** 2.4 + np.abs(ny) ** 3.2), 0.0, 2.0)
    shade = 0.84 + 0.22 * key + 0.09 * cheek - 0.16 * np.clip(nx, 0.0, 1.0) - 0.10 * edge
    shade += 0.05 * np.exp(-((nx - 1.0) ** 2 * 10.0))
    mask = arr[..., 3] > 0.01
    arr[..., :3] = np.clip(arr[..., :3] * shade[..., None], 0.0, 1.0)
    # warm subsurface on lit cheek and cool shadow on dark side
    warm = np.exp(-((nx + 0.30) ** 2 * 2.0 + (ny - 0.06) ** 2 * 4.5))
    arr[..., 0] += warm * 0.045
    arr[..., 1] += warm * 0.015
    cool = np.clip(nx, 0.0, 1.0) * np.clip(ny + 0.2, 0.0, 1.0)
    arr[..., 2] += cool * 0.050
    arr[..., :3] = np.clip(arr[..., :3], 0.0, 1.0)
    # skin texture noise only inside head mask
    noise = (np.random.default_rng(spec["seed"]).random((n, n)).astype(np.float32) - 0.5) * 0.024
    arr[..., :3] += noise[..., None] * mask[..., None]
    arr[..., :3] = np.clip(arr[..., :3], 0.0, 1.0)
    head = Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8), "RGBA")

    img = draw_ears(img, spec, cx, cy, hw, skin)
    img = Image.alpha_composite(img, head)
    # soft cheek contour / temple shadow inside head
    contour = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    cd = ImageDraw.Draw(contour)
    cd.arc((cx - hw * 1.02, cy - 230, cx + hw * 1.02, cy + 255), -38, 42,
           fill=rgb(darken(skin, 0.45)) + (85,), width=28)
    cd.arc((cx - hw * 1.02, cy - 230, cx + hw * 1.02, cy + 255), 120, 230,
           fill=rgb(darken(skin, 0.40)) + (70,), width=22)
    contour = contour.filter(ImageFilter.GaussianBlur(13))
    # only let contour hit face area
    contour.putalpha(Image.composite(contour.getchannel("A"), Image.new("L", (n, n), 0),
                                     Image.fromarray((mask.astype(np.uint8) * 255), "L")))
    img = Image.alpha_composite(img, contour)

    img = draw_hair_front(img, spec, cx, cy, hw, hair)
    img = draw_features(img, spec, cx, cy, hw, skin, hair, spec["iris"])

    # subtle cyan rim light on right edge of head/shoulders
    rim = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim)
    rd.arc((cx - hw * 1.04, cy - 242, cx + hw * 1.04, cy + 260), -48, 42,
           fill=rgb(lighten(accent, 0.35)) + (125,), width=16)
    rim = rim.filter(ImageFilter.GaussianBlur(8))
    img = Image.alpha_composite(img, rim)

    # vignette + gentle filmic grade
    arr = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    vx = (xx / (n - 1) - 0.5) * 2.0
    vy = (yy / (n - 1) - 0.5) * 2.0
    vig = np.clip(1.0 - 0.22 * (vx ** 2 + vy ** 2), 0.55, 1.0)
    arr = arr * vig[..., None]
    # mild S-curve contrast and saturation
    arr = np.clip((arr - 0.5) * 1.07 + 0.5, 0.0, 1.0)
    gray = arr.mean(axis=2, keepdims=True)
    arr = np.clip(gray + (arr - gray) * 1.06, 0.0, 1.0)
    out = Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8), "RGB")
    out = out.filter(ImageFilter.GaussianBlur(0.35))
    out = out.resize((FINAL, FINAL), Image.Resampling.LANCZOS)
    return out


SPECS = [
    {"id": "pilot_01", "sex": "f", "age": 31, "seed": 101, "skin": hexc("#6b4229"),
     "hair": hexc("#1b1412"), "hair_style": "curly", "iris": hexc("#4b2e1c"),
     "accent": hexc("#35b8d8"), "beard": "", "face_width": 0.98, "jaw": 0.90,
     "freckles": False, "scar": False, "glasses": False, "rosy": True},
    {"id": "pilot_02", "sex": "m", "age": 53, "seed": 102, "skin": hexc("#c69872"),
     "hair": hexc("#5a5c60"), "hair_style": "short", "iris": hexc("#3d2a1a"),
     "accent": hexc("#4fd1ff"), "beard": "gray", "face_width": 1.03, "jaw": 0.96,
     "freckles": False, "scar": False, "glasses": False, "rosy": False},
    {"id": "pilot_03", "sex": "f", "age": 26, "seed": 103, "skin": hexc("#9b6a4a"),
     "hair": hexc("#171210"), "hair_style": "long_tied", "iris": hexc("#4a2c19"),
     "accent": hexc("#5ce0c0"), "beard": "", "face_width": 0.94, "jaw": 0.84,
     "freckles": False, "scar": False, "glasses": False, "rosy": True},
    {"id": "pilot_04", "sex": "m", "age": 62, "seed": 104, "skin": hexc("#c99a7e"),
     "hair": hexc("#7e8287"), "hair_style": "bald", "iris": hexc("#5d7c92"),
     "accent": hexc("#ffcf6b"), "beard": "gray", "face_width": 1.04, "jaw": 0.94,
     "freckles": False, "scar": False, "glasses": False, "rosy": False},
    {"id": "pilot_05", "sex": "f", "age": 42, "seed": 105, "skin": hexc("#b67c55"),
     "hair": hexc("#2c1b14"), "hair_style": "wavy", "iris": hexc("#4a3221"),
     "accent": hexc("#ff9f5c"), "beard": "", "face_width": 0.98, "jaw": 0.90,
     "freckles": False, "scar": False, "glasses": False, "rosy": True},
    {"id": "pilot_06", "sex": "m", "age": 32, "seed": 106, "skin": hexc("#a8734e"),
     "hair": hexc("#151110"), "hair_style": "short", "iris": hexc("#3b2718"),
     "accent": hexc("#6ee7a8"), "beard": "short", "face_width": 1.02, "jaw": 0.94,
     "freckles": False, "scar": False, "glasses": False, "rosy": False},
    {"id": "pilot_07", "sex": "f", "age": 50, "seed": 107, "skin": hexc("#8f5f41"),
     "hair": hexc("#3e3e43"), "hair_style": "braids", "iris": hexc("#35241a"),
     "accent": hexc("#c79cff"), "beard": "", "face_width": 1.0, "jaw": 0.92,
     "freckles": False, "scar": False, "glasses": False, "rosy": False},
    {"id": "pilot_08", "sex": "m", "age": 28, "seed": 108, "skin": hexc("#7f5135"),
     "hair": hexc("#15110f"), "hair_style": "buzz", "iris": hexc("#3c2818"),
     "accent": hexc("#4fd1ff"), "beard": "stubble", "face_width": 1.06, "jaw": 1.0,
     "freckles": False, "scar": False, "glasses": False, "rosy": False},
    {"id": "pilot_09", "sex": "f", "age": 24, "seed": 109, "skin": hexc("#d2a17f"),
     "hair": hexc("#4a2a1a"), "hair_style": "curly_long", "iris": hexc("#4c6b56"),
     "accent": hexc("#5ce0c0"), "beard": "", "face_width": 0.95, "jaw": 0.85,
     "freckles": True, "scar": False, "glasses": False, "rosy": True},
    {"id": "pilot_10", "sex": "m", "age": 47, "seed": 110, "skin": hexc("#5c3824"),
     "hair": hexc("#151211"), "hair_style": "bald", "iris": hexc("#2f2117"),
     "accent": hexc("#ff8a5c"), "beard": "stubble", "face_width": 1.04, "jaw": 0.98,
     "freckles": False, "scar": True, "glasses": False, "rosy": False},
    {"id": "pilot_11", "sex": "f", "age": 61, "seed": 111, "skin": hexc("#d3ad92"),
     "hair": hexc("#a1a5aa"), "hair_style": "bob", "iris": hexc("#4b3828"),
     "accent": hexc("#4fd1ff"), "beard": "", "face_width": 0.96, "jaw": 0.88,
     "freckles": False, "scar": False, "glasses": True, "rosy": False},
    {"id": "pilot_12", "sex": "m", "age": 37, "seed": 112, "skin": hexc("#b78762"),
     "hair": hexc("#3a2418"), "hair_style": "curly", "iris": hexc("#4d3a24"),
     "accent": hexc("#c79cff"), "beard": "goatee", "face_width": 0.99, "jaw": 0.92,
     "freckles": False, "scar": False, "glasses": True, "rosy": False},
]


def main():
    os.makedirs(OUT, exist_ok=True)
    for spec in SPECS:
        img = render_portrait(spec)
        path = os.path.join(OUT, spec["id"] + ".png")
        img.save(path, optimize=True)
        print("portrait", spec["id"])
    # optional QA contact sheet in temp (never committed)
    try:
        sheet = Image.new("RGB", (4 * 256, 3 * 256), (6, 16, 26))
        for i, spec in enumerate(SPECS):
            p = os.path.join(OUT, spec["id"] + ".png")
            if os.path.exists(p):
                tile = Image.open(p).convert("RGB").resize((256, 256), Image.Resampling.LANCZOS)
                sheet.paste(tile, ((i % 4) * 256, (i // 4) * 256))
        sheet.save(os.path.join(os.environ.get("TEMP", "."), "pilot_contact_sheet.png"))
    except Exception:
        pass


if __name__ == "__main__":
    main()
