"""Orebound procedural asset library: geometry islands, UV atlas packing, PBR painting, GLB writer.
Conventions: 1 unit = 1 m, +X forward, +Y up, +Z right, right-handed."""
import math, json, struct
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import zoom, gaussian_filter


def nrm(v):
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-12)


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a + 1e-12), 0, 1)
    return t * t * (3 - 2 * t)


# ----------------------------------------------------------------------------- geometry
class Island:
    """One UV island: its own vertices, triangles, normalized UVs, physical size (m) for texel density."""

    def __init__(s, key, zone, P, T, UV, size, wear=(1, 1, 1, 1), wear_u=(), paint=None):
        s.key, s.zone = key, zone
        s.P = np.asarray(P, float)
        s.T = np.asarray(T, np.int64)
        s.UV = np.asarray(UV, float)
        s.size = (max(float(size[0]), 0.02), max(float(size[1]), 0.02))
        s.wear, s.wear_u, s.paint = wear, wear_u, paint or {}

    @property
    def part(s):
        return s.key.split('/')[0]

    def normals(s):
        P, T = s.P, s.T
        fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        k = np.round(P / 1e-4).astype(np.int64)
        _, inv = np.unique(k, axis=0, return_inverse=True)
        inv = inv.ravel()
        acc = np.zeros((inv.max() + 1, 3))
        for c in range(3):
            np.add.at(acc, inv[T[:, c]], fn)
        out = nrm(acc[inv])
        bad = np.linalg.norm(out, axis=1) < 0.5
        out[bad] = (0, 1, 0)
        return out

    def transformed(s, M=None, t=(0, 0, 0)):
        P = s.P if M is None else s.P @ np.asarray(M).T
        return Island(s.key, s.zone, P + np.asarray(t), s.T.copy(), s.UV.copy(), s.size, s.wear, s.wear_u, s.paint)


def rotmat(axis, deg):
    a = math.radians(deg)
    c, s_ = math.cos(a), math.sin(a)
    if axis == 'x':
        return np.array([[1, 0, 0], [0, c, -s_], [0, s_, c]])
    if axis == 'y':
        return np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]])
    return np.array([[c, -s_, 0], [s_, c, 0], [0, 0, 1]])


def quad(key, zone, pts, center, wear=(1, 1, 1, 1), paint=None):
    p = np.array(pts, float)
    T = np.array([[0, 1, 2], [0, 2, 3]])
    n = np.cross(p[1] - p[0], p[2] - p[0])
    if np.dot(n, p.mean(0) - np.asarray(center)) < 0:
        T = T[:, [0, 2, 1]]
    size = (np.linalg.norm(p[1] - p[0]), np.linalg.norm(p[3] - p[0]))
    return Island(key, zone, p, T, [[0, 0], [1, 0], [1, 1], [0, 1]], size, wear, paint=paint)


def frustum(key, zone, x0, x1, r0, r1, c0=(0, 0), c1=(0, 0), paint=None, wear=(1, 1, 1, 1)):
    """Rectangular frustum along X. r=(half_y, half_z), c=(y_center, z_center)."""
    def ring(x, r, c):
        hy, hz = r
        cy, cz = c
        return np.array([[x, cy - hy, cz - hz], [x, cy - hy, cz + hz], [x, cy + hy, cz + hz], [x, cy + hy, cz - hz]])
    A, B = ring(x0, r0, c0), ring(x1, r1, c1)
    ctr = (A.mean(0) + B.mean(0)) / 2
    F = {'bot': [A[0], A[1], B[1], B[0]], 'top': [A[3], B[3], B[2], A[2]],
         'zp': [A[1], A[2], B[2], B[1]], 'zm': [A[0], B[0], B[3], A[3]],
         'c0': [A[0], A[3], A[2], A[1]], 'c1': [B[0], B[1], B[2], B[3]]}
    return [quad(f'{key}_{n}', zone, p, ctr, wear, paint) for n, p in F.items()]


def box(key, zone, c, size, paint=None):
    cx, cy, cz = c
    lx, ly, lz = size
    return frustum(key, zone, cx - lx / 2, cx + lx / 2, (ly / 2, lz / 2), (ly / 2, lz / 2), (cy, cz), (cy, cz), paint)


def loft(key, zone, secs, N=32, rings=16, caps=(True, True), wear=(0, 0, 1, 1), wear_u=(), paint=None):
    """Superellipse loft along +X. secs rows: x, half_y, half_z, y_center, z_center, exponent n."""
    S = np.array(sorted(secs, key=lambda r: r[0]), float)
    xr = np.linspace(S[0, 0], S[-1, 0], rings)
    f = lambda c: PchipInterpolator(S[:, 0], S[:, c])(xr)
    hy, hz, yc, zc, n = [f(c) for c in (1, 2, 3, 4, 5)]
    n = np.clip(n, 2.0, 12.0)
    th = np.linspace(0, 2 * np.pi, N + 1)
    s_, c_ = np.sin(th), np.cos(th)
    e = (2.0 / n)[:, None]
    Y = yc[:, None] + hy[:, None] * (np.sign(s_)[None, :] * np.abs(s_)[None, :] ** e)
    Z = zc[:, None] + hz[:, None] * (np.sign(c_)[None, :] * np.abs(c_)[None, :] ** e)
    Y[:, -1], Z[:, -1] = Y[:, 0], Z[:, 0]
    X = np.repeat(xr[:, None], N + 1, axis=1)
    R, W = rings, N + 1
    Pg = np.stack([X, Y, Z], -1)
    P = Pg.reshape(-1, 3)
    i = np.arange(R - 1)[:, None]
    j = np.arange(N)[None, :]
    a = (i * W + j).ravel()
    b, cc = a + 1, a + W
    d = cc + 1
    T = np.concatenate([np.stack([a, cc, b], 1), np.stack([b, cc, d], 1)])
    UV = np.stack([np.tile(np.linspace(0, 1, W), R), np.repeat(np.linspace(0, 1, R), W)], 1)
    ctr = np.repeat(np.stack([xr, yc, zc], 1), W, axis=0)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    if (fn * (P[T].mean(1) - ctr[T[:, 0]])).sum() < 0:
        T = T[:, [0, 2, 1]]
    per = np.linalg.norm(np.diff(Pg, axis=1), axis=2).sum(1).mean()
    out = [Island(f'{key}', zone, P, T, UV, (per, xr[-1] - xr[0]), wear, wear_u, paint)]
    for k, e_idx in enumerate((0, R - 1)):
        if not caps[k]:
            continue
        ring = Pg[e_idx, :N]
        cen = np.array([xr[e_idx], yc[e_idx], zc[e_idx]])
        V = np.vstack([cen, ring])
        Tc = np.array([[0, q + 1, (q + 1) % N + 1] for q in range(N)])
        nn = np.cross(V[Tc[:, 1]] - V[Tc[:, 0]], V[Tc[:, 2]] - V[Tc[:, 0]]).sum(0)
        target = -1.0 if k == 0 else 1.0
        if nn[0] * target < 0:
            Tc = Tc[:, [0, 2, 1]]
        zz, yy = V[:, 2], V[:, 1]
        w_, h_ = max(np.ptp(zz), 0.02), max(np.ptp(yy), 0.02)
        uv = np.stack([(zz - zz.min()) / w_, (yy - yy.min()) / h_], 1)
        out.append(Island(f'{key}_c{k}', zone, V, Tc, uv, (w_, h_), (1, 1, 1, 1), (), paint))
    return out


def tube(key, zone, x0, x1, radii, c=(0, 0), N=24, rings=8, caps=(True, True), **kw):
    """Round tube along X; radii = list of (x, r)."""
    secs = [(x, r, r, c[0], c[1], 2.0) for x, r in radii]
    return loft(key, zone, secs, N, rings, caps, **kw)


def torus(key, zone, R, r, center=(0, 0, 0), N=40, M=10, paint=None):
    u = np.linspace(0, 2 * np.pi, N + 1)
    v = np.linspace(0, 2 * np.pi, M + 1)
    U, V = np.meshgrid(u, v, indexing='ij')
    rr = R + r * np.cos(V)
    X, Y, Z = rr * np.cos(U), r * np.sin(V), rr * np.sin(U)
    X[-1], Y[-1], Z[-1] = X[0], Y[0], Z[0]
    X[:, -1], Y[:, -1], Z[:, -1] = X[:, 0], Y[:, 0], Z[:, 0]
    P = np.stack([X, Y, Z], -1).reshape(-1, 3)
    W = M + 1
    i, j = np.meshgrid(np.arange(N), np.arange(M), indexing='ij')
    a = (i * W + j).ravel()
    b, c, d = a + 1, a + W, a + W + 1
    T = np.concatenate([np.stack([a, c, b], 1), np.stack([b, c, d], 1)])
    UVv = np.stack([np.repeat(np.linspace(0, 1, N + 1), W), np.tile(np.linspace(0, 1, W), N + 1)], 1)
    tc = np.stack([R * np.cos(U), 0 * U, R * np.sin(U)], -1).reshape(-1, 3)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    if (fn * (P[T].mean(1) - tc[T[:, 0]])).sum() < 0:
        T = T[:, [0, 2, 1]]
    return [Island(key, zone, P + np.asarray(center), T, UVv, (2 * np.pi * R, 2 * np.pi * r), (0, 0, 0, 0), (), paint)]


# ----------------------------------------------------------------------------- UV atlas packing
class Layout:
    def __init__(s, sizes, res, pad=4, fill=0.92):
        s.res, s.pad = res, pad
        lo, hi, best = 0.001, 3000.0, None
        for _ in range(60):
            D = math.sqrt(lo * hi)
            r = s._try(sizes, D)
            if r is None:
                hi = D
            else:
                lo, best = D, r
        s.D = lo
        s.rects = best
        s.inner = {k: (x + pad, y + pad, w - 2 * pad, h - 2 * pad) for k, (x, y, w, h) in best.items()}

    def _try(s, sizes, D):
        pad, res = s.pad, s.res
        items = sorted(((k, int(math.ceil(w * D)) + 2 * pad, int(math.ceil(h * D)) + 2 * pad) for k, (w, h) in sizes.items()),
                       key=lambda t: -t[2])
        x = y = rowh = 0
        out = {}
        for k, pw, ph in items:
            if pw > res or ph > res:
                return None
            if x + pw > res:
                x, y, rowh = 0, y + rowh, 0
            if y + ph > res:
                return None
            out[k] = (x, y, pw, ph)
            x += pw
            rowh = max(rowh, ph)
        return out


def build_mesh(islands, layout):
    P, N, UV, T, off = [], [], [], [], 0
    res = layout.res
    for isl in islands:
        x, y, w, h = layout.inner[isl.key]
        uv = np.stack([(x + isl.UV[:, 0] * w) / res, (y + isl.UV[:, 1] * h) / res], 1)
        P.append(isl.P)
        N.append(isl.normals())
        UV.append(uv)
        T.append(isl.T + off)
        off += len(isl.P)
    return dict(P=np.vstack(P), N=np.vstack(N), UV=np.vstack(UV), T=np.vstack(T))


def center_islands(islands):
    allp = np.vstack([i.P for i in islands])
    c = (allp.min(0) + allp.max(0)) / 2
    return [i.transformed(None, -c) for i in islands], c


# ----------------------------------------------------------------------------- texture painting
def fbm2(res, octs, seed, base=4):
    rng = np.random.default_rng(seed)
    out = np.zeros((res, res), np.float32)
    amp = tot = 1.0
    tot = 0.0
    amp = 1.0
    for o in range(octs):
        g = base * 2 ** o
        if g > res:
            break
        r = rng.random((g, g)).astype(np.float32)
        z = zoom(r, res / g, order=3 if g * 8 < res else 1, mode='nearest')[:res, :res]
        out += amp * z
        tot += amp
        amp *= 0.55
    out /= tot
    return ((out - out.min()) / (np.ptp(out) + 1e-9)).astype(np.float32)


def make_noise(res, seed=1):
    rng = np.random.default_rng(seed + 99)
    st = gaussian_filter(rng.random((res, res)).astype(np.float32), sigma=(30, 1.2))
    st = (st - st.min()) / (np.ptp(st) + 1e-9)
    return dict(low=fbm2(res, 5, seed, 3), hi=fbm2(res, 8, seed + 1, 16), streak=st)


def hash2(a, b, seed=0):
    h = (a.astype(np.int64) * 374761393 + b.astype(np.int64) * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h & 0xFFFF) / 65535.0


def paint_atlas(islands, layout, pal, noise, seed=1, detail=False):
    """Paint base color (sRGB), ORM, emissive and height for every island. Returns uint8 maps."""
    res = layout.res
    pad = layout.pad
    base = np.full((res, res, 3), 0.5, np.float32)
    orm = np.stack([np.ones((res, res)), np.full((res, res), 0.6), np.zeros((res, res))], -1).astype(np.float32)
    emis = np.zeros((res, res, 3), np.float32)
    height = np.zeros((res, res), np.float32)
    rng = np.random.default_rng(seed)
    ds = max(1.0, 24 / (1.7 * layout.D)) if detail else 1.0
    lw = max(1.0, 1.5 / (layout.D * 0.022)) if detail else 1.0
    ZR = {'hull': (0.52, 0.05), 'dark': (0.42, 0.85), 'engine': (0.55, 0.7), 'accent': (0.45, 0.05),
          'trim': (0.4, 0.6), 'glass': (0.06, 0.0), 'glow': (0.5, 0.0), 'hazard': (0.5, 0.05), 'rock': (0.8, 0.0)}
    for isl in islands:
        ix, iy, iw, ih = layout.inner[isl.key]
        x0, y0, x1, y1 = ix - pad, iy - pad, ix + iw + pad, iy + ih + pad
        sw, sh = isl.size
        U = (((np.arange(x0, x1) - ix + 0.5) / iw) * sw)[None, :]
        V = (((np.arange(y0, y1) - iy + 0.5) / ih) * sh)[:, None]
        sl = (slice(y0, y1), slice(x0, x1))
        lo, hi, st = noise['low'][sl], noise['hi'][sl], noise['streak'][sl]
        zone = isl.zone
        col = np.array(pal[zone], np.float32)
        B = np.broadcast_to(col, lo.shape + (3,)).copy()
        rough0, met0 = ZR[zone]
        rough = np.full(lo.shape, rough0, np.float32)
        met = np.full(lo.shape, met0, np.float32)
        ao = np.ones(lo.shape, np.float32)
        h = np.zeros(lo.shape, np.float32)
        em = np.zeros(lo.shape + (3,), np.float32)
        paneled = zone in ('hull', 'dark', 'engine', 'accent', 'trim', 'hazard')
        if paneled:
            pw, ph = rng.uniform(1.1, 2.3) * ds, rng.uniform(1.1, 2.3) * ds
            ou, ov = rng.uniform(0, pw), rng.uniform(0, ph)
            cu, cv = np.floor((U + ou) / pw), np.floor((V + ov) / ph)
            tint = (hash2(cu + 0 * V, cv + 0 * U, seed) - 0.5) * 0.07
            B *= (1 + tint[..., None])
            du = np.abs(((U + ou) % pw) - 0.5 * pw)
            du = 0.5 * pw - du
            dv = np.abs(((V + ov) % ph) - 0.5 * ph)
            dv = 0.5 * ph - dv
            dline = np.minimum(du, dv)
            groove = 1 - sstep(0.008 * lw, 0.022 * lw, dline)
            h -= 0.6 * groove
            ao -= 0.55 * (1 - sstep(0.01 * lw, 0.12 * lw, dline))
            riv = ((np.abs(dline - 0.05 * lw) < 0.011 * lw) & (((np.where(du < dv, V, U) + 0.0) % (0.13 * ds)) < 0.024 * lw)).astype(np.float32)
            h += 0.35 * riv
            B *= (1 - 0.35 * groove[..., None])
        # patches (Freeholder repairs)
        if zone == 'hull' and pal.get('patches'):
            gu, gv = np.floor(U / (1.3 * ds)), np.floor(V / (1.0 * ds))
            pr = hash2(gu + 0 * V, gv + 0 * U, seed + 7)
            sel = pr < pal.get('patch_prob', 0.0)
            pc = np.array(pal['patches'], np.float32)
            idx = (hash2(gu + 0 * V, gv + 0 * U, seed + 13) * len(pc)).astype(int) % len(pc)
            B = np.where(sel[..., None], pc[idx] * (1 + (lo[..., None] - 0.5) * 0.3), B)
            pe = np.minimum(np.minimum(U % (1.3 * ds), 1.3 * ds - U % (1.3 * ds)), np.minimum(V % (1.0 * ds), 1.0 * ds - V % (1.0 * ds)))
            ps = sel & (pe < 0.03 * lw)
            h += np.where(ps, 0.5, 0).astype(np.float32)
            B = np.where(ps[..., None], B * 0.6, B)
        # painted bands / hazard
        for band in isl.paint.get('bands', []):
            axis, a_, b_, ck = band
            coord = (V / sh) if axis == 'v' else (U / sw)
            m = (sstep(a_ - 0.002, a_ + 0.002, coord) * (1 - sstep(b_ - 0.002, b_ + 0.002, coord)))[..., None]
            B = B * (1 - m) + np.array(pal[ck], np.float32) * m
            if ck == 'accent':
                met = met * (1 - m[..., 0])
        for hz in isl.paint.get('hazard', []):
            axis, a_, b_ = hz
            coord = (V / sh) if axis == 'v' else (U / sw)
            inb = (coord > a_) & (coord < b_)
            stripe = (((U + V) / (0.22 * ds)) % 1.0) < 0.5
            hc = np.where(stripe[..., None], np.array(pal['hazard_a'], np.float32), np.array(pal['hazard_b'], np.float32))
            B = np.where(inb[..., None], hc, B)
        # edge wear
        d = np.full(lo.shape, 99.0, np.float32)
        wl, wr, wb, wt = isl.wear
        if wl: d = np.minimum(d, U + 0 * V)
        if wr: d = np.minimum(d, sw - U + 0 * V)
        if wb: d = np.minimum(d, V + 0 * U)
        if wt: d = np.minimum(d, sh - V + 0 * U)
        for u0 in isl.wear_u:
            d = np.minimum(d, np.abs(U / sw - u0) * sw + 0 * V)
        if zone in ('hull', 'accent', 'trim', 'dark', 'engine', 'hazard'):
            brk = sstep(0.38, 0.62, hi * 0.7 + lo * 0.3)
            ew = (1 - sstep(0.015 * lw, 0.11 * lw, d)) * brk
            wide = (1 - sstep(0.05 * lw, 0.5 * lw, d)) * (0.4 + 0.6 * st)
            B = B * (1 - 0.28 * wide[..., None])
            wm = np.array(pal['wear_metal'], np.float32)
            B = B * (1 - ew[..., None]) + wm * ew[..., None]
            met = met * (1 - ew) + 0.95 * ew
            rough = rough * (1 - ew) + 0.42 * ew
            h -= 0.25 * ew
            sc = sstep(0.80, 0.86, hi)
            B = B * (1 - 0.35 * sc[..., None]) + wm * 0.35 * sc[..., None] * 0.6
            h -= 0.2 * sc
            streak = sstep(0.45, 0.9, st) * sstep(0.35, 0.8, lo)
            B *= (1 - pal.get('grime', 0.22) * streak[..., None])
            rough += 0.15 * streak + 0.1 * (lo - 0.5)
            ao -= 0.15 * wide
        if zone == 'engine':
            heat = np.clip(1 - np.abs(V / sh - 0.9) * 4, 0, 1)
            B *= (1 - 0.3 * heat[..., None])
            B[..., 0] += 0.05 * heat
        if zone == 'glass':
            B *= (0.85 + 0.3 * lo[..., None])
            rough = 0.06 + 0.1 * sstep(0.6, 0.9, hi)
        if zone == 'glow':
            gl = np.array(pal['glow'], np.float32)
            em = gl * (0.85 + 0.15 * lo[..., None])
            B = B * 0 + gl * 0.15
        if zone == 'rock':
            pass
        for gb in isl.paint.get('glowbands', []):
            axis, a_, b_ = gb
            coord = (V / sh) if axis == 'v' else (U / sw)
            m = (sstep(a_ - 0.002, a_ + 0.002, coord) * (1 - sstep(b_ - 0.002, b_ + 0.002, coord)))
            em = em + m[..., None] * np.array(pal['glow'], np.float32)
        h += 0.05 * (hi - 0.5)
        base[sl] = np.clip(B, 0, 1)
        orm[sl] = np.stack([np.clip(ao, 0.2, 1), np.clip(rough, 0.04, 1), np.clip(met, 0, 1)], -1)
        emis[sl] = np.clip(em, 0, 1)
        height[sl] = h
    return finish_maps(base, orm, emis, height)


def height_to_normal(height, strength=5.0):
    gy, gx = np.gradient(height.astype(np.float32))
    n = np.stack([-gx * strength, gy * strength, np.ones_like(height)], -1)
    n = n / np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def finish_maps(base, orm, emis, height, strength=5.0):
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    return dict(basecolor=u8(base), orm=u8(orm), emissive=u8(emis), normal=u8(height_to_normal(height, strength)))


def save_png(arr, path):
    Image.fromarray(arr).save(path, optimize=False, compress_level=6)


def png_bytes(arr):
    import io
    b = io.BytesIO()
    Image.fromarray(arr).save(b, format='PNG', compress_level=6)
    return b.getvalue()


# ----------------------------------------------------------------------------- GLB writer
def write_glb(path, meshes, maps, root_name, root_extras=None, mat_name='mat', mat_opts=None):
    """meshes: list of dict(name, P, N, UV, T, textured(bool), extras(dict)). maps: dict of uint8 arrays (basecolor, normal, orm, emissive)."""
    binb = bytearray()
    views, accs = [], []

    def view(data, target=None):
        binb.extend(b'\0' * ((-len(binb)) % 4))
        off = len(binb)
        binb.extend(data)
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target:
            v["target"] = target
        views.append(v)
        return len(views) - 1

    def acc(arr, ctype, typ, target, minmax=False):
        vi = view(arr.tobytes(), target)
        a = {"bufferView": vi, "componentType": ctype, "count": int(len(arr)), "type": typ}
        if minmax:
            a["min"] = [float(x) for x in arr.min(0)]
            a["max"] = [float(x) for x in arr.max(0)]
        accs.append(a)
        return len(accs) - 1

    images, textures = [], []
    mat = {"name": mat_name, "pbrMetallicRoughness": {"metallicFactor": 1.0, "roughnessFactor": 1.0}}
    if maps:
        order = ['basecolor', 'normal', 'orm', 'emissive']
        idx = {}
        for k in order:
            if k in maps:
                vi = view(png_bytes(maps[k]))
                images.append({"bufferView": vi, "mimeType": "image/png", "name": f"{root_name}_{k}"})
                textures.append({"source": len(images) - 1, "sampler": 0})
                idx[k] = len(textures) - 1
        mat["pbrMetallicRoughness"]["baseColorTexture"] = {"index": idx['basecolor']}
        mat["pbrMetallicRoughness"]["metallicRoughnessTexture"] = {"index": idx['orm']}
        mat["normalTexture"] = {"index": idx['normal']}
        mat["occlusionTexture"] = {"index": idx['orm']}
        if 'emissive' in idx:
            mat["emissiveTexture"] = {"index": idx['emissive']}
            mat["emissiveFactor"] = [1.0, 1.0, 1.0]
    if mat_opts:
        mat.update(mat_opts)
    mat_col = {"name": "collision_proxy", "pbrMetallicRoughness": {"baseColorFactor": [1, 0, 1, 0.25], "metallicFactor": 0.0, "roughnessFactor": 1.0}, "alphaMode": "BLEND"}
    gmeshes, gnodes = [], []
    for m in meshes:
        P = m['P'].astype(np.float32)
        ap = acc(P, 5126, "VEC3", 34962, True)
        attrs = {"POSITION": ap}
        if m.get('textured', True):
            attrs["NORMAL"] = acc(m['N'].astype(np.float32), 5126, "VEC3", 34962)
            attrs["TEXCOORD_0"] = acc(m['UV'].astype(np.float32), 5126, "VEC2", 34962)
        T = m['T']
        if len(P) < 65535:
            ai = acc(T.astype(np.uint16).reshape(-1), 5123, "SCALAR", 34963)
        else:
            ai = acc(T.astype(np.uint32).reshape(-1), 5125, "SCALAR", 34963)
        prim = {"attributes": attrs, "indices": ai, "material": 0 if m.get('textured', True) else 1, "mode": 4}
        gmeshes.append({"name": m['name'], "primitives": [prim]})
        node = {"name": m['name'], "mesh": len(gmeshes) - 1}
        if m.get('extras'):
            node["extras"] = m['extras']
        gnodes.append(node)
    root = {"name": root_name, "children": list(range(1, len(gnodes) + 1))}
    if root_extras:
        root["extras"] = root_extras
    nodes = [root] + gnodes
    gltf = {"asset": {"version": "2.0", "generator": "Orebound procedural pipeline"},
            "scene": 0, "scenes": [{"name": root_name, "nodes": [0]}], "nodes": nodes, "meshes": gmeshes,
            "materials": [mat, mat_col], "accessors": accs, "bufferViews": views,
            "buffers": [{"byteLength": 0}]}
    if images:
        gltf["images"] = images
        gltf["textures"] = textures
        gltf["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}]
    binb.extend(b'\0' * ((-len(binb)) % 4))
    gltf["buffers"][0]["byteLength"] = len(binb)
    js = json.dumps(gltf, separators=(',', ':')).encode()
    js += b' ' * ((-len(js)) % 4)
    total = 12 + 8 + len(js) + 8 + len(binb)
    with open(path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, total))
        f.write(struct.pack('<II', len(js), 0x4E4F534A) + js)
        f.write(struct.pack('<II', len(binb), 0x004E4942) + bytes(binb))
    return total


# ----------------------------------------------------------------------------- collision + checks
def convex_hull_mesh(points, max_pts=None):
    from scipy.spatial import ConvexHull
    pts = np.asarray(points, float)
    h = ConvexHull(pts)
    idx = np.unique(h.simplices)
    remap = -np.ones(len(pts), int)
    remap[idx] = np.arange(len(idx))
    V = pts[idx]
    T = remap[h.simplices]
    c = V.mean(0)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    flip = (fn * (V[T].mean(1) - c)).sum(1) < 0
    T[flip] = T[flip][:, [0, 2, 1]]
    return V, T


def manifold_report(P, T):
    """Edge-manifold check after welding positions: every edge shared by exactly 2 triangles (ignoring degenerate)."""
    k = np.round(P / 1e-3).astype(np.int64)
    _, inv = np.unique(k, axis=0, return_inverse=True)
    inv = inv.ravel()
    t = inv[T]
    ok = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])
    t = t[ok]
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    es = np.sort(e, axis=1)
    _, cnt = np.unique(es, axis=0, return_counts=True)
    return dict(edges=int(len(cnt)), open_edges=int((cnt == 1).sum()), nonmanifold_edges=int((cnt > 2).sum()), degenerate_tris=int((~ok).sum()))


def uv_report(islands, layout):
    rects = [layout.inner[i.key] for i in islands]
    bad = 0
    for a in range(len(rects)):
        ax, ay, aw, ah = rects[a]
        for b in range(a + 1, len(rects)):
            bx, by, bw, bh = rects[b]
            if ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah:
                bad += 1
    return dict(islands=len(rects), overlapping_pairs=bad, texel_density_px_per_m=round(layout.D, 1))
