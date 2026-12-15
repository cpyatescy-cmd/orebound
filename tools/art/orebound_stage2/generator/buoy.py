from lib import *

def build():
    M = rotmat('z', 90)
    up = lambda isl: [i.transformed(M) for i in isl]
    isl = []
    isl += up(tube('spindle/s', 'dark', -1.4, 1.6, [(-1.4, .20), (1.6, .20)], N=16, rings=6, paint=dict(hazard=[('v', 0.30, 0.46)])))
    isl += up(tube('base/s', 'dark', -1.4, -0.8, [(-1.9, .55), (-1.3, .45), (-0.8, .22)], N=16, rings=5))
    isl += up(tube('lamp/s', 'glow', 1.6, 2.15, [(1.6, .23), (1.8, .30), (2.0, .25), (2.15, .10)], N=16, rings=6))
    isl += torus('ring/s', 'trim', 1.0, 0.08, center=(0, 0.2, 0), N=36, M=8)
    for sx, tag in ((1, 'p'), (-1, 'n')):
        isl += box(f'strutx_{tag}/b', 'dark', (sx * 0.58, 0.2, 0), (1.0, 0.07, 0.07))
        isl += box(f'strutz_{tag}/b', 'dark', (0, 0.2, sx * 0.58), (0.07, 0.07, 1.0))
        isl += box(f'podx_{tag}/b', 'accent', (sx * 1.02, 0.2, 0), (0.3, 0.26, 0.3), paint=dict(hazard=[('v', 0.0, 0.2)]))
        isl += box(f'podz_{tag}/b', 'accent', (0, 0.2, sx * 1.02), (0.3, 0.26, 0.3), paint=dict(hazard=[('v', 0.0, 0.2)]))
    isl += box('mast/b', 'trim', (0, 2.55, 0), (0.04, 0.8, 0.04))
    return isl
