"""Remaining catalog designs. Frame ~24 units; runner scales to real size."""
import numpy as np
from lib import *
from hulls import HB, CORN, std_body, concord_stripes, sym


def rot_from_x(d):
    d = np.asarray(d, float); d = d / np.linalg.norm(d); x = np.array([1., 0, 0])
    v = np.cross(x, d); c = float(x @ d)
    if np.linalg.norm(v) < 1e-9:
        return np.eye(3) if c > 0 else rotmat('z', 180)
    vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + vx + vx @ vx * (1 / (1 + c))


def ridged(x0, x1, r0, r1, ridges):
    out = []
    for i in range(ridges * 2 + 1):
        f = i / (ridges * 2)
        out.append((x0 + (x1 - x0) * f, (r0 + (r1 - r0) * f) * (1 + .16 * (i % 2))))
    return out


class HB2(HB):
    def place(s, isl, M=None, t=(0, 0, 0), col=None, lvl=2):
        if s.lod > lvl: return
        s._add([i.transformed(M, t) for i in isl], col)

    def torus(s, key, R, r, c=(0, 0, 0), axis='x', N=48, M=10, zone='trim', col=None, lvl=2, paint=None, tilt=None):
        if s.lod > lvl: return
        isl = torus(f'{key}/s', zone, R, r, (0, 0, 0), s.n(N, 12), s.n(M, 5), paint)
        Mx = np.eye(3)
        if axis == 'x': Mx = rotmat('z', 90)
        elif axis == 'z': Mx = rotmat('x', 90)
        if tilt: Mx = rotmat(*tilt) @ Mx
        s._add([i.transformed(Mx, c) for i in isl], col)

    def box_rot(s, key, c, size, rx, zone='trim', lvl=0, col=None, paint=None):
        if s.lod > lvl: return
        s._add([i.transformed(rotmat('x', rx)) for i in box(f'{key}/b', zone, c, size, paint=paint)], col)

    def sphere(s, key, c, r, zone='hull', N=24, R=14, col='body', lvl=2, paint=None):
        t = np.linspace(0.06, np.pi - 0.06, 11)
        s.loft(key, [(c[0] - r * np.cos(a), r * np.sin(a), r * np.sin(a), c[1], c[2], 2.0) for a in t], N, R, zone, col=col, lvl=lvl, paint=paint)

    def tube_at(s, key, pos, d, radii, zone='dark', N=16, R=6, col=None, lvl=2, **kw):
        if s.lod > lvl: return
        isl = loft(f'{key}/s', zone, [(x, r, r, 0, 0, 2.0) for x, r in radii], s.n(N), s.n(R, 3), (True, True), wear=(0, 0, 1, 1), **kw)
        s._add([i.transformed(rot_from_x(d), pos) for i in isl], col)

    def tube_y(s, key, radii, c=(0, 0), N=24, R=8, zone='dark', col='body', lvl=2, **kw):
        if s.lod > lvl: return
        isl = loft(f'{key}/s', zone, [(y, r, r, 0, 0, 2.0) for y, r in radii], s.n(N), s.n(R, 3), (True, True), wear=(0, 0, 1, 1), **kw)
        s._add([i.transformed(rotmat('z', 90), (c[0], 0, c[1])) for i in isl], col)

    def drill_at(s, key, pos, d, L, r0, r1, ridges=4, lvl=2, col=None):
        s.tube_at(key, pos, d, ridged(0, L, r0, r1, ridges), 'dark', 24, ridges * 3, col, lvl, paint=dict(hazard=[('v', 0.0, 0.14)]))

    def crystal(s, key, pos, d, L, r, zone='glow', lvl=2, col=None):
        s.tube_at(key, pos, d, [(0, .3 * r), (.12 * L, r), (.8 * L, r), (L, .06 * r)], zone, 8, 6, col, lvl)

    def glow_bands(s):
        pass


# ============================================================ PIRATES (palette PIRATE)
def pirate_s(h):
    h.loft('fuse', [(12, .1, .2, 0, 0, 2), (9, .7, .9, .1, 0, 3), (3, 1.3, 1.6, .1, 0, 4), (-6, 1.4, 1.9, .1, 0, 4), (-10, 1.2, 1.7, 0, 0, 3.5)], 36, 30, 'hull',
           paint=dict(bands=[('v', .5, .54, 'accent')]), wear_u=CORN)
    h.canopy(0, 6, 1.3, .8)
    h.tube('prow', [(11.9, .22), (16.5, .03)], (0, 0), 10, 3, 'dark', col=None, lvl=1)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.delta('wing', sx, 6, -9, -4, 1.5, 6.0, .2, -.2, N=16, R=12)
        h.tube(f'gun_{t}', [(4, .18), (10, .18)], (-.3, sx * 3.2), 8, 3, 'trim', col=None, lvl=1)
        h.box(f'plate_{t}', (2, 1.5, sx * 1.1), (3, .2, 1.2), 'hull', 1)
    h.engine('e_c', 0.0, 0.0, -6, -12.4, 1.0)
    h.engine('e_l', .5, -1.9, -6, -11.4, .7)
    h.engine('e_r', -.2, 1.9, -6, -12.0, .8)


def pirate_m(h):
    h.loft('fuse', [(11, .6, .9, 0, 0, 5), (7, 1.7, 2.4, 0, 0, 5), (0, 2.2, 3.0, .1, 0, 5), (-8, 2.2, 3.2, 0, 0, 5), (-11, 1.8, 2.6, 0, 0, 5)], 36, 30, 'hull',
           paint=dict(bands=[('v', .45, .49, 'accent')]), wear_u=CORN)
    h.canopy(2, 7, 2.0, .9)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.box(f'pod_{t}', (3, -.5, sx * 3.9), (6, 1.8, 1.8), 'dark', 2, col=f'pod_{t}')
        h.tube(f'gun_{t}', [(6, .22), (12.5, .22)], (-.4, sx * 3.9), 10, 3, 'trim', col=None, lvl=1)
        h.box(f'armor_{t}', (-3, 2.2, sx * 2.2), (5, .3, 2.0), 'hull', 1)
        h.box(f'spike_{t}', (-9, 1.8, sx * 3.0), (2, .3, .3), 'dark', 0)
        h.engine(f'e_{t}', 0.0, sx * 2.0, -8, -13, 1.0)
    h.box('hook', (12, -1.2, 0), (3, .4, .4), 'dark', 1)
    h.engine('e_c', 1.0, 0.0, -8, -12.4, .8)


def pirate_l(h):
    h.loft('fuse', [(13, .5, .8, 0, 0, 4), (8, 2.0, 2.6, .1, 0, 5), (-2, 2.6, 3.4, .2, 0, 5), (-10, 2.6, 3.6, .1, 0, 5), (-12, 2.0, 3.0, 0, 0, 4.5)], 44, 36, 'hull',
           paint=dict(bands=[('v', .35, .39, 'accent'), ('v', .7, .74, 'accent')]), wear_u=CORN)
    h.tube('ram', [(13, .25), (18, .05)], (0, 0), 12, 3, 'dark', col=None, lvl=1)
    h.box('bridge', (-6, 3.6, 0), (4, 2.0, 2.6), 'trim', 2)
    h.box('hangar', (-1, -2.5, 0), (8, .15, 4.0), 'dark', 1, paint=dict(hazard=[('v', 0, .12)]))
    h.box('hangarB', (-1, -2.2, 0), (8.5, .5, 4.5), 'dark', 2)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.box(f'sponson_{t}', (1, .2, sx * 4.4), (12, 1.6, 1.6), 'dark', 2, col=f'sp_{t}')
        for k in range(3): h.turret(f'tur_{t}{k}', (6 - 4.5 * k, 1.2, sx * 4.4), .9, True, 1)
        h.box(f'arm_{t}', (4, -.9, sx * 3.6), (6, .5, .5), 'trim', 1)
        h.engine(f'ea_{t}', .2, sx * 2.0, -9, -14, 1.2)
        h.engine(f'eb_{t}', .2, sx * 4.4, -9, -13.4, .9)
        h.box(f'patch_{t}', (-1, 3.0, sx * 1.4), (5, .2, 2.4), 'hull', 1)


def pirate_xl(h):
    h.loft('fuse', [(11, 1.4, 2.4, 0, 0, 5), (6, 3.4, 4.4, .2, 0, 5), (-3, 4.0, 5.6, .3, 0, 5), (-10, 4.0, 5.8, .2, 0, 5), (-12, 3.2, 4.8, .1, 0, 5)], 44, 36, 'hull',
           paint=dict(bands=[('v', .4, .44, 'accent'), ('v', .75, .79, 'accent')]), wear_u=CORN)
    h.tube('spinal', [(15, .9), (14, 1.1), (4, 1.1), (0, 1.3)], (4.9, 0), 20, 12, 'dark', col='spinal', paint=dict(bands=[('v', .3, .34, 'accent')]))
    h.box('bridge', (-7, 6.2, 0), (5, 3.0, 3.4), 'trim', 2)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.stack(f'cn_{t}', -10, 6, 4.5, sx * 3.6, 4, 2, (1, 2.2, 3.0), ('hull', 'trim', 'accent'), 1)
        h.box(f'cnb_{t}', (-2, 5.6, sx * 3.6), (16, 4.4, 3.0), 'hull', 2, col=f'cn_{t}')
        for k in range(3): h.turret(f'tur_{t}{k}', (7 - 5 * k, 4.1, sx * 5.0), 1.1, True, 1)
        h.box(f'salv_{t}', (7, -2.2, sx * 5.8), (9, .8, .8), 'dark', 1)
        h.box(f'salv2_{t}', (11.5, -2.2, sx * 5.8), (.8, .8, 3.0), 'dark', 1)
        h.engine(f'ea_{t}', .2, sx * 2.4, -9, -14.6, 1.3)
        h.engine(f'eb_{t}', .2, sx * 5.0, -9, -14.2, 1.2)
    h.engine('ec', .2, 0.0, -9, -15, 1.5)


# ============================================================ PATROLS / ESCORTS
STY = dict(concord=dict(n=2.8, wing='delta'), freeholder=dict(n=5.0, wing='blunt'), syndicate=dict(n=7.0, wing='swept'))


def patrol(h, st):
    n = st['n']
    h.loft('fuse', [(11, .2, .35, 0, 0, 2.2), (8, .7, .9, 0, 0, n - .5), (2, 1.2, 1.5, .1, 0, n), (-8, 1.2, 1.7, .05, 0, n), (-11, 1.0, 1.4, 0, 0, n)], 40, 36, 'hull',
           paint=concord_stripes(), wear_u=CORN)
    h.canopy(1.0, 7.0, 1.0, .75)
    for sx, t in ((1, 'r'), (-1, 'l')):
        if st['wing'] == 'delta': h.delta('wing', sx, 3, -9, -6, 1.4, 5.5, .2, -.2, N=14, R=12)
        elif st['wing'] == 'blunt': h.delta('wing', sx, 0, -9, -8, 1.4, 5.0, .35, -.2, True, 14, 12)
        else: h.delta('wing', sx, 8, -8, -5, 1.2, 6.5, .12, 0.0, N=14, R=12)
        h.tube(f'gun_{t}', [(3, .12), (9, .12)], (-.5, sx * 3.0), 8, 3, 'trim', col=None, lvl=1)
        h.engine(f'e_{t}', 0.0, sx * 1.0, -6, -12.4, .75)
    h.box('bar', (0, 1.5, 0), (3, .1, 1.4), 'glow', 1)
    h.fin('fin', -5, -10, 1.2, 1.6)


def escort(h, st):
    n = st['n']
    h.loft('fuse', [(13, .3, .5, 0, 0, 2.4), (9, 1.1, 1.5, 0, 0, n - .5), (2, 1.9, 2.4, .1, 0, n), (-8, 1.9, 2.6, .05, 0, n), (-12, 1.6, 2.2, 0, 0, n)], 44, 40, 'hull',
           paint=concord_stripes(), wear_u=CORN)
    h.canopy(2.0, 9.0, 1.7, .95)
    for sx, t in ((1, 'r'), (-1, 'l')):
        if st['wing'] == 'delta': h.delta('wing', sx, 4, -10, -7, 2.2, 6.5, .3, -.3, N=14, R=12)
        elif st['wing'] == 'blunt': h.delta('wing', sx, 0, -10, -9, 2.2, 6.0, .45, -.3, True, 14, 12)
        else: h.delta('wing', sx, 9, -9, -6, 2.0, 7.5, .16, 0.0, N=14, R=12)
        h.turret(f'tur_{t}', (-1, 2.2, sx * 1.6), 1.0, True, 1)
        h.box(f'shield_{t}', (2, 1.0, sx * 5.0), (2.4, .8, .22), 'glow', 1)
        h.engine(f'ea_{t}', 0.0, sx * 1.3, -8, -13.6, .9)
    h.engine('ec', 0.3, 0.0, -8, -13.8, 1.0)
    h.box('bar', (4, 1.9, 0), (3, .1, 1.6), 'glow', 1)
    h.fin('fin', -5, -11, 1.9, 2.0)


# ============================================================ CIVILIANS / LOGISTICS
def civilian_miner(h):
    std_body(h, [(6, .5, .7, 0, 0, 2.6), (2, 1.5, 1.9, .1, 0, 3.0), (-5, 1.8, 2.2, .1, 0, 3.2), (-10, 1.6, 2.0, 0, 0, 3.0)], 40, 32)
    h.canopy(-1, 4, 1.8, .9)
    h.drill('head', 6, 12.5, 1.1, .15, (0, 0), 5, col='drill')
    h.box('ore', (-5, 2.2, 0), (6, 1.4, 2.8), 'trim', 2, paint=dict(hazard=[('v', 0, .1)]))
    sym(lambda sx, t: (h.box(f'arm_{t}', (2, -.9, sx * 2.0), (5, .4, .5), 'dark', 1), h.engine(f'e_{t}', 0.0, sx * 1.1, -8, -12.4, .8)))


def civilian_trader(h):
    std_body(h, [(11, .3, .5, 0, 0, 2.4), (8, 1.1, 1.4, 0, 0, 2.8), (3, 1.5, 1.9, .1, 0, 3.0), (-3, 1.5, 1.9, .1, 0, 3.0)], 40, 32)
    h.canopy(3.5, 9.5, 1.5, .9)
    h.box('cargo', (-7, .2, 0), (12, 4.2, 4.6), 'hull', 2, col='cargo', paint=dict(bands=[('v', .3, .34, 'accent'), ('v', .66, .7, 'accent')]))
    h.box('rail', (-7, 2.5, 0), (12, .2, 1.0), 'dark', 1)
    sym(lambda sx, t: (h.box(f'pod_{t}', (-6, -1.2, sx * 3.0), (6, 1.2, 1.2), 'trim', 1), h.engine(f'e_{t}', .3, sx * 1.8, -13, -17.5, 1.0)))


def civilian_fabricator(h):
    h.tube('core', [(11, 1.2), (9, 2.2), (-6, 2.2), (-8, 1.6)], (0, 0), 40, 28, 'hull', col='body', paint=dict(bands=[('v', .5, .54, 'accent')]))
    h.box('bay', (-1, 2.6, 0), (11, 3.0, 5.0), 'hull', 2, col='bay', paint=dict(bands=[('v', .1, .14, 'accent')], hazard=[('v', .9, 1.0)]))
    h.canopy(8, 11.5, 1.5, .7)
    for sx, t in ((1, 'r'), (-1, 'l')):
        h.box(f'gantry_{t}', (-1, 1.2, sx * 3.4), (11, .5, .5), 'dark', 2)
        h.box(f'arm_{t}', (4, 4.6, sx * 3.4), (.5, 2.6, .5), 'dark', 1)
        h.box(f'arm2_{t}', (5.3, 5.8, sx * 3.4), (2.6, .5, .5), 'dark', 1)
        h.tube(f'tank_{t}', [(-1, 1.2), (-3, 1.4), (-9, 1.4), (-10, 1.0)], (-1.2, sx * 3.6), 20, 8, 'trim', col=None, lvl=1)
        h.engine(f'e_{t}', 0.0, sx * 1.2, -8, -13, 1.0)


def logistics_hauler(h):
    h.box('frame', (0, 0, 0), (22, 1.2, 1.4), 'dark', 2, col='body')
    h.box('nose', (11.6, 0.0, 0), (2.4, 2.0, 2.4), 'hull', 2, paint=dict(bands=[('u', .4, .46, 'accent')]))
    h.box('lens', (12.9, 0.3, 0), (.2, .5, 1.2), 'glow', 1)
    for i, x in enumerate((6.0, 0.0, -6.0)):
        h.box(f'cradle{i}', (x, 0, 0), (5.2, 3.6, 3.6), 'hull', 2, col=f'cr{i}', paint=dict(bands=[('v', .1, .14, 'accent'), ('v', .86, .9, 'accent')], hazard=[('u', .9, 1.0)]))
        for sx in (1, -1): h.box(f'clamp{i}{sx}', (x, 0, sx * 2.1), (4.4, .4, .5), 'dark', 1)
    for sx, t in ((1, 'r'), (-1, 'l')):
        for k, (y, z) in enumerate(((0.9, 1.1), (-0.9, 1.1))):
            h.engine(f'e{t}{k}', y, sx * z, -11, -14.6, .6, N=20, R=8)


# ============================================================ STATIONS & STRUCTURES (axis = X)
def windows(h, n, R, x, w=1.6, hh=.5, key='win'):
    for i in range(n): h.box_rot(f'{key}{i}', (x, R, 0), (w, .08, hh), 360.0 / n * i, 'glow', 0)


def transit(h):
    h.tube('spine', [(-13, 1.4), (-11, 2.0), (11, 2.0), (13, 1.4)], (0, 0), 40, 40, 'hull', col='body', paint=dict(bands=[('v', .45, .5, 'accent')], hazard=[('v', 0, .04), ('v', .96, 1)]))
    h.torus('ring', 8.5, .9, (0, 0, 0), 'x', 64, 12, 'trim', col='ring', paint=dict(glowbands=[('v', .46, .54)]))
    for i in range(6): h.box_rot(f'spoke{i}', (0, 5.2, 0), (.8, 6.4, .6), 60 * i, 'dark', 2, col='body')
    for i in range(6): h.box_rot(f'mod{i}', (0, 8.5, 0), (3.2, 1.6, 1.7), 60 * i + 30, 'hull', 2, paint=dict(bands=[('u', .45, .5, 'accent')]))
    for x in (-11, 11):
        for i in range(4):
            h.box_rot(f'arm{x}_{i}', (x, 3.4, 0), (1.2, 4.6, 1.2), 90 * i, 'dark', 2, col='body')
            h.box_rot(f'port{x}_{i}', (x, 6.0, 0), (2.4, .9, 2.4), 90 * i, 'trim', 2, paint=dict(hazard=[('u', .85, 1.0)]))
    windows(h, 24, 9.4, 0)
    h.tube_y('mast', [(2.0, .15), (7.5, .15)], (-6, 0), 8, 3, 'trim', col=None, lvl=1)


def bastion_station(h):
    h.loft('hull', [(-13, 2.6, 2.6, 0, 0, 5), (-9, 4, 4, 0, 0, 5), (9, 4, 4, 0, 0, 5), (13, 2.6, 2.6, 0, 0, 5)], 40, 34, 'hull', col='body',
           paint=dict(bands=[('v', .3, .34, 'accent'), ('v', .66, .7, 'accent')], hazard=[('v', 0, .03), ('v', .97, 1)]), wear_u=CORN)
    h.torus('armor', 6.4, 1.5, (0, 0, 0), 'x', 56, 12, 'dark', col='ring')
    for i in range(4):
        h.box_rot(f'tower{i}', (3, 7.6, 0), (3, 2.6, 3), 90 * i + 45, 'dark', 2, col='body')
        h.box_rot(f'ttur{i}', (3, 9.3, 0), (2.2, 1.0, 2.2), 90 * i + 45, 'trim', 1)
        h.box_rot(f'tgun{i}', (5.2, 9.5, 0), (3.2, .3, .3), 90 * i + 45, 'trim', 1)
        h.box_rot(f'emit{i}', (-4, 8.4, 0), (2.6, .8, .5), 90 * i, 'glow', 1)
        h.box_rot(f'bay{i}', (0, 4.1, 0), (6, .3, 3.4), 90 * i, 'dark', 1, paint=dict(hazard=[('v', 0, .1)]))
    for x in (-14.5, 14.5): h.box(f'dock{x}', (x, 0, 0), (2.6, 3.4, 3.4), 'dark', 2, paint=dict(hazard=[('v', 0, .12)]))
    windows(h, 20, 4.05, 0, 1.4, .4, 'bw')


def refinery(h):
    for k, (y, z) in enumerate(((3, 0), (-1.5, 2.6), (-1.5, -2.6))):
        h.tube(f'tank{k}', [(11, 1.4), (10, 2.2), (-6, 2.2), (-7, 1.6)], (y, z), 36, 24, 'hull', col=f'tank{k}', paint=dict(bands=[('v', .25, .29, 'accent'), ('v', .6, .64, 'accent')]))
    h.sphere('furnace', (-10, 0, 0), 3.6, 'dark', 28, 18, 'furnace', paint=dict(bands=[('v', .45, .55, 'accent')]))
    h.tube('flue', [(-13, 1.0), (-6, 1.0)], (0, 0), 20, 6, 'trim', col='body')
    for i, x in enumerate((6, 1, -4)): h.box_rot(f'stack{i}', (x, 6.5, 0), (1.0, 6, 1.0), 120 * i, 'dark', 2, col='body')
    for i, x in enumerate((6, 1, -4)): h.box_rot(f'fl{i}', (x, 9.7, 0), (.9, .3, .9), 120 * i, 'glow', 1)
    for k in range(5): h.tube(f'pipe{k}', [(10, .18), (-10, .18)], (4.2 * np.cos(k * 1.26), 4.2 * np.sin(k * 1.26)), 8, 3, 'trim', col=None, lvl=1)
    h.box('arm', (12, -4.5, 0), (3, .8, 1.6), 'dark', 2, col='body')
    h.box('port', (13.8, -4.5, 0), (.8, 2.8, 2.8), 'trim', 2, paint=dict(hazard=[('u', .85, 1)]))
    for i in range(6): h.box_rot(f'cat{i}', (0, 3.6, 0), (14, .25, .6), 60 * i, 'trim', 1)


def research(h):
    h.sphere('lab', (0, 0, 0), 3.8, 'hull', 32, 20, 'body', paint=dict(bands=[('v', .46, .54, 'accent')]))
    h.torus('ring', 7.0, .6, (0, 0, 0), 'x', 56, 10, 'trim', col='ring', paint=dict(glowbands=[('v', .48, .52)]))
    h.tube('truss', [(-13, .5), (-4, .7), (4, .7), (13, .5)], (0, 0), 20, 30, 'dark', col='body')
    for i in range(8): h.box_rot(f'sp{i}', (0, 5.4, 0), (.4, 3.4, .4), 45 * i, 'dark', 2)
    for i, (y, z) in enumerate(((5.5, 0.0), (-2.7, 4.8), (-2.7, -4.8))):
        h.tube(f'dish{i}', [(10.0, 2.6), (10.4, 2.6)], (y, z), 28, 3, 'trim', col=None, paint=dict(bands=[('v', 0, .6, 'accent')]))
        h.box(f'dm{i}', (9.2, y, z), (1.6, .3, .3), 'dark', 2)
    for sx in (1, -1):
        h.box(f'solar{sx}', (-3, 0, sx * 11), (6, .1, 9), 'glass', 2)
        h.box(f'solarf{sx}', (-3, 0, sx * 6.4), (1, .4, .6), 'dark', 1)
    h.box('dock', (-13.8, 0, 0), (1.6, 2.6, 2.6), 'trim', 2, paint=dict(hazard=[('u', .85, 1)]))


def habitat(h):
    h.torus('ring', 10, 2.3, (0, 0, 0), 'x', 72, 14, 'hull', col='ring', paint=dict(glowbands=[('v', .2, .24), ('v', .76, .8)], bands=[('v', .46, .54, 'accent')]))
    h.tube('hub', [(-12, 1.6), (-9, 2.2), (9, 2.2), (12, 1.6)], (0, 0), 36, 32, 'trim', col='body', paint=dict(hazard=[('v', 0, .04), ('v', .96, 1)]))
    for i in range(4): h.box_rot(f'spoke{i}', (0, 5.5, 0), (1.4, 7.0, 1.4), 90 * i + 45, 'dark', 2, col='body')
    for i in range(12): h.box_rot(f'pan{i}', (0, 12.35, 0), (2.8, .15, 2.6), 30 * i, 'glass', 1)
    for x in (-12.8, 12.8): h.box(f'port{x}', (x, 0, 0), (1.4, 2.4, 2.4), 'dark', 2, paint=dict(hazard=[('u', .85, 1)]))
    windows(h, 36, 12.3, 0, 1.2, .5, 'hw')


def shipyard(h):
    for sy in (1, -1):
        for sz in (1, -1): h.box(f'beam{sy}{sz}', (0, sy * 7, sz * 7), (26, 1.0, 1.0), 'dark', 2, col=f'beam{sy}{sz}')
    for i, x in enumerate((-10, -5, 0, 5, 10)):
        for sy in (1, -1): h.box(f'ribv{i}{sy}', (x, sy * 7, 0), (.8, .8, 14.5), 'trim', 2)
        for sz in (1, -1): h.box(f'ribh{i}{sz}', (x, 0, sz * 7), (.8, 14.5, .8), 'trim', 2)
    h.loft('build', [(-9, .4, .6, 0, 0, 3), (-4, 2.0, 2.6, 0, 0, 3.4), (4, 2.6, 3.2, 0, 0, 3.4), (9, 1.0, 1.4, 0, 0, 3)], 32, 24, 'hull', col='body', paint=dict(bands=[('v', .4, .44, 'accent')]))
    h.box('keel', (0, -3.0, 0), (22, .6, 1.4), 'dark', 2, col='body')
    for sx in (1, -1):
        h.box(f'crane{sx}', (0, 8.3, sx * 7), (3, 1.2, 2.4), 'trim', 2, col='body', paint=dict(hazard=[('u', .85, 1)]))
        h.box(f'cranearm{sx}', (0, 5.0, sx * 7), (.6, 6, .6), 'dark', 1)
        h.box(f'cranehook{sx}', (0, 1.6, sx * 7), (.8, .8, .8), 'glow', 1)
    h.tube('dockspine', [(-17, 1.2), (-14, 1.8), (-13, 1.8)], (0, 0), 24, 8, 'hull', col='body', paint=dict(hazard=[('v', 0, .1)]))
    for i in range(8): h.box_rot(f'lt{i}', (-6 + 4 * (i % 4), 7.55, 7), (.4, .2, .4), 0 if i < 4 else 180, 'glow', 0)


def outpost(h):
    h.tube('hab', [(-8, 1.8), (-6, 2.6), (6, 2.6), (8, 1.8)], (0, 0), 32, 24, 'hull', col='body', paint=dict(bands=[('v', .3, .34, 'accent'), ('v', .66, .7, 'accent')]))
    for sx in (1, -1):
        h.tube(f'mod{sx}', [(-4, 1.4), (-3, 2.0), (3, 2.0), (4, 1.4)], (0, sx * 4.6), 24, 14, 'trim', col=f'mod{sx}')
        h.box(f'link{sx}', (0, 0, sx * 3.0), (2.0, 1.0, 2.2), 'dark', 2)
        h.box(f'solar{sx}', (-2, 4.2, sx * 8), (6, .1, 3.2), 'glass', 2, col=None)
    h.box('pad', (0, -4.2, 0), (14, .5, 14), 'dark', 2, col='body', paint=dict(hazard=[('u', 0, .08), ('u', .92, 1)]))
    h.tube_y('mast', [(2.6, .2), (8, .1)], (2, 0), 8, 3, 'trim', col=None)
    h.box('dish', (2, 8.2, 0), (.3, 2.2, 2.2), 'trim', 2)
    h.box('port', (9, 0, 0), (1.2, 2.2, 2.2), 'dark', 2, paint=dict(hazard=[('u', .85, 1)]))
    for i in range(6): h.box(f'crate{i}', (-4 + 3 * (i % 3), -3.6, 4 + 2.4 * (i // 3)), (1.6, 1.2, 1.4), 'hull', 0)


def mining_platform(h):
    h.sphere('hub', (0, 0, 0), 4.2, 'hull', 28, 16, 'body', paint=dict(bands=[('v', .46, .54, 'accent')]))
    h.tube_y('tower', [(-6, 1.2), (-4, 1.8), (6, 1.8), (9, .8)], (0, 0), 24, 20, 'dark', col='body')
    for i in range(4):
        a = np.pi / 2 * i + np.pi / 4; d = (np.cos(a) * .0 + .6, np.sin(a), 0); d = (0.55, np.sin(a), np.cos(a))
        pos = (5 * d[0] * .2, 3.8 * np.sin(a), 3.8 * np.cos(a))
        h.tube_at(f'arm{i}', pos, d, [(0, .55), (7, .55)], 'dark', 12, 4, 'body', 2)
        h.drill_at(f'dr{i}', (pos[0] + 7 * d[0] / np.linalg.norm(d), pos[1] + 7 * d[1] / np.linalg.norm(d), pos[2] + 7 * d[2] / np.linalg.norm(d)), d, 4.5, 1.1, .15, 4, 1)
    for k, (x, z) in enumerate(((-9, 5), (-9, -5), (-13, 0))): h.sphere(f'silo{k}', (x, -2, z), 2.6, 'trim', 20, 12, f'silo{k}', paint=dict(bands=[('v', .4, .6, 'accent')]))
    h.box('pad', (-3, -7.2, 0), (12, .5, 8), 'dark', 2, col='body', paint=dict(hazard=[('u', 0, .08), ('u', .92, 1)]))
    h.box('solar', (-2, 6, 10), (6, .1, 5), 'glass', 2)
    h.box('solar2', (-2, 6, -10), (6, .1, 5), 'glass', 2)
    h.box('beacon', (0, 9.4, 0), (.5, .5, .5), 'glow', 1)


def jump_gate(h):
    h.torus('outer', 10, 1.3, (0, 0, 0), 'x', 80, 14, 'hull', col='ring', paint=dict(glowbands=[('v', .46, .54)], bands=[('v', .2, .24, 'accent'), ('v', .76, .8, 'accent')]))
    h.torus('inner', 7.4, .5, (0, 0, 0), 'x', 64, 10, 'trim', col='ring2', paint=dict(glowbands=[('v', .3, .7)]))
    for i in range(8): h.box_rot(f'strut{i}', (0, 8.7, 0), (.9, 3.0, 1.0), 45 * i, 'dark', 2, col='body')
    h.tube('disc', [(-.1, 7.0), (.1, 7.0)], (0, 0), 48, 2, 'glow', col=None, lvl=2)
    for sx in (1, -1):
        for i in range(4):
            h.box_rot(f'pyl{sx}_{i}', (sx * 2.2, 11.8, 0), (1.6, 2.4, 1.2), 90 * i + 45, 'dark', 2, col='body', paint=dict(hazard=[('v', 0, .1)]))
    for i in range(16): h.box_rot(f'nav{i}', (0, 11.35, 0), (.5, .3, .5), 22.5 * i, 'glow', 0)


# ============================================================ PROPS
def cargo_pod_s(h):
    h.loft('body', [(-2.2, .9, .9, 0, 0, 5), (-2.0, 1.1, 1.1, 0, 0, 5), (2.0, 1.1, 1.1, 0, 0, 5), (2.2, .9, .9, 0, 0, 5)], 20, 14, 'hull', paint=dict(bands=[('v', .4, .45, 'accent')]), wear_u=CORN)
    h.box('latch', (0, 1.15, 0), (1.2, .12, .8), 'dark', 2)
    h.box('lamp', (2.25, 0, 0), (.1, .3, .5), 'glow', 2)
    for sx in (1, -1): h.box(f'rail{sx}', (0, 0, sx * 1.13), (3.6, .25, .08), 'trim', 2)


def cargo_pod_l(h):
    h.loft('body', [(-3.5, 1.4, 1.4, 0, 0, 5), (-3.2, 1.7, 1.7, 0, 0, 5), (3.2, 1.7, 1.7, 0, 0, 5), (3.5, 1.4, 1.4, 0, 0, 5)], 24, 16, 'hull', paint=dict(bands=[('v', .3, .34, 'accent'), ('v', .66, .7, 'accent')]), wear_u=CORN)
    h.box('latch', (0, 1.75, 0), (2.0, .14, 1.2), 'dark', 2)
    h.box('lamp', (3.55, 0, 0), (.1, .4, .7), 'glow', 2)
    for sx in (1, -1):
        h.box(f'rail{sx}', (0, 0, sx * 1.73), (6.2, .3, .1), 'trim', 2)
        h.box(f'rib{sx}', (0, 1.0, sx * 1.2), (5.8, .12, .12), 'dark', 1)


def cargo_pod_sealed(h):
    h.tube('body', [(-3, 1.1), (-2.6, 1.4), (2.6, 1.4), (3, 1.1)], (0, 0), 28, 14, 'hull', col='body', paint=dict(hazard=[('v', .44, .56)], bands=[('v', .1, .14, 'accent'), ('v', .86, .9, 'accent')]))
    h.box('valve', (0, 1.5, 0), (.8, .3, .8), 'dark', 2)
    h.box('lamp', (3.05, 0, 0), (.1, .5, .5), 'glow', 2)
    h.box('lamp2', (-3.05, 0, 0), (.1, .5, .5), 'glow', 2)


def claim_beacon(h):
    h.tube_y('mast', [(-1.5, .25), (1.8, .15)], (0, 0), 14, 6, 'dark', col='body')
    for i in range(3): h.box_rot(f'leg{i}', (0, -1.9, 0), (.2, 1.6, .2), 120 * i, 'trim', 2)
    for i in range(3): h.box_rot(f'foot{i}', (0, -2.7, .0), (.6, .12, .6), 120 * i, 'dark', 2)
    h.sphere('dome', (0, 2.2, 0), .5, 'glow', 16, 8, None)
    h.box('fin', (.2, .6, 0), (.1, 1.4, 1.6), 'glass', 2)
    h.box('band', (0, 0.0, 0), (.9, .18, .9), 'accent', 2, paint=dict(hazard=[('u', 0, 1)]))
    h.tube_y('ant', [(2.7, .03), (4.0, .03)], (0, 0), 6, 3, 'trim', col=None, lvl=1)


# ============================================================ DEBRIS (512 textures)
def debris_plate(h):
    h.box('p', (0, 0, 0), (4.0, .25, 2.6), 'hull', 2, col='body', paint=dict(bands=[('v', 0, .12, 'accent')]))
    h.box('r', (0.4, .25, .3), (2.8, .2, .15), 'dark', 2)
    h.box('r2', (-0.6, .25, -.6), (.2, .3, 1.4), 'dark', 2)
    h.tube('b', [(-2.0, .06), (2.0, .06)], (.2, 1.3), 8, 3, 'trim', col=None)


def debris_strut(h):
    h.box('s', (0, 0, 0), (7.0, .35, .35), 'dark', 2, col='body')
    h.box('f1', (-3.3, 0, 0), (.4, 1.2, 1.2), 'trim', 2)
    h.box('f2', (1.2, .2, 0), (.2, .8, .9), 'hull', 2)
    h.tube('c', [(-1, .08), (3.4, .08)], (.4, .3), 8, 3, 'trim', col=None)


def debris_tank(h):
    h.tube('t', [(-1.8, .7), (-1.6, 1.0), (1.4, 1.0), (1.8, .6)], (0, 0), 20, 10, 'hull', col='body', paint=dict(bands=[('v', .4, .5, 'accent')]))
    h.box('c', (1.7, .4, .3), (.6, .7, .3), 'dark', 2)


def debris_chunk(h):
    h.loft('c', [(-2, .6, .9, 0, 0, 2.6), (-.5, 1.3, 1.8, .1, 0, 3.4), (1, 1.0, 1.5, -.1, .2, 3.0), (2.2, .4, .5, 0, 0, 2.4)], 16, 10, 'hull', paint=dict(bands=[('v', .3, .4, 'accent')]), wear_u=CORN)
    h.box('f', (.5, 1.2, .3), (1.2, .12, .8), 'dark', 2)


def debris_panel(h):
    h.loft('c', [(-2.6, .08, 1.0, 0, 0, 5), (2.6, .12, 1.2, 0, .2, 5)], 16, 8, 'hull', paint=dict(bands=[('v', .1, .2, 'accent')]), wear_u=CORN)
    h.box('r', (0, .2, 0), (4.6, .12, .12), 'dark', 2)
    h.box('r2', (-1.2, .2, .5), (.12, .12, 1.0), 'dark', 2)


# ============================================================ ANOMALY MODELS
def derelict_wreck(h):
    # broken hull: forward section + two drifting pieces + plates
    h.loft('fwd', [(12, .1, .2, 0, 0, 2), (8, .9, 1.1, 0, 0, 3.4), (2, 1.5, 1.9, .1, 0, 3.6), (-3, 1.6, 2.1, .1, 0, 3.6)], 40, 30, 'hull', caps=(True, False) if False else (True, True),
           paint=dict(bands=[('v', .5, .54, 'accent')]), wear_u=CORN)
    h.canopy(2, 8, 1.6, .9)
    h.loft('mid', [(-6, 1.5, 2.1, .6, .8, 3.6), (-10, 1.7, 2.3, .5, .9, 3.6), (-14, 1.6, 2.2, .3, .9, 3.4)], 36, 20, 'hull', col='mid', paint=dict(bands=[('v', .5, .56, 'accent')]), wear_u=CORN)
    h.delta('wing', 1, 4, -4, -2, 2.0, 7.0, .32, -.4, N=14, R=10)
    h.delta('wingb', -1, -8, -16, -15, 2.0, 6.0, .3, -2.4, N=14, R=10)
    h.tube('eng', [(-14.5, .6), (-17, .95), (-20, 1.0), (-21.5, .8)], (-.5, -2.6), 20, 8, 'engine', col='eng')
    h.tube('strut', [(-3, .12), (-6, .12)], (1.5, 1.0), 8, 3, 'dark', col=None, lvl=1)
    h.box('plate1', (-20, 2.2, 4), (4, .25, 2.4), 'trim', 1)
    h.box('plate2', (-4, 3.2, -4), (3, .2, 2.0), 'hull', 1)
    h.box('beacon', (3, 2.4, 0), (.4, .25, .4), 'glow', 2)
    h.box('lamp2', (-12, 2.0, .9), (.3, .25, .3), 'glow', 1)


def gravity_well(h):
    h.sphere('core', (0, 0, 0), 2.4, 'dark', 28, 18, 'body')
    for i, (R, r, tilt) in enumerate(((5.0, .18, ('z', 0)), (6.6, .22, ('z', 18)), (8.4, .16, ('x', 12)))):
        h.torus(f'ring{i}', R, r, (0, 0, 0), 'y', 80, 8, 'glow', col=None, tilt=tilt, paint=dict(glowbands=[('v', .25, .75)]))
    for i in range(12):
        a = np.pi * 2 / 12 * i
        h.tube_at(f'jet{i}', (0, 0, 0), (np.cos(a) * .5, .0, np.sin(a) * .5 + .0001), [(2.4, .08), (4.2, .02)], 'glow', 8, 3, None, 1)
    h.tube('axis', [(-5, .1), (5, .1)], (0, 0), 8, 3, 'glow', col=None, lvl=1)


def ion_storm(h):
    h.sphere('core', (0, 0, 0), 1.6, 'glow', 24, 14, 'body')
    rng = np.random.default_rng(5)
    for i in range(18):
        d = rng.normal(size=3); d /= np.linalg.norm(d)
        h.tube_at(f'bolt{i}', d * 1.4, d, [(0, .22), (rng.uniform(4, 8), .02)], 'glow', 8, 3, None, 1 if i > 9 else 2)
    for i in range(10):
        d = rng.normal(size=3); d /= np.linalg.norm(d)
        h.crystal(f'shard{i}', d * 3.2, d, rng.uniform(1.5, 3.0), .3, 'dark', 1)


def signal_source(h):
    h.tube_y('mast', [(-4, .5), (-2, .7), (5, .45), (7, .2)], (0, 0), 20, 14, 'dark', col='body', paint=dict(hazard=[('v', 0, .12)]))
    for i, y in enumerate((-1.0, 1.8, 4.4)):
        h.torus(f'ring{i}', 1.8 + i * .9, .14, (0, y, 0), 'y', 48, 8, 'glow', col=None, paint=dict(glowbands=[('v', .3, .7)]))
    for i in range(4):
        h.box_rot(f'dish{i}', (-1.0, 0.0, 2.4), (.2, 2.0, 2.0), 90 * i, 'trim', 2)
        h.box_rot(f'feed{i}', (-1.0, 0.0, 1.0), (.1, .1, 1.6), 90 * i, 'dark', 1)
    h.box('base', (0, -4.4, 0), (4, .6, 4), 'dark', 2, col='body', paint=dict(hazard=[('u', 0, .08)]))
    h.sphere('lamp', (0, 7.5, 0), .5, 'glow', 16, 8, None)


def crystal_bloom(h):
    h.loft('base', [(-3, .8, 1.0, 0, 0, 2.6), (-1, 1.8, 2.3, .1, 0, 3.0), (2, 1.4, 1.9, -.1, 0, 3.0), (3.4, .6, .7, 0, 0, 2.6)], 24, 14, 'hull', paint=dict(bands=[('v', .3, .4, 'accent')]))
    rng = np.random.default_rng(11)
    for i in range(22):
        d = rng.normal(size=3); d[1] = abs(d[1]) + .3; d /= np.linalg.norm(d)
        L = rng.uniform(2.5, 7.0)
        h.crystal(f'cr{i}', d * 1.0 + np.array([0, .6, 0]), d, L, rng.uniform(.22, .55), 'glow', 1 if i > 12 else 2)


def spatial_rift(h):
    h.tube('disc', [(-.06, 4.0), (.06, 4.0)], (0, 0), 40, 2, 'glow', col=None)
    rng = np.random.default_rng(21)
    for i in range(16):
        a = np.pi * 2 / 16 * i
        L = rng.uniform(3.0, 7.0)
        d = np.array([rng.uniform(-.25, .25), np.cos(a), np.sin(a)])
        h.tube_at(f'sh{i}', d * 3.6, d, [(0, .5), (.4 * L, .35), (L, .03)], 'dark', 8, 4, None, 2, paint=dict(bands=[('v', 0, .2, 'accent')]))
    for i in range(8):
        a = np.pi * 2 / 8 * i + .3
        d = np.array([.0, np.cos(a), np.sin(a)])
        h.tube_at(f'ed{i}', d * 4.0, d, [(0, .12), (2.0, .02)], 'glow', 8, 3, None, 1)
    h.torus('lip', 4.1, .15, (0, 0, 0), 'x', 64, 8, 'glow', col=None, paint=dict(glowbands=[('v', .25, .75)]))
