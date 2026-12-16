import os, json, numpy as np
from lib import *
import asteroid, kestrel, preview
R = '/home/claude/out/orebound_slice'
FAM = {
 'silicate': dict(dark=(0.30,0.27,0.24), light=(0.55,0.50,0.43), rust=(0.45,0.33,0.20), metal=(0.70,0.68,0.60), fleck=0.84, rough=0.85, lump=0.30,
                  V={'a':(30,(1.2,.8,.9),5),'b':(46,(1.0,.9,1.1),7),'c':(62,(1.3,.85,.85),9)}),
 'carbonaceous': dict(dark=(0.035,0.035,0.04), light=(0.11,0.10,0.10), rust=(0.12,0.09,0.06), metal=(0.30,0.30,0.32), fleck=0.88, rough=0.93, lump=0.50, detail=0.09,
                  V={'a':(26,(1.0,.85,1.0),6),'b':(42,(1.15,.9,.8),8),'c':(58,(.9,1.0,1.25),10)}),
 'icy': dict(dark=(0.55,0.62,0.68), light=(0.86,0.90,0.95), rust=(0.42,0.46,0.50), metal=(0.95,0.97,1.0), fleck=0.70, rough=0.40, lump=0.18, detail=0.03,
                  V={'a':(24,(1.0,.9,.95),4),'b':(38,(1.1,.85,1.0),6),'c':(52,(.95,1.0,1.2),8)}),
 'crystalline': dict(dark=(0.18,0.14,0.28), light=(0.45,0.36,0.62), rust=(0.30,0.50,0.62), metal=(0.80,0.72,1.0), fleck=0.70, rough=0.50, lump=0.28, facet=0.7,
                  emit=dict(kind='glint', color=(0.40,0.30,0.90), thr=0.82), V={'a':(20,(1.0,.8,1.0),3),'b':(34,(1.2,.85,.9),4),'c':(48,(.9,1.0,1.3),5)}),
 'exotic': dict(dark=(0.05,0.07,0.08), light=(0.14,0.20,0.20), rust=(0.10,0.22,0.22), metal=(0.55,0.90,0.90), fleck=0.86, rough=0.70, lump=0.30,
                  emit=dict(kind='vein', color=(0.20,1.0,0.80), freq=4.0), V={'a':(22,(1.1,.8,.9),5),'b':(36,(1.0,.9,1.1),6),'c':(50,(1.25,.85,.9),7)}),
}
info = {}
for fam, F in FAM.items():
    for v, (Rr, sc, nc) in F['V'].items():
        seed = (abs(hash(fam)) % 400) * 3 + ord(v)
        cfg = {k: x for k, x in F.items() if k != 'V'}
        cfg.update(R=Rr, scale=sc, seed=seed, off=np.array([seed * .37, seed * .11, seed * .23]), craters=asteroid.make_craters(seed, nc))
        isl = asteroid.build(cfg, 20); isl, c = center_islands(isl)
        lay = Layout({i.key: i.size for i in isl}, 1024, 4)
        maps = asteroid.paint(isl, cfg, lay); mesh = build_mesh(isl, lay)
        pts = np.vstack([i.P for i in isl]); V_, T_ = convex_hull_mesh(kestrel.fps(pts, 96)); ext = pts.max(0) - pts.min(0)
        name = f'{fam}_{v}'
        meta = dict(id=name, kind='asteroid', family=fam, variant=v, units='m', bounds_m=[round(float(x), 1) for x in ext], forward='+X', up='+Y', right='+Z')
        nb = write_glb(f'{R}/models/asteroids/{name}.glb', [dict(name=name, **mesh, textured=True, extras=dict(lod=0)), dict(name=f'{name}_col-convcolonly', P=V_, N=None, UV=None, T=T_, textured=False)], maps, name, dict(orebound=meta), f'{name}_rock')
        info[name] = dict(tris=int(len(mesh['T'])), verts=int(len(mesh['P'])), tex=1024, glb_bytes=nb, bounds=meta['bounds_m'], collision_tris=int(len(T_)), manifold=manifold_report(mesh['P'], mesh['T']), uv=uv_report(isl, lay), family=fam, variant=v)
        preview.render(mesh, maps['basecolor'], 35, 20, 300).save(f'/home/claude/out/aprev/{name}.png')
        print(name, info[name]['tris'], info[name]['manifold']['open_edges'], info[name]['manifold']['nonmanifold_edges'], info[name]['uv']['overlapping_pairs'], info[name]['uv']['texel_density_px_per_m'], flush=True)
json.dump(info, open('/home/claude/out/ast_info.json', 'w'), indent=1)
from PIL import Image
names = list(info)
sh = Image.new('RGB', (5 * 300, 3 * 300), (10, 14, 24))
for n, nm in enumerate(names): sh.paste(Image.open(f'/home/claude/out/aprev/{nm}.png'), ((n // 3) * 300, (n % 3) * 300))
sh.save('/home/claude/out/aprev/sheet_asteroids.png')
