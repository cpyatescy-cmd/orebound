import os, json, pickle, numpy as np
from lib import *
import asteroid, buoy, palettes, preview, kestrel
R = '/home/claude/out/orebound_slice'
for d in ('models/asteroids', 'models/props', 'textures/ferrous', 'textures/nav_buoy', 'previews'): os.makedirs(f'{R}/{d}', exist_ok=True)
info = {}
# ---- ferrous family, 3 variants
VAR = {'a': dict(R=28, scale=(1.0, 0.8, 0.9), seed=101, nc=5), 'b': dict(R=40, scale=(1.25, 0.85, 0.8), seed=202, nc=7), 'c': dict(R=55, scale=(0.9, 1.0, 1.35), seed=303, nc=9)}
prev = []
for v, p in VAR.items():
    cfg = dict(R=p['R'], scale=p['scale'], seed=p['seed'], off=np.array([p['seed'] * 0.37, p['seed'] * 0.11, p['seed'] * 0.23]),
               craters=make_c if (make_c := None) else asteroid.make_craters(p['seed'], p['nc']),
               dark=(0.12, 0.11, 0.105), light=(0.27, 0.24, 0.22), rust=(0.30, 0.16, 0.09), metal=(0.58, 0.58, 0.60), fleck=0.74)
    isl = asteroid.build(cfg, 20)
    isl, c = center_islands(isl)
    lay = Layout({i.key: i.size for i in isl}, 1024, pad=4)
    maps = asteroid.paint(isl, cfg, lay)
    mesh = build_mesh(isl, lay)
    pts = np.vstack([i.P for i in isl])
    V_, T_ = convex_hull_mesh(fps_pts := kestrel.fps(pts, 96))
    name = f'ferrous_{v}'
    ext = pts.max(0) - pts.min(0)
    nb = write_glb(f'{R}/models/asteroids/{name}.glb',
                   [dict(name=name, **mesh, textured=True, extras=dict(lod=0)), dict(name=f'{name}_col-convcolonly', P=V_, N=None, UV=None, T=T_, textured=False)],
                   maps, name, dict(orebound=dict(id=name, kind='asteroid', family='ferrous', variant=v, units='m', bounds_m=[round(float(x), 1) for x in ext],
                                                    forward='+X', up='+Y', right='+Z')), f'{name}_rock')
    for k, arr in maps.items(): save_png(arr, f'{R}/textures/ferrous/{name}_{k}.png')
    info[name] = dict(tris=int(len(mesh['T'])), verts=int(len(mesh['P'])), tex=1024, glb_bytes=nb, bounds=[round(float(x), 1) for x in ext],
                      collision_tris=int(len(T_)), manifold=manifold_report(mesh['P'], mesh['T']), uv=uv_report(isl, lay))
    prev.append(preview.render(mesh, maps['basecolor'], 35, 20, 520))
    prev.append(preview.render(mesh, maps['basecolor'], 215, -15, 520))
preview.sheet(prev, 2, 520).save(f'{R}/previews/ferrous_family.png')
# ---- nav buoy
isl = buoy.build()
isl, c = center_islands(isl)
lay = Layout({i.key: i.size for i in isl}, 1024, pad=4)
maps = paint_atlas(isl, lay, palettes.NEUTRAL, make_noise(1024, 5), seed=9)
mesh = build_mesh(isl, lay)
pts = np.vstack([i.P for i in isl])
V_, T_ = convex_hull_mesh(kestrel.fps(pts, 48))
ext = pts.max(0) - pts.min(0)
nb = write_glb(f'{R}/models/props/nav_buoy.glb', [dict(name='nav_buoy', **mesh, textured=True), dict(name='nav_buoy_col-convcolonly', P=V_, N=None, UV=None, T=T_, textured=False)],
               maps, 'nav_buoy', dict(orebound=dict(id='nav_buoy', kind='prop', units='m', bounds_m=[round(float(x), 2) for x in ext], forward='+X', up='+Y', right='+Z')), 'nav_buoy_mat')
for k, arr in maps.items(): save_png(arr, f'{R}/textures/nav_buoy/nav_buoy_{k}.png')
info['nav_buoy'] = dict(tris=int(len(mesh['T'])), verts=int(len(mesh['P'])), tex=1024, glb_bytes=nb, bounds=[round(float(x), 2) for x in ext],
                        collision_tris=int(len(T_)), manifold=manifold_report(mesh['P'], mesh['T']), uv=uv_report(isl, lay))
preview.sheet([preview.render(mesh, maps['basecolor'], 35, 20, 520), preview.render(mesh, maps['basecolor'], 120, 10, 520)], 2, 520).save(f'{R}/previews/nav_buoy.png')
json.dump(info, open('/home/claude/out/rest_info.json', 'w'), indent=1)
print(json.dumps(info))
