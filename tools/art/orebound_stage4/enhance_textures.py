"""Texture polish pass for the stage 3/4 Orebound model catalog.

Reads the extracted PNG maps beside each GLB, applies a deterministic
procedural detail/wear/PBR enhancement pass (original generated textures only),
overwrites the extracted PNGs and re-embeds the new PNG bytes into the GLB so a
fresh checkout imports the same images.

Usage:
    python tools/art/orebound_stage4/enhance_textures.py [path_substring ...]
"""
from __future__ import annotations

import io
import json
import math
import os
import struct
import sys
import zlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, gaussian_filter1d

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
ART = os.path.join(ROOT, "assets", "art3d")
MODEL_DIRS = ["asteroids", "hulls", "ships", "stations", "structures", "props", "debris", "anomalies"]

_PATTERN_CACHE = {}


def smoothstep(a, b, x):
    t = np.clip((x - a) / max(1e-6, b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def luma(rgb):
    return rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114


def upscale_grid(rng, h, w, gh, gw):
    grid = rng.random((gh, gw), dtype=np.float32)
    small = Image.fromarray((grid * 255.0).astype(np.uint8), "L")
    big = small.resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(big, dtype=np.float32) / 255.0


def make_scratch_map(h, w, seed):
    rng = np.random.default_rng(seed)
    canvas = Image.new("L", (w, h), 128)
    draw = ImageDraw.Draw(canvas)
    count = int(55 * (w / 1024.0) * (h / 1024.0)) + 16
    for _ in range(count):
        x0 = rng.uniform(0, w)
        y0 = rng.uniform(0, h)
        length = rng.uniform(w * 0.012, w * 0.085)
        ang = rng.choice([0.0, math.pi * 0.5, rng.uniform(0, math.pi)]) + rng.normal(0.0, 0.12)
        x1 = x0 + math.cos(ang) * length
        y1 = y0 + math.sin(ang) * length
        val = 128 + int(rng.choice([-1, 1]) * rng.uniform(10, 30))
        draw.line((x0, y0, x1, y1), fill=val, width=1 if rng.random() < 0.85 else 2)
    return np.asarray(canvas.filter(ImageFilter.GaussianBlur(0.55)), dtype=np.float32) / 255.0


def patterns(h, w):
    key = (h, w)
    if key in _PATTERN_CACHE:
        return _PATTERN_CACHE[key]
    rng = np.random.default_rng(987654 + h * 31 + w)
    low = upscale_grid(rng, h, w, max(3, h // 144), max(3, w // 144))
    mid = upscale_grid(rng, h, w, max(4, h // 28), max(4, w // 28))
    # vertically and horizontally brushed smears
    sv = gaussian_filter1d(rng.random(w, dtype=np.float32), max(1.0, w / 220.0), mode="wrap")
    sv = (sv - sv.min()) / max(1e-5, sv.max() - sv.min())
    sh = gaussian_filter1d(rng.random(h, dtype=np.float32), max(1.0, h / 220.0), mode="wrap")
    sh = (sh - sh.min()) / max(1e-5, sh.max() - sh.min())
    streak_v = np.broadcast_to(sv[None, :], (h, w)).astype(np.float32)
    streak_h = np.broadcast_to(sh[:, None], (h, w)).astype(np.float32)
    scratch = make_scratch_map(h, w, 424242 + h)
    pat = {
        "low": low,
        "mid": mid,
        "streak_v": streak_v,
        "streak_h": streak_h,
        "scratch": scratch,
    }
    _PATTERN_CACHE[key] = pat
    return pat


def roll_patterns(pat, seed):
    rng = np.random.default_rng(seed)
    h, w = pat["low"].shape
    sy = int(rng.integers(0, h))
    sx = int(rng.integers(0, w))
    out = {}
    for name, arr in pat.items():
        rolled = np.roll(arr, (sy, sx), axis=(0, 1))
        if rng.random() < 0.5:
            rolled = rolled[:, ::-1]
        if rng.random() < 0.5:
            rolled = rolled[::-1, :]
        if name in ("streak_v", "streak_h") and rng.random() < 0.5:
            rolled = rolled.T
        out[name] = rolled.astype(np.float32)
    return out


def encode_normal(x, y, z):
    length = np.sqrt(x * x + y * y + z * z)
    length = np.maximum(length, 1e-5)
    n = np.stack([x / length, y / length, z / length], axis=-1)
    return np.clip(n * 0.5 + 0.5, 0.0, 1.0)


def enhance_emissive(ef, scale, seed):
    if float(ef.max()) < 0.012:
        return ef
    p = roll_patterns(patterns(ef.shape[0], ef.shape[1]), seed + 91)
    base_glow = ef * 1.15
    halo = gaussian_filter(ef, sigma=(3.0 * scale, 3.0 * scale, 0), mode="nearest")
    halo2 = gaussian_filter(ef, sigma=(7.0 * scale, 7.0 * scale, 0), mode="nearest")
    out = base_glow + halo * 0.55 + halo2 * 0.28
    # very gentle shimmer variation so flat emissive plates do not look plastic
    out *= (0.92 + 0.16 * p["mid"])[..., None]
    return np.clip(out, 0.0, 1.0)


def enhance_tech(paths, maps, seed):
    base = maps.get("basecolor")
    normal = maps.get("normal")
    orm = maps.get("orm")
    emissive = maps.get("emissive")
    if base is None:
        return maps
    h, w = base.shape[:2]
    if normal is not None and normal.shape[:2] != (h, w):
        normal = None
    if orm is not None and orm.shape[:2] != (h, w):
        orm = None
    if emissive is not None and emissive.shape[:2] != (h, w):
        emissive = None
    s = w / 1024.0
    p = roll_patterns(patterns(h, w), seed + 11)
    lum = luma(base)
    blur_l = gaussian_filter(lum, sigma=max(1.2, 3.0 * s), mode="nearest")
    lum_detail = lum - blur_l
    lum2 = np.clip(lum + lum_detail * 0.58, 0.0, 1.0)
    ratio = np.clip(lum2 / np.maximum(lum, 0.035), 0.55, 1.65)
    col = base * ratio[..., None]

    # richer paint / material colour without blowing saturation
    l2 = luma(col)[..., None]
    col = l2 + (col - l2) * 1.17

    # broad grime, brushed streaks and panel-level tonal variation
    weather = ((p["low"] - 0.5) * 0.15 + (p["mid"] - 0.5) * 0.09
               + (p["streak_v"] - 0.5) * 0.045 + (p["streak_h"] - 0.5) * 0.03)
    col *= (1.0 + weather[..., None])

    # micro grain is derived from the source's own texture rather than added noise,
    # keeping the PNG maps compact while keeping their compression-friendly detail.
    scr = p["scratch"]
    scratch_delta = np.clip(scr - 0.515, 0.0, 1.0) * 2.3 - np.clip(0.485 - scr, 0.0, 1.0) * 2.3
    col += scratch_delta[..., None] * 0.13

    # edge highlights and crevice darkening derived from the source atlas
    edge_light = np.clip(lum - gaussian_filter(lum, sigma=max(0.65, 0.8 * s), mode="nearest"), 0.0, 1.0)
    crevice = np.clip(gaussian_filter(lum, sigma=max(1.2, 2.6 * s), mode="nearest") - lum, 0.0, 1.0)
    col += edge_light[..., None] * 0.17
    col -= crevice[..., None] * (0.30 + 0.35 * col)

    # tame over-bright white paint so panel details stay readable under the star light
    bright = smoothstep(0.60, 0.96, luma(col))
    col *= (1.0 - 0.11 * bright[..., None])
    col *= 0.965
    base_out = np.clip(col, 0.0, 1.0)

    out = dict(maps)
    out["basecolor"] = base_out

    if normal is not None:
        n = normal * 2.0 - 1.0
        nx, ny = n[..., 0].copy(), n[..., 1].copy()
        nz = np.sqrt(np.clip(1.0 - nx * nx - ny * ny, 0.02, 1.0))
        nx *= 1.16
        ny *= 1.16
        height = (p["mid"] * 0.55 + (p["low"] - 0.5) * 0.35
                  + (scr - 0.5) * 0.35)
        height = gaussian_filter(height, 1.3, mode="nearest")
        gy, gx = np.gradient(height)
        nx += -gx * 0.45
        ny += gy * 0.45
        out["normal"] = encode_normal(nx, ny, nz)

    if orm is not None:
        ao = orm[..., 0].copy()
        rough = orm[..., 1].copy()
        metal = orm[..., 2].copy()
        sat = np.clip(base.max(axis=-1) - base.min(axis=-1), 0.0, 1.0)
        rough = (rough + (p["mid"] - 0.5) * 0.04 + (p["low"] - 0.5) * 0.03
                 + (p["streak_v"] - 0.5) * 0.04 + sat * 0.07 - edge_light * 0.03)
        rough = np.clip(rough, 0.16, 1.0)
        metal = np.clip(metal * (0.97 + 0.06 * p["low"]) + edge_light * 0.03, 0.0, 1.0)
        ao = np.clip(ao * (0.97 + 0.03 * p["low"]) - crevice * 0.16, 0.22, 1.0)
        out["orm"] = np.stack([ao, rough, metal], axis=-1)

    if emissive is not None:
        out["emissive"] = enhance_emissive(emissive, s, seed)
    return out


def enhance_rock(paths, maps, seed):
    base = maps.get("basecolor")
    normal = maps.get("normal")
    orm = maps.get("orm")
    emissive = maps.get("emissive")
    if base is None:
        return maps
    h, w = base.shape[:2]
    if normal is not None and normal.shape[:2] != (h, w):
        normal = None
    if orm is not None and orm.shape[:2] != (h, w):
        orm = None
    if emissive is not None and emissive.shape[:2] != (h, w):
        emissive = None
    s = w / 1024.0
    p = roll_patterns(patterns(h, w), seed + 47)
    lum = luma(base)
    blur_l = gaussian_filter(lum, sigma=max(1.3, 3.2 * s), mode="nearest")
    lum2 = np.clip((lum - 0.5) * 1.10 + 0.5 + (lum - blur_l) * 0.70, 0.0, 1.0)
    ratio = np.clip(lum2 / np.maximum(lum, 0.03), 0.42, 1.9)
    col = base * ratio[..., None]
    l2 = luma(col)[..., None]
    col = l2 + (col - l2) * 1.25

    # mineral mottling and coarse shading
    col *= (0.80 + 0.40 * p["low"])[..., None]
    col *= (0.92 + 0.16 * p["mid"])[..., None]

    # ridged crack / vein network (low and mid bands stay compression-friendly)
    ridge1 = np.abs(p["mid"] * 2.0 - 1.0)
    ridge2 = np.abs(p["low"] * 2.0 - 1.0)
    cracks = np.clip(1.0 - ridge1 / 0.060, 0.0, 1.0) * 0.72
    cracks += np.clip(1.0 - ridge2 / 0.030, 0.0, 1.0) * 0.48
    cracks = np.clip(cracks, 0.0, 1.0)
    sat = np.clip(base.max(axis=-1) - base.min(axis=-1), 0.0, 1.0)
    weight = sat ** 2 + 1e-5
    accent = np.sum(base * weight[..., None], axis=(0, 1)) / float(weight.sum())
    if float(accent.max() - accent.min()) < 0.05:
        accent = np.clip(accent + np.array([0.10, 0.07, 0.04], dtype=np.float32), 0.0, 1.0)
    accent = np.clip(accent * 1.35 + 0.04, 0.0, 1.0)
    col *= (1.0 - cracks[..., None] * 0.38)
    col += accent[None, None, :] * cracks[..., None] * 0.42
    # fine bright mineral flecks
    fleck = smoothstep(0.74, 0.90, p["mid"]) * 0.10
    col += accent[None, None, :] * fleck[..., None]
    col = np.clip(col, 0.0, 1.0)

    out = dict(maps)
    out["basecolor"] = col

    if normal is not None:
        n = normal * 2.0 - 1.0
        nx, ny = n[..., 0].copy(), n[..., 1].copy()
        nz = np.sqrt(np.clip(1.0 - nx * nx - ny * ny, 0.02, 1.0))
        nx *= 1.20
        ny *= 1.20
        height = (p["mid"] * 0.75 + (p["low"] - 0.5) * 0.45 - cracks * 0.65)
        height = gaussian_filter(height, 1.1, mode="nearest")
        gy, gx = np.gradient(height)
        nx += -gx * 0.85
        ny += gy * 0.85
        out["normal"] = encode_normal(nx, ny, nz)

    if orm is not None:
        ao = orm[..., 0].copy()
        rough = orm[..., 1].copy()
        metal = orm[..., 2].copy()
        rough = (rough + (p["mid"] - 0.5) * 0.18 + (p["low"] - 0.5) * 0.10
                 - cracks * 0.12)
        rough = np.clip(rough, 0.28, 1.0)
        metal = np.clip(metal * (0.85 + 0.30 * p["low"]) + cracks * 0.18, 0.0, 1.0)
        ao = np.clip(ao * (0.86 + 0.14 * p["low"]) - cracks * 0.20, 0.20, 1.0)
        out["orm"] = np.stack([ao, rough, metal], axis=-1)

    name = os.path.basename(paths).lower()
    if emissive is not None:
        if float(emissive.max()) < 0.012 and ("crystalline" in name or "exotic" in name):
            glow = cracks * 0.65 + fleck * 1.4
            emissive = np.clip(accent[None, None, :] * glow[..., None] * 1.25, 0.0, 1.0)
        out["emissive"] = enhance_emissive(emissive, s, seed)
    return out


def load_rgb(path):
    if not os.path.exists(path):
        return None
    with Image.open(path) as im:
        return np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0


def save_png(path, arr, mode="RGB"):
    if arr is None:
        return
    if arr.dtype != np.uint8:
        arr = np.clip(arr * 255.0 + 0.5, 0.0, 255.0).astype(np.uint8)
    buf = io.BytesIO()
    Image.fromarray(arr, mode).save(buf, format="PNG", compress_level=6)
    data = buf.getvalue()
    with open(path, "wb") as fh:
        fh.write(data)


def read_glb(path):
    data = open(path, "rb").read()
    magic, version, length = struct.unpack("<III", data[:12])
    if magic != 0x46546C67:
        raise ValueError("not a GLB")
    pos = 12
    chunks = []
    while pos < length:
        clen, ctype = struct.unpack("<II", data[pos:pos + 8])
        chunks.append((ctype, data[pos + 8:pos + 8 + clen]))
        pos += 8 + clen
    json_chunk = next(c[1] for c in chunks if c[0] == 0x4E4F534A)
    bin_chunk = next((c[1] for c in chunks if c[0] == 0x004E4942), b"")
    return json.loads(json_chunk.decode("utf-8")), bin_chunk


def write_glb(path, gltf, bin_chunk):
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    pad = (4 - (len(json_bytes) % 4)) % 4
    json_bytes += b" " * pad
    bin_pad = (4 - (len(bin_chunk) % 4)) % 4
    bin_bytes = bin_chunk + b"\x00" * bin_pad
    total = 12 + 8 + len(json_bytes)
    if bin_bytes:
        total += 8 + len(bin_bytes)
    out = bytearray()
    out += struct.pack("<III", 0x46546C67, 2, total)
    out += struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    if bin_bytes:
        out += struct.pack("<II", len(bin_bytes), 0x004E4942) + bin_bytes
    with open(path, "wb") as fh:
        fh.write(out)


def process_model(glb_path, folder, stats):
    stem = os.path.splitext(os.path.basename(glb_path))[0]
    gltf, bin_chunk = read_glb(glb_path)
    images = gltf.get("images", [])
    maps = {}
    file_for_image = {}
    for img in images:
        image_name = str(img.get("name", ""))
        if not image_name:
            continue
        png_path = os.path.join(os.path.dirname(glb_path), f"{stem}_{image_name}.png")
        if not os.path.exists(png_path):
            continue
        file_for_image[img.get("bufferView")] = png_path
        for kind in ("basecolor", "normal", "orm", "emissive"):
            if image_name.endswith("_" + kind):
                maps[kind] = load_rgb(png_path)
    if not maps:
        return
    seed = zlib.crc32(f"{folder}/{stem}".encode("utf-8")) & 0x7FFFFFFF
    if folder == "asteroids":
        out = enhance_rock(glb_path, maps, seed)
    else:
        out = enhance_tech(glb_path, maps, seed)

    # Save updated extracted PNGs and collect new image bytes for embedding.
    new_image_bytes = {}
    for view_index, png_path in file_for_image.items():
        img = next((im for im in images if im.get("bufferView") == view_index), None)
        if img is None:
            continue
        image_name = str(img.get("name", ""))
        kind = next((k for k in ("basecolor", "normal", "orm", "emissive")
                     if image_name.endswith("_" + k)), None)
        if kind is None or kind not in out:
            continue
        arr = np.clip(out[kind] * 255.0 + 0.5, 0, 255).astype(np.uint8)
        img_out = Image.fromarray(arr, "RGB")
        buf = io.BytesIO()
        if kind == "basecolor":
            # Indexed PNG with an adaptive palette keeps the richer painted maps
            # compact and close to the original committed file sizes.
            img_out = img_out.quantize(colors=192, method=Image.Quantize.MEDIANCUT,
                                       dither=Image.Dither.NONE)
            img_out.save(buf, format="PNG", optimize=True)
        else:
            img_out.save(buf, format="PNG", compress_level=9)
        data = buf.getvalue()
        with open(png_path, "wb") as fh:
            fh.write(data)
        new_image_bytes[view_index] = data
        stats["images"] += 1

    # Rebuild binary buffer preserving all other bufferViews.
    views = gltf.get("bufferViews", [])
    offsets = []
    out_bin = bytearray()
    for i, view in enumerate(views):
        start = int(view.get("byteOffset", 0))
        length = int(view.get("byteLength", 0))
        raw = new_image_bytes.get(i, bin_chunk[start:start + length])
        while len(out_bin) % 4:
            out_bin.append(0)
        view["byteOffset"] = len(out_bin)
        view["byteLength"] = len(raw)
        out_bin.extend(raw)
    if gltf.get("buffers"):
        gltf["buffers"][0]["byteLength"] = len(out_bin)
    write_glb(glb_path, gltf, bytes(out_bin))
    stats["models"] += 1


def main():
    filters = [a.lower() for a in sys.argv[1:]]
    stats = {"models": 0, "images": 0}
    for folder in MODEL_DIRS:
        folder_path = os.path.join(ART, folder)
        if not os.path.isdir(folder_path):
            continue
        for name in sorted(os.listdir(folder_path)):
            if not name.endswith(".glb"):
                continue
            if name in ("ship_pack.glb", "faction_pack.glb"):
                continue
            glb_path = os.path.join(folder_path, name)
            key = f"{folder}/{name}".lower()
            if filters and not any(f in key for f in filters):
                continue
            process_model(glb_path, folder, stats)
            print("enhanced", folder + "/" + name, flush=True)
    print(f"done: {stats['models']} models, {stats['images']} textures")


if __name__ == "__main__":
    main()
