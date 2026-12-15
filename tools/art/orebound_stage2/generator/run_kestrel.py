import time, json, os, numpy as np
from lib import *
import kestrel, palettes, preview
from PIL import Image
OUT = '/home/claude/out/models'; os.makedirs(OUT, exist_ok=True); os.makedirs('/home/claude/out/preview', exist_ok=True)
t0 = time.time()
isl = [kestrel.build(l) for l in range(3)]
_, c = center_islands(isl[0])
isl = [[i.transformed(None, -c) for i in lst] for lst in isl]
sizes = {i.key: i.size for i in isl[0]}
lay = Layout(sizes, 2048, pad=4)
print('layout D px/m', round(lay.D, 1), 'time', round(time.time() - t0, 1))
noise = make_noise(2048, 11)
maps = paint_atlas(isl[0], lay, palettes.CONCORD, noise, seed=3)
print('painted', round(time.time() - t0, 1))
meshes = [build_mesh(l, lay) for l in isl]
col = kestrel.collision(isl[0])
stats = {}
for li, m in enumerate(meshes):
    stats[f'lod{li}'] = dict(tris=int(len(m['T'])), verts=int(len(m['P'])), manifold=manifold_report(m['P'], m['T']))
print(json.dumps(stats))
for li, m in enumerate(meshes):
    for name, ang in (('3q', (35, 25)), ('top', (0, 89)), ('side', (0, 0)), ('front', (90, 0))):
        pass
views = [(35, 25), (-60, 20), (0, 85), (0, 0)]
ims = [preview.render(meshes[0], maps['basecolor'], y, p) for y, p in views]
preview.sheet(ims, 2, 520).save('/home/claude/out/preview/kestrel_concord_lod0.png')
ims = [preview.render(meshes[l], maps['basecolor'], 35, 25) for l in range(3)]
preview.sheet(ims, 3, 520).save('/home/claude/out/preview/kestrel_lods.png')
import pickle
pickle.dump(dict(isl=isl, lay=lay, maps=maps, meshes=meshes, col=col, stats=stats), open('/home/claude/out/kestrel.pkl', 'wb'))
print('done', round(time.time() - t0, 1), 'UV', uv_report(isl[0], lay))
