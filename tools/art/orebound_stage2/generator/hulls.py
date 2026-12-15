"""Stage 2: remaining 15 player hulls. Designs are authored in a ~24-unit frame, then uniformly scaled to the class length."""
import numpy as np
from lib import *

CORN = [0.125, 0.375, 0.625, 0.875]


class HB:
    def __init__(s, lod, q):
        s.lod, s.q, s.isl, s.cols = lod, q, [], {}

    def n(s, b, mn=8):
        return max(mn, int(round(b * s.q)))

    def _add(s, isl, col):
        s.isl += isl
        if col:
            s.cols.setdefault(col, set()).add(isl[0].part)

    def loft(s, key, secs, N=32, R=16, zone='hull', caps=(True, True), col='body', lvl=2, **kw):
        if s.lod > lvl:
            return
        s._add(loft(f'{key}/s', zone, secs, s.n(N), s.n(R, 3), caps, **kw), col)

    def tube(s, key, radii, c=(0, 0), N=24, R=8, zone='dark', col='body', lvl=2, **kw):
        s.loft(key, [(x, r, r, c[0], c[1], 2.0) for x, r in radii], N, R, zone, col=col, lvl=lvl, wear=(0, 0, 1, 1), **kw)

    def box(s, key, c, size, zone='trim', lvl=0, col=None, paint=None):
        if s.lod > lvl:
            return
        s._add(box(f'{key}/b', zone, c, size, paint=paint), col)

    def delta(s, key, side, xl, xt, xt0, zin, zout, thick, yc, blunt=False, N=20, R=14, lvl=2, paint=None, zone='hull'):
        fr = [0, 1 / 3, 2 / 3, 0.97, 1.0]
        xs = [xt, xt0] + [xt0 + (xl - xt0) * f for f in fr[1:4]] + [xl]
        secs = []
        for x in xs:
            zo = zout if (x <= xt0 or blunt) else zin + (xl - x) / (xl - xt0) * (zout - zin)
            hz = max((zo - zin) / 2, 0.06)
            f = (x - xt) / (xl - xt)
            hy = thick * float(np.interp(f, [0, .5, .9, 1.0], [.55, 1.0, .5, .25]))
            secs.append((x, hy, hz, yc, side * (zin + hz), 4.0))
        t = 'r' if side > 0 else 'l'
        s.loft(f'{key}_{t}', secs, N, R, zone, col=f'{key}_{t}', lvl=lvl, paint=paint, wear_u=CORN)

    def engine(s, key, y, z, xf, xr, r, N=28, R=10, lvl=2):
        L = xf - xr
        prof = [(xf, .55 * r), (xf - .2 * L, .95 * r), (xr + .08 * L, r), (xr, .82 * r)]
        s.tube(key, prof, (y, z), N, R, 'engine', col=key, lvl=lvl, paint=dict(bands=[('v', .62, .66, 'accent')]))
        s.tube(key + 'g', [(xr - .07, .74 * r), (xr + .02, .74 * r)], (y, z), max(8, N // 2), 2, 'glow', col=key, lvl=lvl)

    def canopy(s, x0, x1, y, sc=1.0, lvl=2):
        d = x1 - x0
        secs = [(x1, .1 * sc, .3 * sc, y - .4 * sc, 0, 2.2), (x1 - .3 * d, .55 * sc, .85 * sc, y - .1 * sc, 0, 2.4),
                (x1 - .7 * d, .6 * sc, .95 * sc, y + .2 * sc, 0, 2.4), (x0 + .1 * d, .45 * sc, .8 * sc, y + .35 * sc, 0, 2.4), (x0, .1 * sc, .3 * sc, y + .25 * sc, 0, 2.2)]
        s.loft('canopy', secs, 28, 14, 'glass', col=None, lvl=lvl)

    def fin(s, key, x0, x1, y, h, z=0.0, lvl=2):
        secs = [(x0, .05, .12, y, z, 2.5), (x0 + .25 * (x1 - x0), h * .45, .14, y + h * .5, z, 3.0), (x1 - .1 * (x1 - x0), h * .7, .13, y + h * .7, z, 3.5), (x1, h * .3, .1, y + h * .4, z, 3.0)]
        s.loft(key, secs, 16, 10, 'hull', col=None, lvl=lvl, paint=dict(bands=[('v', .45, .5, 'accent')]))

    def turret(s, key, c, sc=1.0, twin=True, lvl=1):
        x, y, z = c
        s.box(key + 'b', (x, y, z), (1.3 * sc, .5 * sc, 1.3 * sc), 'dark', lvl)
        for dz in ((-.28, .28) if twin else (0,)):
            s.box(f'{key}r{int(dz * 100)}', (x + 1.3 * sc, y + .12 * sc, z + dz * sc), (1.8 * sc, .16 * sc, .16 * sc), 'trim', lvl)

    def drill(s, key, x0, x1, r0, r1, c=(0, 0), ridges=5, lvl=2, col='body'):
        """Ridged cone (tip at x1)."""
        pts = []
        for i in range(ridges * 2 + 1):
            f = i / (ridges * 2)
            r = (r0 + (r1 - r0) * f) * (1.0 + 0.16 * (i % 2))
            pts.append((x0 + (x1 - x0) * f, r))
        s.tube(key, pts, c, 24, ridges * 3, 'dark', col=col, lvl=lvl, paint=dict(hazard=[('v', 0.0, 0.14)]))

    def stack(s, key, x0, x1, y, z, nx, ny, sz, zones=('hull', 'trim'), lvl=1):
        """nx x ny grid of container boxes along X."""
        dx = (x1 - x0) / nx
        for i in range(nx):
            for j in range(ny):
                s.box(f'{key}{i}_{j}', (x0 + dx * (i + .5), y + sz[1] * (j + .5), z), (dx * .94, sz[1] * .94, sz[2]), zones[(i + j) % len(zones)], lvl,
                      paint=dict(bands=[('u', 0.0, 0.08, 'accent')]) if (i + j) % 3 == 0 else None)

    def done(s, target_len):
        allp = np.vstack([i.P for i in s.isl])
        s.raw_len = float(np.ptp(allp[:, 0]))
        return s


def finalize(h, target_len, ref_len=None):
    k = target_len / (ref_len if ref_len else h.raw_len)
    isl = [Island(i.key, i.zone, i.P * k, i.T, i.UV, (i.size[0] * k, i.size[1] * k), i.wear, i.wear_u, i.paint) for i in h.isl]
    return isl, k


def concord_stripes(): return dict(bands=[('v', 0.58, 0.61, 'accent'), ('v', 0.83, 0.85, 'accent')])


def std_body(h, secs, N=56, R=48, bands=None):
    h.loft('fuse', secs, N, R, 'hull', paint=bands or concord_stripes(), wear_u=CORN)


def sym(f):
    for sx, t in ((1, 'r'), (-1, 'l')):
        f(sx, t)


# ---------------------------------------------------------------- hull designs (24-unit frame)
def wayfarer(h):
    std_body(h, [(11, .35, .45, -.1, 0, 2.2), (9, .9, 1.1, 0, 0, 2.4), (5, 1.7, 2.0, .1, 0, 3.0), (-2, 2.0, 2.5, .15, 0, 3.4), (-9, 1.9, 2.6, .1, 0, 3.6), (-10.5, 1.6, 2.3, 0, 0, 3.4)])
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.delta('wing', sx, 4, -9.5, -6, 2.0, 7.0, .35, -.4, paint=dict(bands=[('v', .3, .335, 'accent')]))
    h.canopy(0.5, 7.6, 1.7, 1.05)
    h.fin('fin', -4.8, -9.6, 2.0, 2.0)
    sym(lambda sx, t: (h.tube(f'pylon_{t}', [(4, .22), (-1, .22)], (-1.0, sx * 4.2), 12, 4, 'dark', col=None, lvl=1),
                       h.box(f'pyl_{t}', (1.5, -.75, sx * 4.2), (3, .5, .5), 'dark', 1),
                       h.box(f'cargo_{t}', (-5, 2.5, sx * 1.7), (4, 1.4, 1.7), 'hull', 1, paint=dict(bands=[('v', .45, .5, 'accent')])),
                       h.engine(f'e_{t}', 0.0, sx * 2.1, -6, -12.4, .9)))
    h.engine('e_c', 0.0, 0.0, -8, -12.8, 1.1)
    for k in range(4): h.box(f'vent{k}', (-1.0 - 1.3 * k, 2.2, 0.0), (.8, .12, .5), 'dark', 0)


def odyssey(h):
    std_body(h, [(12, .3, .4, 0, 0, 2.2), (9, .9, 1.0, 0, 0, 2.4), (3, 1.5, 1.7, .1, 0, 2.8), (-6, 1.7, 2.0, .1, 0, 3.2), (-11, 1.5, 1.9, 0, 0, 3.0)])
    h.canopy(1.0, 8.0, 1.3, 1.0)
    sym(lambda sx, t: (h.tube(f'tank_{t}', [(6, .9), (4.5, 1.25), (-7, 1.25), (-8.5, .8)], (-.1, sx * 2.9), 28, 16, 'hull', col=f'tank_{t}', paint=dict(bands=[('v', .3, .34, 'accent'), ('v', .7, .74, 'accent')])),
                       h.box(f'strut_{t}', (0, 0, sx * 2.2), (6, .3, 1.0), 'dark', 1),
                       h.delta('stab', sx, -2, -10, -8, 4.1, 7.5, .22, -.2, lvl=2),
                       h.engine(f'e_{t}', 0.0, sx * 1.1, -9, -12.8, .6)))
    h.engine('e_c', 0.0, 0.0, -9, -13.2, 1.2)
    h.box('mast', (3, 2.2, 0), (.25, 1.8, .25), 'dark', 2)
    h.tube('dish', [(3.05, 2.4), (3.45, 2.4)], (3.2, 0), 32, 3, 'trim', col=None, lvl=2, paint=dict(bands=[('v', 0.0, 0.5, 'accent')]))
    h.tube('boom', [(12, .08), (16, .08)], (0, 0), 8, 3, 'dark', col=None, lvl=1)
    for k in range(3): h.box(f'sens{k}', (7 - 2.5 * k, 1.75, .9), (.6, .3, .6), 'trim', 0)


def sovereign(h):
    std_body(h, [(12, .8, 1.4, 0, 0, 4), (8, 2.6, 3.6, .2, 0, 5), (2, 3.4, 5, .3, 0, 5.5), (-6, 3.6, 5.6, .3, 0, 5.5), (-11, 3, 5, .2, 0, 5)], 48, 40,
             bands=dict(bands=[('v', .5, .53, 'accent'), ('v', .78, .81, 'accent')]))
    h.box('bridge', (-5, 4.9, 0), (5, 2.6, 3.4), 'hull', 2, col=None, paint=dict(bands=[('v', .5, .56, 'accent')]))
    h.box('bridgeglass', (-3.4, 5.0, 0), (.3, .9, 3.0), 'glass', 2)
    h.delta('arm', 1, 0, -10, -8, 4.5, 8.5, .8, -.4, N=16, R=10)
    h.delta('arm', -1, 0, -10, -8, 4.5, 8.5, .8, -.4, N=16, R=10)
    sym(lambda sx, t: (h.tube(f'mine_{t}', [(9, .4), (3, .4)], (-1.4, sx * 3.4), 14, 4, 'dark', col=None, lvl=1),
                       h.drill(f'drill_{t}', 9, 12.6, .6, .15, (-1.4, sx * 3.4), 4, lvl=1, col=None),
                       h.box(f'hold_{t}', (-1, 4.0, sx * 3.0), (7, 1.6, 2.4), 'trim', 1, paint=dict(bands=[('v', .2, .25, 'accent')])),
                       h.turret(f'tur_{t}a', (6, 3.9, sx * 2.8), 1.0), h.turret(f'tur_{t}b', (2, 4.0, sx * 4.3), 1.0),
                       h.engine(f'ea_{t}', .2, sx * 1.8, -8, -13, 1.1), h.engine(f'eb_{t}', .2, sx * 4.3, -8, -13, 1.1)))
    for k in range(5): h.box(f'plate{k}', (9 - 4 * k, 3.7 + .1 * k, 0), (2.4, .1, 3.0), 'trim', 0)


def wraith(h):
    std_body(h, [(12, .15, .25, 0, 0, 2.0), (8, .5, .6, 0, 0, 2.2), (2, .9, 1.1, .05, 0, 2.6), (-8, .9, 1.2, 0, 0, 2.8), (-11, .7, 1.0, 0, 0, 2.6)], 40, 40,
             bands=dict(bands=[('v', .55, .58, 'accent'), ('v', .8, .82, 'accent')]))
    h.canopy(1.5, 7.0, .8, .6)
    sym(lambda sx, t: (h.delta('wing', sx, 2, -10, -9, 1.0, 7.5, .1, -.1, N=16, R=12, paint=dict(bands=[('v', .5, .56, 'accent')])),
                       h.delta('canard', sx, 9, 7, 7.3, .5, 2.8, .08, 0.0, N=12, R=8),
                       h.engine(f'e_{t}', 0.0, sx * 1.0, -4, -12.8, .7),
                       h.fin(f'fin_{t}', -7, -11, .6, 1.8, sx * 1.0)))
    for k in range(3): h.box(f'vent{k}', (3 - 2.5 * k, .85, 0), (.7, .08, .4), 'dark', 0)


def vanguard(h):
    std_body(h, [(10, .4, .6, 0, 0, 2.4), (7, 1.2, 1.6, .1, 0, 2.8), (1, 1.8, 2.4, .2, 0, 3.2), (-6, 1.7, 2.4, .1, 0, 3.4), (-8.5, 1.4, 2.0, 0, 0, 3.2)], 48, 40)
    h.canopy(1.5, 8.0, 1.4, 1.0)
    h.box('center', (-2.5, -.4, 0), (10, .5, 9.5), 'trim', 2, col=None)
    sym(lambda sx, t: (h.tube(f'boom_{t}', [(8, .5), (6, 1.0), (-8, 1.15), (-12.5, .9)], (-.3, sx * 4.8), 28, 16, 'hull', col=f'boom_{t}', paint=dict(bands=[('v', .4, .44, 'accent')])),
                       h.engine(f'e_{t}', -.3, sx * 4.8, -9, -13.5, .85),
                       h.tube(f'gun_{t}a', [(8, .12), (13.5, .12)], (-.1, sx * 4.0), 8, 3, 'trim', col=None, lvl=1),
                       h.tube(f'gun_{t}b', [(8, .12), (13.5, .12)], (-.1, sx * 5.6), 8, 3, 'trim', col=None, lvl=1),
                       h.box(f'shield_{t}', (3, 1.5, sx * 5.0), (2.2, 1.0, .25), 'glow', 1),
                       h.turret(f'tur_{t}', (-3, 1.4, sx * 4.8), .9)))
    h.fin('fin', -4, -9, 1.9, 2.2)


def bastion(h):
    std_body(h, [(12, 1.0, 1.6, 0, 0, 3.5), (9, 2.2, 3.2, .2, 0, 4.5), (2, 2.8, 4.2, .3, 0, 5), (-8, 3.0, 4.6, .3, 0, 5), (-12, 2.6, 4.0, .2, 0, 4.5)], 48, 44,
             bands=dict(bands=[('v', .35, .38, 'accent'), ('v', .72, .75, 'accent')]))
    h.box('bridge', (-7, 4.5, 0), (4.5, 2.4, 3.0), 'hull', 2, paint=dict(bands=[('v', .5, .56, 'accent')]))
    h.box('bridgeglass', (-5.3, 4.6, 0), (.3, .8, 2.6), 'glass', 2)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.box(f'spons_{t}', (-1, 0.0, sx * 5.3), (13, 1.6, 1.6), 'dark', 2, col=f'spons_{t}')
        for k in range(5):
            h.turret(f'bs_{t}{k}', (7 - 3.2 * k, .95, sx * 5.3), .85, True, 1)
        h.box(f'shieldfin_{t}', (-3, 2.2, sx * 3.3), (10, 1.8, .2), 'glow', 1)
        h.engine(f'ea_{t}', .2, sx * 2.6, -9, -14, 1.2)
    h.engine('ec', .2, 0.0, -9, -14.4, 1.4)
    for k in range(4): h.box(f'plate{k}', (9 - 4 * k, 3.0 + .05 * k, 0), (2.6, .1, 3.4), 'trim', 0)


def dreadnought(h):
    std_body(h, [(10, 1.2, 2.0, 0, 0, 4), (6, 3.0, 4.6, .3, 0, 5), (-2, 3.8, 6.2, .4, 0, 5.5), (-9, 4.0, 6.6, .4, 0, 5.5), (-12, 3.4, 5.6, .3, 0, 5)], 48, 44,
             bands=dict(bands=[('v', .4, .43, 'accent'), ('v', .7, .73, 'accent'), ('v', .9, .92, 'accent')]))
    h.tube('spinal', [(15, .8), (14.4, 1.0), (4, 1.0), (-1, 1.2)], (4.3, 0), 24, 14, 'dark', col='spinal', paint=dict(bands=[('v', .3, .34, 'accent'), ('v', .6, .64, 'accent')]))
    h.tube('spinalring', [(14.6, 1.25), (15.1, 1.25)], (4.3, 0), 24, 3, 'trim', col=None, lvl=1)
    h.box('tower', (-8, 6.4, 0), (5, 3.2, 3.6), 'hull', 2, paint=dict(bands=[('v', .5, .56, 'accent')]))
    h.box('towerglass', (-5.4, 6.5, 0), (.3, 1.0, 3.2), 'glass', 2)
    for sx, t in ((1, 'r'), (-1, 'l')):
        for k in range(3):
            h.turret(f'tb_{t}{k}', (5 - 5.5 * k, 4.6, sx * 3.6), 1.2, True, 1)
        h.box(f'shield_{t}', (-2, 1.0, sx * 6.9), (12, 3.0, .25), 'glow', 1)
        h.engine(f'ea_{t}', .4, sx * 2.2, -9, -14.6, 1.2)
        h.engine(f'eb_{t}', .4, sx * 4.6, -9, -14.6, 1.2)
    h.engine('ec', .4, 0.0, -9, -15, 1.5)
    for k in range(5): h.box(f'plate{k}', (7 - 3.6 * k, 4.3, 0), (2.6, .1, 3.8), 'trim', 0)


def mule(h):
    h.loft('cab', [(12, .25, .4, .2, 0, 2.2), (10, .9, 1.1, .3, 0, 2.6), (6, 1.3, 1.5, .3, 0, 3.0), (4, 1.2, 1.4, .3, 0, 3.0)], 32, 16, 'hull',
           paint=dict(bands=[('v', .4, .45, 'accent')]))
    h.canopy(6.5, 10.5, 1.0, .75)
    h.tube('hold', [(5, 2.55), (3.5, 2.75), (-10, 2.75), (-11, 2.4)], (0.0, 0.0), 44, 28, 'hull', col='hold',
           paint=dict(bands=[('v', .25, .29, 'accent'), ('v', .55, .59, 'accent'), ('v', .8, .84, 'accent')]))
    h.box('strut', (4.2, 0, 0), (2.2, 1.0, 1.0), 'dark', 2)
    for k in range(5):
        h.tube(f'band{k}', [(3 - 3.4 * k, 2.88), (3.3 - 3.4 * k, 2.88)], (0, 0), 44, 2, 'trim', col=None, lvl=1)
    sym(lambda sx, t: (h.engine(f'e_{t}', -.6, sx * 1.1, -9.5, -13.2, .75), h.box(f'rack_{t}', (-4, 2.9, sx * 1.2), (6, .2, .6), 'dark', 0)))
    h.box('hatch', (-3, 2.85, 0), (2.4, .12, 1.6), 'dark', 0, paint=dict(hazard=[('v', 0, .12)]))


def hauler(h):
    h.box('spine', (-1, -.2, 0), (23, 1.3, 1.5), 'dark', 2, col='body')
    h.loft('cab', [(13, .3, .5, .2, 0, 2.2), (11.5, .9, 1.3, .3, 0, 2.6), (8.5, 1.5, 1.8, .4, 0, 3.0), (7.8, 1.4, 1.7, .4, 0, 3.0)], 36, 14, 'hull',
           paint=dict(bands=[('v', .4, .45, 'accent')]))
    h.canopy(8.7, 12.2, 1.5, .75)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.stack(f'cn_{t}', -10.5, 6.5, 0.4, sx * 2.6, 4, 2, (1, 2.4, 3.4), ('hull', 'trim'), 1)
        h.box(f'cnb_{t}', (-2, 2.8, sx * 2.6), (17, 4.8, 3.4), 'hull', 2, col=f'cn_{t}', paint=dict(bands=[('v', .5, .52, 'accent')]))
        h.box(f'armor_{t}', (-2, -.2, sx * 1.0), (20, 1.4, .5), 'dark', 1)
        h.engine(f'e_{t}', -.2, sx * 2.0, -10.5, -14.2, 1.15)
    h.box('armorf', (7.2, -.2, 0), (1.2, 2.2, 3.2), 'dark', 1)


def freighter(h):
    h.box('truss', (0, 0, 0), (25, 1.6, 1.6), 'dark', 2, col='body')
    h.loft('cab', [(14, .3, .5, 1.3, 0, 2.2), (12, .9, 1.3, 1.4, 0, 2.6), (8.5, 1.5, 1.7, 1.6, 0, 3.0), (7.5, 1.4, 1.6, 1.6, 0, 3.0)], 36, 14, 'hull', paint=dict(bands=[('v', .4, .45, 'accent')]))
    h.canopy(8.5, 12.4, 2.7, .8)
    h.box('stalk', (7.0, .5, 0), (2.4, 1.6, 1.4), 'dark', 2)
    for i, x in enumerate((3.0, -3.5, -10.0)):
        for sx, t in ((1, 'r'), (-1, 'l')):
            h.box(f'bay{i}{t}', (x, 0.0, sx * 3.6), (5.6, 4.6, 4.2), 'hull', 2, col=f'bay{i}{t}', paint=dict(bands=[('v', .1, .14, 'accent'), ('v', .86, .9, 'accent')]))
            h.box(f'door{i}{t}', (x, 0.0, sx * 5.75), (4.2, 3.4, .15), 'dark', 1)
        h.box(f'ring{i}', (x, 0.0, 0.0), (.6, 5.6, 2.2), 'trim', 1)
    sym(lambda sx, t: (h.tube(f'fuel_{t}', [(8, .7), (7, 1.0), (-12, 1.0), (-13, .6)], (-3.0, sx * 3.6), 24, 12, 'hull', col=f'fuel_{t}', paint=dict(bands=[('v', .3, .34, 'accent')])),
                       h.engine(f'ea_{t}', .3, sx * 1.0, -12, -15.2, .85), h.engine(f'eb_{t}', 2.0, sx * 2.5, -12, -15.2, .7)))


def leviathan(h):
    h.box('spine', (0, 0, 0), (25, 2.0, 2.0), 'dark', 2, col='body')
    for k, (y, z) in enumerate(((2.8, 0.0), (-1.7, 3.2), (-1.7, -3.2))):
        h.tube(f'tank{k}', [(10, 1.8), (9, 3.1), (-10, 3.1), (-11, 2.4)], (y, z), 40, 30, 'hull', col=f'tank{k}',
               paint=dict(bands=[('v', .2, .24, 'accent'), ('v', .5, .54, 'accent'), ('v', .78, .82, 'accent')]))
        for j in range(4):
            h.tube(f'tring{k}_{j}', [(7 - 5.2 * j, 3.28), (7.4 - 5.2 * j, 3.28)], (y, z), 40, 2, 'trim', col=None, lvl=1)
    h.box('bridge', (12, 1.4, 0), (4.5, 3.4, 3.8), 'hull', 2, paint=dict(bands=[('v', .3, .36, 'accent')]))
    h.box('bridgeglass', (14.3, 1.7, 0), (.25, .9, 3.0), 'glass', 2)
    h.box('block', (-12.5, 0.0, 0), (5, 6.5, 8.5), 'dark', 2, col='aft')
    for sx, t in ((1, 'r'), (-1, 'l')):
        for k, (y, z) in enumerate(((1.8, 1.9), (-1.6, 1.9), (1.8, 4.2))):
            h.engine(f'e{t}{k}', y, sx * z, -13.8, -18.0, .95, N=24, R=8)
        h.box(f'cat_{t}', (0, 0.2, sx * 1.4), (22, .5, 1.0), 'trim', 1)


def prospector_scout(h):
    std_body(h, [(8, .3, .45, 0, 0, 2.2), (4, 1.0, 1.3, 0, 0, 2.6), (-2, 1.4, 1.8, .1, 0, 3.0), (-9, 1.3, 1.7, .05, 0, 3.2), (-11, 1.1, 1.5, 0, 0, 3)], 44, 36)
    h.canopy(-1.0, 5.0, 1.2, .8)
    h.drill('head', 8, 13, .9, .12, (0, 0), 5)
    h.tube('neck', [(8.2, .5), (6.5, .7)], (0, 0), 16, 3, 'dark', col=None, lvl=1)
    sym(lambda sx, t: (h.delta('wing', sx, 2, -9, -6, 1.7, 5.5, .22, -.3, paint=dict(bands=[('v', .3, .35, 'accent')])),
                       h.box(f'probe_{t}', (6, 0.0, sx * 1.7), (2.6, .35, .35), 'dark', 1),
                       h.box(f'scan_{t}', (7.4, 0.0, sx * 1.7), (.3, .5, .5), 'glow', 1),
                       h.engine(f'e_{t}', 0.0, sx * 1.1, -6, -12.8, .8)))
    h.box('ore', (-6, 1.7, 0), (6, .9, 2.2), 'trim', 2, paint=dict(hazard=[('v', 0, .1)]))
    for k in range(3): h.box(f'vent{k}', (2 - 1.5 * k, 1.5, .9), (.7, .1, .45), 'dark', 0)


def prospector(h):
    std_body(h, [(5, .5, .7, 0, 0, 2.6), (2, 1.6, 2.0, .1, 0, 3.0), (-4, 2.0, 2.5, .15, 0, 3.4), (-10, 1.9, 2.5, .1, 0, 3.5), (-11.5, 1.6, 2.2, 0, 0, 3.4)], 48, 36)
    h.canopy(-.5, 4.0, 1.9, 1.0)
    h.drill('head', 5, 13.5, 1.4, .15, (0, 0), 7, col='drill')
    h.tube('collar', [(4.8, 1.7), (5.8, 1.7)], (0, 0), 32, 3, 'trim', col=None, lvl=1)
    h.box('orebay', (-6, 2.7, 0), (8, 2.0, 4.0), 'hull', 2, paint=dict(bands=[('v', .1, .15, 'accent')], hazard=[('v', .88, 1.0)]))
    sym(lambda sx, t: (h.box(f'armor_{t}', (-1, 0.0, sx * 2.4), (11, 2.0, .5), 'trim', 2),
                       h.delta('fin', sx, 0, -10, -8, 2.7, 5.0, .3, -.2, lvl=1),
                       h.engine(f'e_{t}', 0.0, sx * 1.4, -9, -13.2, 1.0)))
    for k in range(4): h.box(f'plate{k}', (2 - 3 * k, 2.1, 1.3), (2, .1, 1.0), 'trim', 0)


def excavator(h):
    std_body(h, [(2, .8, 1.2, 0, 0, 3.2), (-1, 2.2, 3.2, .1, 0, 4.0), (-7, 2.6, 3.8, .2, 0, 4.2), (-11, 2.3, 3.4, .1, 0, 4.0)], 44, 36)
    h.box('cab', (1, 3.3, 0), (4.5, 2.2, 3.0), 'hull', 2, paint=dict(bands=[('v', .5, .56, 'accent')]))
    h.box('cabglass', (3.3, 3.5, 0), (.3, 1.0, 2.6), 'glass', 2)
    h.drill('head_c', 2, 12.5, 1.5, .15, (0, 0), 6, col='drill_c')
    h.tube('arm_c', [(2, .9), (-1, 1.1)], (0, 0), 20, 3, 'dark', col=None, lvl=1)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.box(f'armb_{t}', (0, -.2, sx * 4.2), (8, .9, .9), 'dark', 2)
        h.drill(f'head_{t}', 3, 11, 1.0, .12, (-.2, sx * 4.8), 5, col=f'drill_{t}')
        h.box(f'bay_{t}', (-6, 1.2, sx * 5.2), (9, 4.4, 3.0), 'hull', 2, col=f'bay_{t}', paint=dict(bands=[('v', .1, .14, 'accent')], hazard=[('v', .88, 1.0)]))
        h.engine(f'ea_{t}', .2, sx * 1.6, -9, -14.2, 1.0)
        h.engine(f'eb_{t}', .2, sx * 3.7, -9, -14.2, 1.0)
        h.box(f'plate_{t}', (-3, 2.7, sx * 2.0), (4, .15, 2.0), 'trim', 0)


def motherlode(h):
    h.tube('boom', [(15, .6), (14, .95), (-2, 1.1), (-6, 1.4)], (1.2, 0), 24, 30, 'dark', col='boom',
           paint=dict(bands=[('v', .3, .33, 'accent'), ('v', .6, .63, 'accent')]))
    for k in range(7):
        h.tube(f'ring{k}', [(14 - 2.8 * k, 1.5), (14.4 - 2.8 * k, 1.5)], (1.2, 0), 28, 2, 'trim', col=None, lvl=1)
    h.drill('head', 15, 17.5, .7, .1, (1.2, 0), 3, lvl=1, col=None)
    h.loft('hold', [(-1, 3.0, 4.2, 0, 0, 4), (-4, 4.2, 5.6, .2, 0, 5), (-10, 4.4, 5.8, .2, 0, 5), (-13, 3.6, 5.0, .1, 0, 4.5)], 44, 40, 'hull',
           paint=dict(bands=[('v', .3, .33, 'accent'), ('v', .6, .63, 'accent')]), wear_u=CORN)
    h.box('bridge', (-1.5, 4.3, 0), (4.6, 2.6, 3.6), 'hull', 2, paint=dict(bands=[('v', .5, .56, 'accent')]))
    h.box('bridgeglass', (.9, 4.4, 0), (.3, .9, 3.2), 'glass', 2)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.box(f'arm_{t}', (6, -.8, sx * 3.4), (14, .8, .8), 'dark', 2)
        h.drill(f'dh_{t}', 12, 16.5, 1.2, .15, (-.8, sx * 3.4), 4, lvl=1, col=None)
        h.box(f'bay_{t}', (-8, 0.0, sx * 6.9), (9, 4.0, 2.6), 'hull', 1, paint=dict(bands=[('v', .1, .14, 'accent')], hazard=[('v', .88, 1.0)]))
        h.engine(f'ea_{t}', 0.0, sx * 2.0, -13, -18, 1.3)
        h.engine(f'eb_{t}', 0.0, sx * 4.7, -13, -18, 1.3)
    h.engine('ec', 0.0, 0.0, -13, -18.4, 1.5)
    for k in range(4): h.box(f'plate{k}', (-3 - 2.4 * k, 4.5, 0), (2, .1, 3.0), 'trim', 0)


DESIGNS = dict(wayfarer=wayfarer, odyssey=odyssey, sovereign=sovereign, wraith=wraith, vanguard=vanguard, bastion=bastion, dreadnought=dreadnought,
               mule=mule, hauler=hauler, freighter=freighter, leviathan=leviathan, prospector_scout=prospector_scout, prospector=prospector,
               excavator=excavator, motherlode=motherlode)
