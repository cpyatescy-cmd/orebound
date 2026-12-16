"""Generate procedural planet texture sets for Orebound.

Reads data/systems.json and writes equirectangular albedo / normal / roughness
maps plus a pre-lit 2D disc sprite for every planet into assets/art3d/planets.
All output is original procedural art (numpy + scipy + Pillow).
"""
from __future__ import annotations

import json
import math
import os
import re
import zlib

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
DATA = os.path.join(ROOT, "data", "systems.json")
OUT = os.path.join(ROOT, "assets", "art3d", "planets")
W, H = 1024, 512
DISC = 512


def slugify(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")


def planet_slug(system_id: str, name: str) -> str:
    return f"{slugify(system_id)}_{slugify(name)}"


def hex_rgb(value: str, fallback=(0.3, 0.4, 0.55)) -> np.ndarray:
    text = str(value or "").strip()
    if not text.startswith("#") or len(text) != 7:
        return np.array(fallback, dtype=np.float32)
    return np.array([int(text[i:i + 2], 16) / 255.0 for i in (1, 3, 5)], dtype=np.float32)


def smoothstep(a, b, x):
    t = np.clip((x - a) / np.maximum(1e-6, b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    ta = np.asarray(t, dtype=np.float32)
    if ta.ndim == 0:
        return a * (1.0 - ta) + b * ta
    return a * (1.0 - ta[..., None]) + b * ta[..., None]


def periodic_noise(w: int, h: int, rng: np.random.Generator, gw: int, gh: int) -> np.ndarray:
    grid = rng.random((max(2, gh), max(2, gw)), dtype=np.float32)
    ys = np.linspace(0.0, gh, h, endpoint=False)
    xs = np.linspace(0.0, gw, w, endpoint=False)
    y0 = np.floor(ys).astype(int) % gh
    y1 = (y0 + 1) % gh
    ty = ys - np.floor(ys)
    ty = ty * ty * (3.0 - 2.0 * ty)
    g_y = grid[y0] * (1.0 - ty[:, None]) + grid[y1] * ty[:, None]
    x0 = np.floor(xs).astype(int) % gw
    x1 = (x0 + 1) % gw
    tx = xs - np.floor(xs)
    tx = tx * tx * (3.0 - 2.0 * tx)
    return g_y[:, x0] * (1.0 - tx[None, :]) + g_y[:, x1] * tx[None, :]


def fbm(w: int, h: int, seed: int, octaves: int = 5, base_x: int = 4, persistence: float = 0.52) -> np.ndarray:
    rng = np.random.default_rng(seed)
    total = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    gx = base_x
    gy = max(2, base_x // 2)
    for _ in range(octaves):
        total += periodic_noise(w, h, rng, gx, gy) * amp
        norm += amp
        amp *= persistence
        gx *= 2
        gy *= 2
        if gx > w // 2:
            break
    return np.clip(total / max(norm, 1e-6), 0.0, 1.0)


def lat_grid() -> np.ndarray:
    return np.linspace(-math.pi * 0.5, math.pi * 0.5, H, dtype=np.float32)[:, None] * np.ones((1, W), dtype=np.float32)


def lon_grid() -> np.ndarray:
    return np.linspace(-math.pi, math.pi, W, endpoint=False, dtype=np.float32)[None, :] * np.ones((H, 1), dtype=np.float32)


def add_crater(height, albedo, lat, lon, radius, rng, strength=1.0):
    # Evaluate only in a local patch to keep generation fast.
    deg = max(3, int(math.degrees(radius) * 2.6))
    lat_deg = math.degrees(lat)
    lon_deg = math.degrees(lon)
    y0 = max(0, int((lat_deg - deg + 90.0) / 180.0 * H))
    y1 = min(H, int((lat_deg + deg + 90.0) / 180.0 * H) + 1)
    if y1 <= y0:
        return height, albedo
    x0 = int(((lon_deg - deg + 180.0) / 360.0) * W)
    x1 = int(((lon_deg + deg + 180.0) / 360.0) * W) + 1
    ys = (np.arange(y0, y1, dtype=np.float32) + 0.5) / H * 180.0 - 90.0
    xs = (np.arange(x0, x1, dtype=np.float32) + 0.5) / W * 360.0 - 180.0
    xs = (xs + 180.0) % 360.0 - 180.0
    lat_rad = math.radians(lat_deg)
    lon_rad = math.radians(lon_deg)
    yrad = np.radians(ys)[:, None]
    xrad = np.radians(xs)[None, :]
    cos_d = np.sin(yrad) * math.sin(lat_rad) + np.cos(yrad) * math.cos(lat_rad) * np.cos(xrad - lon_rad)
    ang = np.arccos(np.clip(cos_d, -1.0, 1.0))
    r = ang / max(radius, 1e-4)
    bowl = np.where(r < 1.0, (r * r - 1.0), 0.0)
    rim = np.exp(-((r - 1.0) / 0.18) ** 2) * 0.35
    prof = (bowl * 0.8 + rim) * strength
    ix = np.arange(x0, x1) % W
    sub_h = height[y0:y1, :].copy()
    sub_a = albedo[y0:y1, :].copy()
    sub_h[:, ix] = sub_h[:, ix] + prof.astype(np.float32)
    height[y0:y1, :] = sub_h
    rim_mask = np.exp(-((r - 0.86) / 0.14) ** 2) * strength
    dark = np.clip(1.0 - r * r, 0.0, 1.0) * strength
    factor = 1.0 + rim_mask * 0.18 - dark * 0.24
    sub_a[:, ix] = np.clip(sub_a[:, ix] * factor[..., None], 0.0, 1.0)
    albedo[y0:y1, :] = sub_a


def build_planet(system_id: str, planet: dict, index: int):
    name = str(planet.get("name", "Planet"))
    base = hex_rgb(planet.get("base", "#2c5478"))
    accent = hex_rgb(planet.get("accent", "#4f89b8"))
    seed = zlib.crc32(f"{system_id}:{index}:{name}".encode("utf-8")) & 0xFFFFFFFF
    rng = np.random.default_rng(seed)
    lat = lat_grid()
    lon = lon_grid()
    abs_lat = np.abs(lat)
    lname = name.lower()
    hue_like = base / max(float(base.max()), 1e-4)
    blue_dominant = base[2] > base[0] * 1.15 and base[2] > base[1] * 1.05
    red_dominant = base[0] > base[2] * 1.18
    green_dominant = base[1] > base[2] * 1.04 and base[1] > base[0] * 0.95

    height = fbm(W, H, seed + 1, 5, 3)
    detail = fbm(W, H, seed + 2, 5, 8)
    clouds = fbm(W, H, seed + 3, 4, 5)
    warp = fbm(W, H, seed + 4, 3, 2) - 0.5

    style = "terrestrial"
    radius_hint = float(planet.get("radius", 0) or 0)
    if "giant" in lname or radius_hint >= 480.0:
        style = "gas"
    elif "moon" in lname:
        style = "moon"
    elif "ice" in lname:
        style = "ice"
    elif blue_dominant:
        style = "ocean"
    elif red_dominant:
        style = "desert"
    elif green_dominant:
        style = "verdant"
    elif base[2] > base[1] * 1.08:
        style = "exotic"

    rough = np.full((H, W), 0.86, dtype=np.float32)
    color = np.empty((H, W, 3), dtype=np.float32)

    if style == "gas":
        # Bands dominated by latitude with turbulent warping and storm ovals.
        flow = fbm(W, H, seed + 11, 4, 4) - 0.5
        band_phase = lat * (9.5 + float(rng.random()) * 4.5) + flow * 6.0 + warp * 4.0
        band = 0.5 + 0.5 * np.sin(band_phase)
        band2 = 0.5 + 0.5 * np.sin(lat * 22.0 + flow * 9.0 + 1.7)
        band3 = 0.5 + 0.5 * np.sin(lat * 5.5 + warp * 4.0 + 0.4)
        swirl = 0.5 + 0.5 * np.sin(lat * 15.0 + np.sin(lon * 3.0 + flow * 5.0) * 1.4)
        tone = np.clip(0.10 + 0.32 * band + 0.25 * band2 + 0.17 * band3
                       + 0.11 * swirl + (detail - 0.5) * 0.30, 0.0, 1.0)
        tone = smoothstep(0.08, 0.92, tone)
        light = np.clip(accent * 1.22 + 0.14, 0.0, 1.0)
        mid = np.clip(base * 0.88 + accent * 0.10, 0.0, 1.0)
        dark = np.clip(base * 0.34, 0.0, 1.0)
        color[:] = mix(dark, mid, smoothstep(0.0, 0.52, tone))
        color[:] = mix(color, light, smoothstep(0.46, 1.0, tone) * 0.92)
        # fine zonal streaks
        streak = fbm(W, H, seed + 12, 4, 3) - 0.5
        color *= (1.0 + streak[..., None] * 0.16)
        # storms
        for s in range(int(2 + rng.integers(0, 3))):
            slat = rng.uniform(-0.55, 0.55)
            slon = rng.uniform(-math.pi, math.pi)
            sr = rng.uniform(0.10, 0.22)
            dlat = (lat - slat) / sr
            dlon = np.arctan2(np.sin(lon - slon), np.cos(lon - slon)) / (sr * 1.8)
            dist = dlat * dlat + dlon * dlon
            storm = np.exp(-dist * 2.2)
            storm_col = mix(accent * 1.25 + 0.12, np.array([0.96, 0.88, 0.72], dtype=np.float32), 0.35)
            storm_col = np.clip(storm_col, 0.0, 1.0)
            color[:] = mix(color, storm_col, storm * 0.62)
            height += storm * 0.25
        # polar bands slightly darker/cooler
        polar = smoothstep(1.15, 1.55, abs_lat)
        color[:] = mix(color, np.clip(base * 0.55 + accent * 0.15, 0.0, 1.0), polar * 0.5)
        height = height * 0.35 + band * 0.35 + band2 * 0.15
        rough[:] = 0.94
    elif style == "moon":
        rock_dark = np.clip(base * 0.55, 0.0, 1.0)
        rock_mid = np.clip(base * 0.95 + accent * 0.12, 0.0, 1.0)
        rock_light = np.clip(accent * 1.08 + 0.06, 0.0, 1.0)
        mott = np.clip(height * 0.65 + detail * 0.35, 0.0, 1.0)
        color[:] = mix(rock_dark, rock_mid, smoothstep(0.25, 0.58, mott))
        color[:] = mix(color, rock_light, smoothstep(0.62, 0.92, mott) * 0.72)
        # regolith grain
        grain = fbm(W, H, seed + 21, 3, 48) - 0.5
        color *= (1.0 + grain[..., None] * 0.16)
        # crater field
        height = height * 0.55 + detail * 0.25
        for _ in range(int(95 + rng.integers(0, 40))):
            clat = math.asin(rng.uniform(-1.0, 1.0))
            clon = rng.uniform(-math.pi, math.pi)
            cr = rng.uniform(0.018, 0.11)
            if rng.random() < 0.10:
                cr *= rng.uniform(1.4, 2.2)
            add_crater(height, color, clat, clon, cr, rng, rng.uniform(0.6, 1.3))
        # polar frost hints on some moons
        if rng.random() < 0.45:
            frost = smoothstep(1.28, 1.55, abs_lat) * (0.35 + 0.35 * detail)
            color[:] = mix(color, np.array([0.82, 0.88, 0.95], dtype=np.float32), frost * 0.55)
            rough[:] = 0.72 + frost * -0.22
        else:
            rough[:] = 0.92
    elif style == "ice":
        ice_light = np.clip(np.array([0.83, 0.91, 0.97], dtype=np.float32), 0.0, 1.0)
        ice_mid = np.clip(base * 0.9 + accent * 0.35, 0.0, 1.0)
        ice_deep = np.clip(base * 0.55, 0.0, 1.0)
        mott = np.clip(height * 0.55 + detail * 0.45, 0.0, 1.0)
        color[:] = mix(ice_deep, ice_mid, smoothstep(0.22, 0.62, mott))
        color[:] = mix(color, ice_light, smoothstep(0.55, 0.92, mott) * 0.8)
        # fractured crack networks
        ridge_a = np.abs(fbm(W, H, seed + 31, 4, 5) - 0.5) * 2.0
        ridge_b = np.abs(fbm(W, H, seed + 32, 4, 9) - 0.5) * 2.0
        cracks = np.clip(1.0 - smoothstep(0.03, 0.11, ridge_a), 0.0, 1.0)
        cracks2 = np.clip(1.0 - smoothstep(0.02, 0.07, ridge_b), 0.0, 1.0)
        crack = np.clip(cracks * 0.7 + cracks2 * 0.55, 0.0, 1.0)
        color[:] = mix(color, np.clip(accent * 0.55, 0.0, 1.0), crack * 0.55)
        color[:] = mix(color, np.array([0.95, 0.98, 1.0], dtype=np.float32), smoothstep(1.2, 1.55, abs_lat) * 0.45)
        height = height * 0.55 + detail * 0.25 - crack * 0.22
        rough[:] = np.clip(0.4 + detail * 0.28 + crack * 0.25, 0.2, 0.95)
    elif style in ("ocean", "verdant", "desert", "exotic"):
        # Terrestrial style with continents, seas, cloud systems and polar caps.
        terrain = np.clip(height * 0.72 + detail * 0.28 + warp * 0.08, 0.0, 1.0)
        if style == "ocean":
            sea_level = 0.47
            deep = np.clip(base * 0.38, 0.0, 1.0)
            shelf = np.clip(base * 0.78 + accent * 0.28, 0.0, 1.0)
            land_low = np.clip(accent * 0.75 + np.array([0.16, 0.24, 0.12], dtype=np.float32), 0.0, 1.0)
            land_high = np.clip(accent * 1.05 + np.array([0.20, 0.17, 0.12], dtype=np.float32), 0.0, 1.0)
        elif style == "verdant":
            sea_level = 0.42
            deep = np.clip(base * 0.40, 0.0, 1.0)
            shelf = np.clip(base * 0.72 + accent * 0.25, 0.0, 1.0)
            land_low = np.clip(base * 0.55 + accent * 0.45 + np.array([0.04, 0.12, 0.04], dtype=np.float32), 0.0, 1.0)
            land_high = np.clip(accent * 0.92 + np.array([0.24, 0.20, 0.12], dtype=np.float32), 0.0, 1.0)
        elif style == "desert":
            sea_level = 0.31
            deep = np.clip(base * 0.42, 0.0, 1.0)
            shelf = np.clip(base * 0.75 + accent * 0.20, 0.0, 1.0)
            land_low = np.clip(base * 0.95 + accent * 0.30, 0.0, 1.0)
            land_high = np.clip(accent * 1.08 + np.array([0.12, 0.08, 0.04], dtype=np.float32), 0.0, 1.0)
        else:
            sea_level = 0.44
            deep = np.clip(base * 0.45, 0.0, 1.0)
            shelf = np.clip(base * 0.85 + accent * 0.30, 0.0, 1.0)
            land_low = np.clip(base * 0.55 + accent * 0.55, 0.0, 1.0)
            land_high = np.clip(accent * 1.12 + np.array([0.12, 0.08, 0.16], dtype=np.float32), 0.0, 1.0)
        sea = smoothstep(sea_level - 0.06, sea_level + 0.02, terrain)
        shallow = smoothstep(sea_level - 0.10, sea_level, terrain) * (1.0 - sea)
        color[:] = mix(deep, shelf, (1.0 - sea) * 0.8)
        color[:] = mix(color, shelf, shallow * 0.6)
        land_t = smoothstep(sea_level, sea_level + 0.30, terrain)
        land_col = mix(land_low, land_high, land_t)
        # add detail mottling on land
        mott = 0.86 + 0.30 * detail
        land_col *= mott[..., None]
        color[:] = mix(color, np.clip(land_col, 0.0, 1.0), sea)
        # shallow coast foam
        coast = np.exp(-((terrain - sea_level) / 0.012) ** 2) * 0.22
        color[:] = mix(color, np.array([0.78, 0.90, 0.94], dtype=np.float32), coast)
        # polar caps
        cap_noise = (fbm(W, H, seed + 41, 4, 6) - 0.5) * 0.30
        cap = smoothstep(1.16, 1.38, abs_lat + cap_noise)
        cap_col = np.clip(np.array([0.88, 0.94, 0.99], dtype=np.float32), 0.0, 1.0)
        if style == "desert":
            cap *= 0.65
        color[:] = mix(color, cap_col, cap * 0.88)
        # cloud systems
        cloud_field = fbm(W, H, seed + 51, 5, 5)
        cloud_warp = fbm(W, H, seed + 52, 3, 3) - 0.5
        band_boost = 0.6 + 0.4 * np.cos(lat * 5.0)
        cloud_mask = smoothstep(0.55, 0.76, cloud_field + cloud_warp * 0.30) * band_boost
        cloud_mask *= (1.0 - cap * 0.6)
        cloud_col = np.array([0.94, 0.96, 0.99], dtype=np.float32)
        color[:] = mix(color, cloud_col, np.clip(cloud_mask * 0.66, 0.0, 0.66))
        # roughness: oceans smoother, land rougher, clouds soft, ice semi-gloss
        rough[:] = np.where(sea > 0.5, 0.34 + 0.20 * detail, 0.84 + 0.12 * detail)
        rough[:] = rough + cloud_mask * 0.10
        rough[:] = rough * (1.0 - cap * 0.35) + 0.42 * cap * 0.35
        height = terrain * 0.75 + cloud_mask * 0.10
    else:
        color[:] = base

    albedo = np.clip(color, 0.0, 1.0)
    # gentle unsharp so maps stay crisp under mipmapping
    blur = np.stack([gaussian_filter(albedo[..., i], 2.2) for i in range(3)], axis=-1)
    albedo = np.clip(albedo + (albedo - blur) * 0.28, 0.0, 1.0)

    # ---- normal map from height field (OpenGL +Y)
    height = gaussian_filter(height.astype(np.float32), 0.8)
    dh_dy, dh_dx = np.gradient(height)
    nx = -dh_dx * 110.0
    ny = dh_dy * 110.0
    nz = np.ones_like(nx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.stack([nx / length, ny / length, nz / length], axis=-1)
    normal_rgb = np.clip(normal * 0.5 + 0.5, 0.0, 1.0)

    return albedo, normal_rgb, np.clip(rough, 0.05, 1.0)


def make_disc(albedo: np.ndarray, accent: np.ndarray, seed: int) -> np.ndarray:
    """Pre-lit 2D planet disc sampled from the equirect albedo."""
    size = DISC
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    x = (xx + 0.5) / size * 2.0 - 1.0
    y = (yy + 0.5) / size * 2.0 - 1.0
    r2 = x * x + y * y
    inside = r2 <= 1.0
    z = np.sqrt(np.clip(1.0 - r2, 0.0, 1.0))
    # rotate the planet a little for variety
    rng = np.random.default_rng(seed + 999)
    tilt = rng.uniform(-0.45, 0.45)
    yaw = rng.uniform(-math.pi, math.pi)
    cy, sy = math.cos(tilt), math.sin(tilt)
    yr = y * cy - z * sy
    zr = y * sy + z * cy
    cx, sx = math.cos(yaw), math.sin(yaw)
    xr = x * cx - zr * sx
    zr = x * sx + zr * cx
    lat = np.arcsin(np.clip(yr, -1.0, 1.0))
    lon = np.arctan2(xr, zr)
    v = np.clip(((lat + math.pi * 0.5) / math.pi * (H - 1)), 0, H - 1).astype(np.int32)
    u = ((lon + math.pi) / (2.0 * math.pi) * W).astype(np.int32) % W
    col = albedo[v, u]
    # directional light from upper-left + limb darkening + ambient
    lx, ly, lz = -0.56, -0.48, 0.67
    diff = np.clip(x * lx + y * ly + z * lz, 0.0, 1.0)
    shade = 0.26 + 0.92 * diff
    limb = 0.55 + 0.45 * np.power(np.clip(z, 0.0, 1.0), 0.35)
    lit = col * (shade * limb)[..., None]
    # slightly tinted ambient on the dark side so the sphere reads against space
    lit += np.array([0.02, 0.035, 0.06], dtype=np.float32) * (1.0 - diff)[..., None]
    # subtle atmospheric rim
    rim = np.power(np.clip(1.0 - z, 0.0, 1.0), 3.2) * 0.55
    rim_col = np.clip(accent * 1.15 + 0.12, 0.0, 1.0)
    lit = lit * (1.0 - rim[..., None] * 0.5) + rim_col * rim[..., None] * 0.62
    rgba = np.zeros((size, size, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(lit, 0.0, 1.0)
    # soft anti-aliased edge
    edge = np.clip((1.0 - np.sqrt(r2)) * size * 0.5 + 0.5, 0.0, 1.0)
    rgba[..., 3] = edge * inside
    return (rgba * 255.0 + 0.5).astype(np.uint8)


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(DATA, "r", encoding="utf-8") as fh:
        raw = json.load(fh)
    systems = raw.get("systems", raw)
    generated = []
    for system_id, system in systems.items():
        if not isinstance(system, dict):
            continue
        planets = system.get("planets", [])
        if not planets and system.get("planet"):
            planets = [system["planet"]]
        for index, planet in enumerate(planets):
            name = str(planet.get("name", f"Planet {index + 1}"))
            slug = planet_slug(str(system_id), name)
            albedo, normal, rough = build_planet(str(system_id), planet, index)
            Image.fromarray((albedo * 255.0 + 0.5).astype(np.uint8), "RGB").save(
                os.path.join(OUT, f"{slug}_albedo.png"), optimize=True)
            Image.fromarray((normal * 255.0 + 0.5).astype(np.uint8), "RGB").save(
                os.path.join(OUT, f"{slug}_normal.png"), optimize=True)
            rough_rgb = np.repeat((rough * 255.0 + 0.5).astype(np.uint8)[..., None], 3, axis=2)
            Image.fromarray(rough_rgb, "RGB").save(
                os.path.join(OUT, f"{slug}_rough.png"), optimize=True)
            disc = make_disc(albedo, hex_rgb(planet.get("accent", "#4f89b8")),
                             zlib.crc32(slug.encode("utf-8")))
            Image.fromarray(disc, "RGBA").save(
                os.path.join(OUT, f"{slug}_disc.png"), optimize=True)
            generated.append({
                "system": str(system_id),
                "planet": name,
                "slug": slug,
                "size": [W, H],
                "disc": DISC,
            })
            print("planet", slug)
    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as fh:
        json.dump({"texture_size": [W, H], "disc_size": DISC, "planets": generated}, fh, indent=1)
    print(f"generated {len(generated)} planets")


if __name__ == "__main__":
    main()
