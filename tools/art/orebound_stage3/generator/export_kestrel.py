import pickle, os, json, numpy as np
from lib import *
import palettes, preview
R = '/home/claude/out/orebound_slice'
for d in ('models/hulls', 'textures/kestrel', 'previews'): os.makedirs(f'{R}/{d}', exist_ok=True)
D = pickle.load(open('/home/claude/out/kestrel.pkl', 'rb'))
isl, lay, maps, meshes, col, stats = D['isl'], D['lay'], D['maps'], D['meshes'], D['col'], D['stats']
RANGES = [(0, 120), (120, 400), (400, 1200)]
glb_meshes = []
for li, m in enumerate(meshes):
    glb_meshes.append(dict(name=f'kestrel_LOD{li}', **m, textured=True,
                           extras=dict(lod=li, tris=stats[f'lod{li}']['tris'], visibility_range_begin=RANGES[li][0], visibility_range_end=RANGES[li][1])))
ctris = {}
for name, (V, T) in col.items():
    glb_meshes.append(dict(name=f'kestrel_col_{name}-convcolonly', P=V, N=None, UV=None, T=T, textured=False))
    ctris[name] = int(len(T))
allp = np.vstack([i.P for i in isl[0]])
ext = allp.max(0) - allp.min(0)
extras = dict(orebound=dict(id='kestrel', kind='player_hull', size_class='S', faction_livery='concord',
                            forward='+X', up='+Y', right='+Z', units='m', bounds_m=[round(float(x), 2) for x in ext], lods=3))
nbytes = write_glb(f'{R}/models/hulls/kestrel.glb', glb_meshes, maps, 'kestrel', extras, 'kestrel_concord')
for k, v in maps.items(): save_png(v, f'{R}/textures/kestrel/kestrel_{k}.png')
# faction palette tests (same layout, same seed => identical UVs; base colour + emissive differ)
noise = make_noise(2048, 11)
ims = [preview.render(meshes[0], maps['basecolor'], 35, 25)]
for name, pal in (('freeholder', palettes.FREEHOLDER), ('syndicate', palettes.SYNDICATE)):
    mp = paint_atlas(isl[0], lay, pal, noise, seed=3)
    save_png(mp['basecolor'], f'{R}/textures/kestrel/kestrel_{name}_basecolor.png')
    save_png(mp['emissive'], f'{R}/textures/kestrel/kestrel_{name}_emissive.png')
    save_png(mp['orm'], f'{R}/textures/kestrel/kestrel_{name}_orm.png')
    save_png(mp['normal'], f'{R}/textures/kestrel/kestrel_{name}_normal.png')
    ims.append(preview.render(meshes[0], mp['basecolor'], 35, 25))
preview.sheet(ims, 3, 520).save(f'{R}/previews/kestrel_palette_test.png')
ims = [preview.render(meshes[l], maps['basecolor'], 35, 25) for l in range(3)]
preview.sheet(ims, 3, 520).save(f'{R}/previews/kestrel_lods.png')
preview.sheet([preview.render(meshes[0], maps['basecolor'], y, p) for y, p in [(35, 25), (-60, 20), (0, 85), (0, 0)]], 2, 520).save(f'{R}/previews/kestrel_concord_views.png')
Image.fromarray(maps['basecolor']).resize((1024, 1024)).save(f'{R}/previews/kestrel_atlas_basecolor_1k.png')
info = dict(glb_bytes=nbytes, bounds=extras['orebound']['bounds_m'], stats=stats, collision_tris=ctris, uv=uv_report(isl[0], lay))
json.dump(info, open('/home/claude/out/kestrel_info.json', 'w'), indent=1)
print(json.dumps(info))
