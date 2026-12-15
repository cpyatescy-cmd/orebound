"""Kestrel: Concord light survey/mining scout (S class). Parametric build, 3 LODs, convex collision proxies."""
import numpy as np
from lib import *

LODS = [dict(fN=56, fR=48, wN=20, wR=14, eN=32, eR=12, cN=28, cR=14, tN=16, tR=10, g='all'),
        dict(fN=44, fR=36, wN=16, wR=10, eN=24, eR=8, cN=20, cR=10, tN=12, tR=7, g='keep'),
        dict(fN=28, fR=22, wN=10, wR=6, eN=16, eR=5, cN=12, cR=6, tN=8, tR=5, g='none')]

FUSE = [(11.0, .30, .40, -.15, 0, 2.2), (9.5, .75, .95, -.10, 0, 2.4), (7.0, 1.25, 1.5, 0, 0, 2.8), (3.0, 1.6, 2.0, .1, 0, 3.2),
        (-2, 1.75, 2.2, .1, 0, 3.5), (-8, 1.7, 2.3, .05, 0, 3.6), (-10.2, 1.5, 2.1, 0, 0, 3.4)]


def wing(side, L):
    xs = [-9.0, -6.0, -3.0, 0.0, 2.9, 3.0]
    zin = 1.6
    sec = []
    for x in xs:
        zo = 8.0 if x <= -6 else zin + (3.0 - x) / 9.0 * 6.4
        hz = max((zo - zin) / 2, 0.06)
        zc = zin + hz
        hy = {-9.0: .14, -6.0: .16, -3.0: .28, 0.0: .30, 2.9: .12, 3.0: .05}[x]
        sec.append((x, hy, hz, -0.35, side * zc, 4.0))
    nm = 'wing_r' if side > 0 else 'wing_l'
    paint = dict(bands=[('v', 0.30, 0.335, 'accent'), ('v', 0.40, 0.41, 'accent')])
    return loft(f'{nm}/s', 'hull', sec, L['wN'], L['wR'], paint=paint, wear_u=[0.125, 0.375, 0.625, 0.875])


def greebles():
    """(key, zone, center, size, keep_in_lod1, paint)"""
    G = []
    G.append(('dock', 'dark', (-3.5, 1.9, 0), (2.6, 0.14, 1.8), True, dict(hazard=[('v', 0.0, 0.12), ('v', 0.88, 1.0)])))
    for sx, tag in ((1, 'r'), (-1, 'l')):
        for k in range(3):
            G.append((f'vent_{tag}{k}', 'dark', (-5.0 - 1.1 * k, 1.72, sx * 1.15), (0.8, 0.13, 0.5), False, {}))
        G.append((f'rcs_{tag}', 'trim', (8.0, -0.1, sx * 1.22), (0.5, 0.35, 0.3), True, {}))
        G.append((f'tiplight_{tag}', 'glow', (-7.5, -0.35, sx * 8.0), (0.5, 0.15, 0.22), True, {}))
        for k in range(3):
            G.append((f'wplate_{tag}{k}', 'trim', (-1.5 - 2.3 * k, -0.04, sx * (3.4 + 1.0 * k)), (1.3, 0.05, 1.6), False, dict(bands=[('u', 0.0, 0.06, 'accent')]) if k == 1 else {}))
        for k in range(4):
            G.append((f'strip_{tag}{k}', 'trim', (4.0 - 2.6 * k, 1.62 - 0.05 * k, sx * 1.55), (1.8, 0.08, 0.25), False, {}))
        G.append((f'mast_{tag}', 'dark', (3.5, 2.05, sx * 1.15), (0.10, 1.0, 0.10), False, {}))
        G.append((f'solar_{tag}', 'trim', (-9.6, 0.6, sx * 2.5), (0.5, 0.06, 1.2), False, {}))
    G.append(('belly', 'dark', (0.5, -1.78, 0), (2.0, 0.25, 1.2), True, {}))
    G.append(('beacon', 'glow', (-9.0, 3.9, 0), (0.18, 0.14, 0.18), True, {}))
    return G


def build(lod):
    L = LODS[lod]
    isl = []
    isl += loft('fuse/s', 'hull', FUSE, L['fN'], L['fR'], paint=dict(bands=[('v', 0.60, 0.625, 'accent'), ('v', 0.86, 0.875, 'accent')]),
                wear_u=[0.125, 0.375, 0.625, 0.875])
    isl += wing(+1, L) + wing(-1, L)
    canopy = [(7.6, .10, .30, 1.15, 0, 2.2), (6.0, .55, .85, 1.45, 0, 2.4), (3.5, .60, .95, 1.75, 0, 2.4), (1.5, .45, .80, 1.90, 0, 2.4), (0.5, .10, .30, 1.80, 0, 2.2)]
    isl += loft('canopy/s', 'glass', canopy, L['cN'], L['cR'])
    fin = [(-4.6, .05, .12, 1.9, 0, 2.5), (-6.0, .70, .14, 2.3, 0, 3.0), (-8.6, 1.10, .13, 2.7, 0, 3.5), (-9.4, .50, .10, 2.3, 0, 3.0)]
    isl += loft('fin/s', 'hull', fin, L['tN'], L['tR'], paint=dict(bands=[('v', 0.45, 0.50, 'accent')]))
    for sx, tag in ((1, 'r'), (-1, 'l')):
        prof = [(-5.5, .55), (-7.5, .95), (-11.0, 1.0), (-12.2, .82)]
        isl += tube(f'eng_{tag}/s', 'engine', -5.5, -12.2, prof, c=(0.0, sx * 1.5), N=L['eN'], rings=L['eR'], paint=dict(bands=[('v', 0.62, 0.66, 'accent')]))
        isl += tube(f'engglow_{tag}/s', 'glow', -12.18, -12.27, [(-12.27, .62), (-12.18, .62)], c=(0.0, sx * 1.5), N=max(L['eN'] // 2, 8), rings=2)
    isl += tube('laser/s', 'dark', 6.0, 11.8, [(6.0, .16), (11.8, .16)], c=(-0.85, 0), N=max(L['eN'] // 2, 8), rings=3)
    isl += tube('laserlens/s', 'glow', 11.8, 11.86, [(11.80, .12), (11.86, .12)], c=(-0.85, 0), N=max(L['eN'] // 2, 8), rings=2)
    if L['g'] != 'none':
        for key, zone, c, sz, keep, pt in greebles():
            if L['g'] == 'keep' and not keep:
                continue
            isl += box(f'g_{key}/b', zone, c, sz, paint=pt)
    return isl


def fps(pts, k, seed=0):
    rng = np.random.default_rng(seed)
    idx = [int(rng.integers(len(pts)))]
    d = np.linalg.norm(pts - pts[idx[0]], axis=1)
    for _ in range(k - 1):
        i = int(np.argmax(d)); idx.append(i)
        d = np.minimum(d, np.linalg.norm(pts - pts[i], axis=1))
    return pts[idx]


def collision(islands):
    groups = {'body': ('fuse', 'canopy', 'fin'), 'wing_r': ('wing_r',), 'wing_l': ('wing_l',), 'eng_r': ('eng_r', 'engglow_r'), 'eng_l': ('eng_l', 'engglow_l')}
    out = {}
    for name, parts in groups.items():
        pts = np.vstack([i.P for i in islands if i.part in parts])
        out[name] = convex_hull_mesh(fps(pts, 72))
    return out
