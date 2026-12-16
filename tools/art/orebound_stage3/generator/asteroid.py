"""Cube-sphere asteroid generator (6 face islands, no UV overlap) + object-space procedural PBR painting."""
import numpy as np
from lib import *

FACES = [((1, 0, 0), (0, 0, 1), (0, 1, 0)), ((-1, 0, 0), (0, 0, -1), (0, 1, 0)), ((0, 1, 0), (1, 0, 0), (0, 0, 1)),
         ((0, -1, 0), (1, 0, 0), (0, 0, -1)), ((0, 0, 1), (-1, 0, 0), (0, 1, 0)), ((0, 0, -1), (1, 0, 0), (0, 1, 0))]


def h3(ix, iy, iz, seed):
    h = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = h ^ (h >> 16)
    return (h & 0xFFFF) / 65535.0


def vn3(p, seed):
    i = np.floor(p).astype(np.int64)
    f = p - i
    u = f * f * (3 - 2 * f)
    def g(dx, dy, dz): return h3(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    x00 = g(0, 0, 0) * (1 - u[..., 0]) + g(1, 0, 0) * u[..., 0]
    x10 = g(0, 1, 0) * (1 - u[..., 0]) + g(1, 1, 0) * u[..., 0]
    x01 = g(0, 0, 1) * (1 - u[..., 0]) + g(1, 0, 1) * u[..., 0]
    x11 = g(0, 1, 1) * (1 - u[..., 0]) + g(1, 1, 1) * u[..., 0]
    y0 = x00 * (1 - u[..., 1]) + x10 * u[..., 1]
    y1 = x01 * (1 - u[..., 1]) + x11 * u[..., 1]
    return y0 * (1 - u[..., 2]) + y1 * u[..., 2]


def fbm3(p, octs, seed):
    s = tot = 0.0
    a = 1.0
    for o in range(octs):
        s = s + a * vn3(p * (2 ** o), seed + o * 17)
        tot += a
        a *= 0.5
    return s / tot


def make_craters(seed, k):
    rng = np.random.default_rng(seed)
    return nrm(rng.normal(size=(k, 3))), rng.uniform(0.14, 0.38, k), rng.uniform(0.09, 0.19, k)


def crater_field(d, C, rho, dep):
    out = np.zeros(d.shape[:-1])
    for c, r, dp in zip(C, rho, dep):
        ang = np.arccos(np.clip(d @ c, -1, 1))
        out += -dp * np.where(ang < r, 1 - (ang / r) ** 2, 0) + 0.35 * dp * np.exp(-((ang - r) / 0.06) ** 2)
    return out


def radius(d, cfg):
    r = 1 + cfg.get('lump', 0.30) * (fbm3(d * 1.3 + cfg['off'], 4, cfg['seed']) - 0.5) + cfg.get('detail', 0.05) * (fbm3(d * 6 + cfg['off'], 3, cfg['seed'] + 5) - 0.5)
    r = r + crater_field(d, *cfg['craters'])
    ft = cfg.get('facet', 0.0)
    if ft:
        r = r * (1 - ft) + np.round(r * 7) / 7 * ft
    return r


def face_dirs(f, a, b):
    n, u, v = (np.array(x, float) for x in FACES[f])
    p = n + np.tan(a * np.pi / 4)[..., None] * u + np.tan(b * np.pi / 4)[..., None] * v
    return nrm(p)


def build(cfg, n=20):
    isl = []
    g = np.linspace(-1, 1, n + 1)
    A, B = np.meshgrid(g, g, indexing='ij')
    for f in range(6):
        d = face_dirs(f, A, B)
        P = (d * radius(d, cfg)[..., None]) * np.array(cfg['scale']) * cfg['R']
        P = P.reshape(-1, 3)
        i, j = np.meshgrid(np.arange(n), np.arange(n), indexing='ij')
        a = (i * (n + 1) + j).ravel()
        b_, c, dd = a + 1, a + n + 1, a + n + 2
        T = np.concatenate([np.stack([a, c, b_], 1), np.stack([b_, c, dd], 1)])
        fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        if (fn * P[T].mean(1)).sum() < 0:
            T = T[:, [0, 2, 1]]
        UV = np.stack([np.repeat(np.linspace(0, 1, n + 1), n + 1), np.tile(np.linspace(0, 1, n + 1), n + 1)], 1)
        side = np.linalg.norm(P.reshape(n + 1, n + 1, 3)[1:, :] - P.reshape(n + 1, n + 1, 3)[:-1, :], axis=2).sum(0).mean()
        isl.append(Island(f'rock/f{f}', 'rock', P, T, UV, (side, side), (0, 0, 0, 0)))
    return isl


def paint(isl, cfg, layout):
    res, pad = layout.res, layout.pad
    base = np.full((res, res, 3), 0.2, np.float32)
    orm = np.stack([np.ones((res, res)), np.full((res, res), 0.85), np.zeros((res, res))], -1).astype(np.float32)
    emis = np.zeros((res, res, 3), np.float32)
    height = np.zeros((res, res), np.float32)
    s = cfg['seed']
    off = cfg['off']
    for f in range(6):
        ix, iy, iw, ih = layout.inner[f'rock/f{f}']
        x0, y0, x1, y1 = ix - pad, iy - pad, ix + iw + pad, iy + ih + pad
        a = ((np.arange(x0, x1) - ix + 0.5) / iw) * 2 - 1
        b = ((np.arange(y0, y1) - iy + 0.5) / ih) * 2 - 1
        A, B = np.meshgrid(a, b)  # rows=b, cols=a ; island UV: u along a? build() uses u=i (a index), v=j (b index)
        d = face_dirs(f, A, B)
        low = fbm3(d * 2.0 + off, 4, s + 31)
        mid = fbm3(d * 9.0 + off, 4, s + 41)
        hi = fbm3(d * 38.0 + off, 3, s + 51)
        cr = crater_field(d, *cfg['craters'])
        col = np.array(cfg['dark'], np.float32) * (1 - mid[..., None]) + np.array(cfg['light'], np.float32) * mid[..., None]
        rust = sstep(0.55, 0.70, low)[..., None]
        col = col * (1 - rust) + np.array(cfg['rust'], np.float32) * rust
        col *= (1 + (hi[..., None] - 0.5) * 0.35)
        col *= (1 - 0.25 * sstep(0.0, -0.08, cr)[..., None])
        fleck = sstep(cfg['fleck'], cfg['fleck'] + 0.03, hi * 0.7 + fbm3(d * 90.0 + off, 2, s + 61) * 0.3)
        col = col * (1 - fleck[..., None]) + np.array(cfg['metal'], np.float32) * fleck[..., None]
        rough = cfg.get('rough', 0.86) - 0.5 * fleck - 0.08 * mid
        e = cfg.get('emit')
        if e:
            if e['kind'] == 'vein':
                m = 1 - sstep(0.0, 0.035, np.abs(fbm3(d * e.get('freq', 5.0) + off, 3, s + 71) - 0.5))
            else:
                m = sstep(e.get('thr', 0.8), e.get('thr', 0.8) + 0.04, fbm3(d * 60.0 + off, 2, s + 81))
            emis_f = m[..., None] * np.array(e['color'], np.float32)
        else:
            emis_f = 0
        met = fleck * 0.95
        ao = 1 - 0.5 * sstep(0.0, -0.1, cr) - 0.15 * (1 - mid)
        h = 0.6 * mid + 0.35 * hi + 2.0 * cr
        sl = (slice(y0, y1), slice(x0, x1))
        base[sl], height[sl] = np.clip(col, 0, 1), h
        orm[sl] = np.stack([np.clip(ao, 0.2, 1), np.clip(rough, 0.05, 1), met], -1)
        emis[sl] = np.clip(emis_f, 0, 1) if not np.isscalar(emis_f) else 0
    return finish_maps(base, orm, emis, height, strength=7.0)
