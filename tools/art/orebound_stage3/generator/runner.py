import os, json, math, time, numpy as np
from lib import *
import palettes, preview, kestrel
from designs2 import HB2
R = '/home/claude/out/orebound_slice'
for d in ('ships', 'stations', 'structures', 'props', 'debris', 'anomalies'): os.makedirs(f'{R}/models/{d}', exist_ok=True)
os.makedirs('/home/claude/out/ainfo', exist_ok=True); os.makedirs('/home/claude/out/aprev', exist_ok=True)
_noise = {}
def noise(res):
    if res not in _noise: _noise[res] = make_noise(res, 11 + res % 7)
    return _noise[res]
PALNAME = {id(palettes.CONCORD): 'concord', id(palettes.FREEHOLDER): 'freeholder', id(palettes.SYNDICATE): 'syndicate', id(palettes.PIRATE): 'pirate', id(palettes.NEUTRAL): 'neutral', id(palettes.EXOTIC): 'exotic'}
QL = (1.0, 0.68, 0.42)

def col_hulls(isl0, cols):
    out = {}
    for g, parts in cols.items():
        pts = np.vstack([i.P for i in isl0 if i.part in parts])
        if g.startswith('ring'):
            ang = np.arctan2(pts[:, 2], pts[:, 1])
            for k in range(8):
                m = (ang >= -np.pi + k * np.pi / 4) & (ang < -np.pi + (k + 1) * np.pi / 4)
                if m.sum() >= 8: out[f'{g}{k}'] = convex_hull_mesh(kestrel.fps(pts[m], 40))
        elif len(pts) >= 8:
            out[g] = convex_hull_mesh(kestrel.fps(pts, 64))
    if not out:
        pts = np.vstack([i.P for i in isl0]); out['body'] = convex_hull_mesh(kestrel.fps(pts, 64))
    return out

def process(sp):
    t0 = time.time()
    hid, fn, nlod = sp['id'], sp['fn'], sp.get('nlod', 3)
    lo_t, hi_t = sp['tri']; target = lo_t + 0.55 * (hi_t - lo_t)
    def build(lod, q):
        h = HB2(lod, q); fn(h); h.done(0); return h
    tris = lambda h: sum(len(i.T) for i in h.isl)
    lo, hi = 0.2, 8.0
    for _ in range(13):
        mid = math.sqrt(lo * hi)
        if tris(build(0, mid)) <= target: lo = mid
        else: hi = mid
    q = lo
    hs = [build(l, q * QL[l]) for l in range(nlod)]
    allp = np.vstack([i.P for i in hs[0].isl]); ext0 = np.ptp(allp, axis=0)
    ref = ext0[0] if sp['scale'] == 'x' else ext0.max()
    k = sp['val'] / ref
    isl = [[Island(i.key, i.zone, i.P * k, i.T, i.UV, (i.size[0] * k, i.size[1] * k), i.wear, i.wear_u, i.paint) for i in h.isl] for h in hs]
    allp = np.vstack([i.P for i in isl[0]]); mn, mx = allp.min(0), allp.max(0)
    c = (mn + mx) / 2
    if sp.get('center', 'bbox') == 'axis': c = np.array([c[0], 0.0, 0.0])
    isl = [[i.transformed(None, -c) for i in lst] for lst in isl]
    res = sp['tex']
    lay = Layout({i.key: i.size for i in isl[0]}, res, 4 if res >= 1024 else 2)
    maps = paint_atlas(isl[0], lay, sp['pal'], noise(res), seed=abs(hash(hid)) % 997 + 1, detail=True)
    meshes = [build_mesh(l, lay) for l in isl]
    cols = col_hulls(isl[0], hs[0].cols)
    st = {f'lod{l}': dict(tris=int(len(m['T'])), verts=int(len(m['P'])), manifold=manifold_report(m['P'], m['T'])) for l, m in enumerate(meshes)}
    allp = np.vstack([i.P for i in isl[0]]); ext = allp.max(0) - allp.min(0)
    lm = sp.get('lod_mult', (5, 16.7, 50)); base = sp['val'] if sp['scale'] == 'x' else float(ext.max())
    rng = [(0, lm[0] * base), (lm[0] * base, lm[1] * base), (lm[1] * base, lm[2] * base)]
    gm = []
    for l, m in enumerate(meshes):
        nm = hid if nlod == 1 else f'{hid}_LOD{l}'
        ex = dict(lod=l, tris=st[f'lod{l}']['tris'])
        if nlod > 1: ex.update(visibility_range_begin=round(rng[l][0], 1), visibility_range_end=round(rng[l][1], 1))
        gm.append(dict(name=nm, **m, textured=True, extras=ex))
    for g, (V, T) in cols.items(): gm.append(dict(name=f'{hid}_col_{g}-convcolonly', P=V, N=None, UV=None, T=T, textured=False))
    meta = dict(id=hid, display_name=sp['name'], kind=sp['kind'], category=sp['cat'], size_class=sp.get('size'), units='m', forward='+X', up='+Y', right='+Z',
                bounds_m=[round(float(x), 2) for x in ext], lods=nlod, livery=PALNAME[id(sp['pal'])], docking_axis='+X' if sp['cat'] in ('stations', 'structures') else None)
    nb = write_glb(f"{R}/models/{sp['cat']}/{hid}.glb", gm, maps, hid, dict(orebound=meta), f'{hid}_mat')
    uvr = np.vstack([m['UV'] for m in meshes])
    info = dict(meta, glb=f"models/{sp['cat']}/{hid}.glb", glb_bytes=nb, tex=res, scale_k=round(float(k), 3), stats=st, collision={g: int(len(T)) for g, (V, T) in cols.items()},
                uv=uv_report(isl[0], lay), uv_minmax=[round(float(uvr.min()), 4), round(float(uvr.max()), 4)], tri_range=[lo_t, hi_t], lod0_in_range=bool(lo_t <= st['lod0']['tris'] <= hi_t),
                role=sp.get('role'), note=sp.get('note'))
    json.dump(info, open(f'/home/claude/out/ainfo/{hid}.json', 'w'), indent=1)
    preview.render(meshes[0], maps['basecolor'], 35, 25, 420).save(f'/home/claude/out/aprev/{hid}.png')
    print(hid, 'tris', [st[f'lod{l}']['tris'] for l in range(nlod)], 'inrange', info['lod0_in_range'], 'open', sum(s['manifold']['open_edges'] for s in st.values()),
          'nonman', sum(s['manifold']['nonmanifold_edges'] for s in st.values()), 'uvov', info['uv']['overlapping_pairs'], 'px/m', info['uv']['texel_density_px_per_m'], 'cols', len(cols), 'sec', round(time.time() - t0, 1), flush=True)
    return info
