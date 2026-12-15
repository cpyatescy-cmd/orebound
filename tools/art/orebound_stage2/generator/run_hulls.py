import sys, os, json, time, math, numpy as np
from lib import *
import hulls, palettes, preview, kestrel
R = '/home/claude/out/orebound_slice'
os.makedirs(f'{R}/models/hulls', exist_ok=True); os.makedirs('/home/claude/out/hinfo', exist_ok=True); os.makedirs('/home/claude/out/hprev', exist_ok=True)
C, F, S = palettes.CONCORD, palettes.FREEHOLDER, palettes.SYNDICATE
SPEC = dict(
    wayfarer=('Wayfarer Courier', 'M', 'general', C, 'Mid-size general courier with more mounts, cargo and power.'),
    odyssey=('Odyssey Long-Range', 'L', 'general', C, 'Large long-haul explorer for core-to-frontier runs.'),
    sovereign=('Sovereign Flagship', 'XL', 'general', C, 'Iridium-armoured capital command ship combining mining, hauling and firepower.'),
    wraith=('Wraith Interceptor', 'S', 'combat', S, 'Slim, overpowered fast interceptor.'),
    vanguard=('Vanguard Gunship', 'M', 'combat', C, 'Medium combat hull with multiple weapon mounts and reinforced shields.'),
    bastion=('Bastion Line Cruiser', 'L', 'combat', C, 'Large frontline cruiser with heavy shields and broadside mounts.'),
    dreadnought=('Dreadnought Command', 'XL', 'combat', C, 'Capital combat hull with spinal mounts and fleet-grade shields.'),
    mule=('Mule Cargo Runner', 'S', 'hauling', F, 'Small, cheap light cargo runner built around one oversized hold.'),
    hauler=('Bastion Hauler', 'M', 'hauling', C, 'Slow, tough containerised freighter for long trade runs.'),
    freighter=('Freeholder Freighter', 'L', 'hauling', F, 'Large multi-bay freight hull with long-range fuel systems.'),
    leviathan=('Leviathan Bulk Carrier', 'XL', 'hauling', F, 'Capital bulk carrier measured in station storage, not cargo pods.'),
    prospector_scout=('Prospector Scout', 'S', 'mining', C, 'Light prospecting hull with fast scans and a focused cutting head.'),
    prospector=('Prospector Mk II', 'M', 'mining', F, 'Reinforced mining hull with a carbide drill nose and expanded ore bay.'),
    excavator=('Excavator Industrial', 'L', 'mining', F, 'Large industrial miner built around multiple cutting heads and ore bays.'),
    motherlode=('Motherlode Platform', 'XL', 'mining', F, 'Capital mining platform with a spinal extraction array and huge ore hold.'))
TRI = dict(S=(8000, 14000), M=(12000, 20000), L=(20000, 32000), XL=(30000, 48000))
LEN = dict(S=24.0, M=36.0, L=52.5, XL=75.0); VIEW = dict(S=3.2, M=4.8, L=7.0, XL=10.0)
QL = (1.0, 0.68, 0.42)
noise = make_noise(2048, 11)

def build(hid, lod, q):
    h = hulls.HB(lod, q); hulls.DESIGNS[hid](h); h.done(0); return h
def tris(h): return sum(len(i.T) for i in h.isl)

for hid in sys.argv[1:]:
    t0 = time.time()
    name, sz, grp, pal, role = SPEC[hid]
    lo_t, hi_t = TRI[sz]; target = lo_t + 0.55 * (hi_t - lo_t)
    lo, hi = 0.3, 6.0
    for _ in range(13):
        mid = math.sqrt(lo * hi)
        if tris(build(hid, 0, mid)) <= target: lo = mid
        else: hi = mid
    q = lo
    hs = [build(hid, l, q * QL[l]) for l in range(3)]
    ref = hs[0].raw_len
    L = [hulls.finalize(h, LEN[sz], ref) for h in hs]
    isl = [x[0] for x in L]; k = L[0][1]
    _, c = center_islands(isl[0])
    isl = [[i.transformed(None, -c) for i in lst] for lst in isl]
    lay = Layout({i.key: i.size for i in isl[0]}, 2048, 4)
    maps = paint_atlas(isl[0], lay, pal, noise, seed=abs(hash(hid)) % 997 + 1)
    meshes = [build_mesh(l, lay) for l in isl]
    cols = {}
    for g, parts in hs[0].cols.items():
        pts = np.vstack([i.P for i in isl[0] if i.part in parts])
        if len(pts) >= 8: cols[g] = convex_hull_mesh(kestrel.fps(pts, 64))
    st = {f'lod{l}': dict(tris=int(len(m['T'])), verts=int(len(m['P'])), manifold=manifold_report(m['P'], m['T'])) for l, m in enumerate(meshes)}
    allp = np.vstack([i.P for i in isl[0]]); ext = allp.max(0) - allp.min(0)
    rng = [(0, 5 * LEN[sz]), (5 * LEN[sz], 16.7 * LEN[sz]), (16.7 * LEN[sz], 50 * LEN[sz])]
    gm = [dict(name=f'{hid}_LOD{l}', **m, textured=True, extras=dict(lod=l, tris=st[f'lod{l}']['tris'], visibility_range_begin=round(rng[l][0], 1), visibility_range_end=round(rng[l][1], 1))) for l, m in enumerate(meshes)]
    for g, (V, T) in cols.items(): gm.append(dict(name=f'{hid}_col_{g}-convcolonly', P=V, N=None, UV=None, T=T, textured=False))
    ex = dict(orebound=dict(id=hid, display_name=name, kind='player_hull', size_class=sz, role_group=grp, role=role, units='m', forward='+X', up='+Y', right='+Z',
                            bounds_m=[round(float(x), 2) for x in ext], length_m=LEN[sz], lods=3, relative_view_length=VIEW[sz]))
    nb = write_glb(f'{R}/models/hulls/{hid}.glb', gm, maps, hid, ex, f'{hid}_mat')
    uvr = np.vstack([m['UV'] for m in meshes])
    info = dict(id=hid, display_name=name, size=sz, group=grp, role=role, livery={id(C): 'concord', id(F): 'freeholder', id(S): 'syndicate'}[id(pal)], length_m=LEN[sz], bounds=[round(float(x), 2) for x in ext],
                scale_k=round(k, 3), q=round(q, 3), stats=st, collision={g: int(len(T)) for g, (V, T) in cols.items()}, glb_bytes=nb,
                uv=uv_report(isl[0], lay), uv_minmax=[round(float(uvr.min()), 4), round(float(uvr.max()), 4)], tri_range=[lo_t, hi_t],
                lod0_in_range=bool(lo_t <= st['lod0']['tris'] <= hi_t))
    json.dump(info, open(f'/home/claude/out/hinfo/{hid}.json', 'w'), indent=1)
    preview.render(meshes[0], maps['basecolor'], 35, 25, 420).save(f'/home/claude/out/hprev/{hid}_3q.png')
    preview.render(meshes[0], maps['basecolor'], 0, 85, 420).save(f'/home/claude/out/hprev/{hid}_top.png')
    print(hid, sz, 'tris', [st[f'lod{l}']['tris'] for l in range(3)], 'inrange', info['lod0_in_range'], 'open', [st[f'lod{l}']['manifold']['open_edges'] for l in range(3)],
          'nonman', [st[f'lod{l}']['manifold']['nonmanifold_edges'] for l in range(3)], 'uv_overlap', info['uv']['overlapping_pairs'], 'px/m', info['uv']['texel_density_px_per_m'],
          'cols', len(cols), 'sec', round(time.time() - t0, 1), flush=True)
