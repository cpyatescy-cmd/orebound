import os, json, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from lib import fbm2, sstep, write_glb, rotmat
R = '/home/claude/out/orebound_slice'
os.makedirs(f'{R}/textures/vfx', exist_ok=True)
info = {}
def save(name, rgba, blend, note, frames=None):
    a = (np.clip(rgba, 0, 1) * 255 + .5).astype(np.uint8)
    Image.fromarray(a, 'RGBA').save(f'{R}/textures/vfx/{name}.png', compress_level=6)
    info[name] = dict(file=f'textures/vfx/{name}.png', size=list(a.shape[1::-1]), blend=blend, note=note, frames=frames)
def grid(n, m=None):
    m = m or n; y, x = np.mgrid[0:m, 0:n]; return (x + .5) / n * 2 - 1, (y + .5) / m * 2 - 1
def rgba(rgb, a): return np.concatenate([np.broadcast_to(np.asarray(rgb, np.float32), a.shape + (3,)), a[..., None]], -1)
def ramp(t, stops):
    t = np.clip(t, 0, 1); out = np.zeros(t.shape + (3,), np.float32)
    ps = [s[0] for s in stops]
    for c in range(3): out[..., c] = np.interp(t, ps, [s[1][c] for s in stops])
    return out
N = 512
x, y = grid(N); r = np.hypot(x, y); n1 = fbm2(N, 6, 3, 4); n2 = fbm2(N, 6, 4, 8)
# 1 engine plume (nozzle at top, flows down)
v = (y + 1) / 2; w = .08 + .5 * v ** .7
core = np.exp(-(x / w) ** 2 * 2.2) * (1 - v) ** 1.6 * (.75 + .5 * n1)
save('vfx_engine_plume', np.concatenate([ramp(core, [(0, (.1, .3, 1)), (.5, (.4, .8, 1)), (1, (1, 1, 1))]), np.clip(core, 0, 1)[..., None]], -1), 'additive', 'thruster plume, nozzle at top; tint in shader')
# 2 soft glow
g = np.exp(-(r * 2.2) ** 2); save('vfx_soft_glow', rgba((1, 1, 1), g), 'additive', 'radial glow for engines, lamps, beacons')
# 3 beam core (horizontal strip)
xs, ys = grid(512, 128); b = np.exp(-(ys / .22) ** 2 * 3) * (.8 + .4 * fbm2(512, 5, 7, 8)[:128]); e = sstep(1, .85, np.abs(xs))
save('vfx_beam_core', np.concatenate([ramp(np.exp(-(ys / .1) ** 2 * 3), [(0, (.1, .6, 1)), (1, (1, 1, 1))]), np.clip(b * e, 0, 1)[..., None]], -1), 'additive', 'mining/laser beam strip 512x128, tile along length')
# 4 spark burst
ang = np.arctan2(y, x); rays = (np.abs(np.sin(ang * 9 + 3 * n1)) ** 18) * np.exp(-r * 2.5) + np.exp(-(r * 5) ** 2)
save('vfx_spark_burst', rgba((1, .85, .5), np.clip(rays, 0, 1)), 'additive', 'impact sparks')
# 5 explosion flipbook 4x4
F = 256; fx, fy = grid(F); fr = np.hypot(fx, fy); fb = fbm2(F, 6, 9, 4); fb2 = fbm2(F, 6, 10, 8)
sheet = np.zeros((1024, 1024, 4), np.float32)
for k in range(16):
    t = k / 15; rad = .25 + .7 * t ** .6; body = sstep(1, 0, fr / rad + (fb - .5) * .9); heat = np.clip(body * (1 - t) * 1.4 + (fb2 - .5) * .3, 0, 1)
    smoke = body * t
    col = ramp(heat, [(0, (.12, .1, .1)), (.35, (.9, .25, .05)), (.7, (1, .75, .3)), (1, (1, 1, .9))])
    a = np.clip(body * (1 - .85 * t ** 2.2), 0, 1)
    sheet[(k // 4) * F:(k // 4 + 1) * F, (k % 4) * F:(k % 4 + 1) * F] = np.concatenate([col, a[..., None]], -1)
save('vfx_explosion_flipbook_4x4', sheet, 'alpha blend or additive', '16 frames, row-major, 256 px each', frames=dict(h=4, v=4, count=16))
# 6/7 puffs
for nm, col, note in (('vfx_smoke_puff', (.35, .35, .38), 'RCS/damage smoke'), ('vfx_dust_puff', (.55, .48, .4), 'ore dust / debris impact')):
    a = np.clip(sstep(1, .15, r + (n1 - .5) * .7) * (.55 + .45 * n2), 0, 1); save(nm, rgba(col, a * .85), 'alpha blend', note)
# 8 shield ripple with hex cells
hx = np.abs(np.sin(x * 26) * np.sin((x * .5 + y * .866) * 26) * np.sin((x * .5 - y * .866) * 26)) ** .3
ring = np.exp(-((r - .78) / .06) ** 2) + .25 * np.exp(-((r - .55) / .12) ** 2)
save('vfx_shield_ripple', rgba((.35, .85, 1), np.clip((ring * (.4 + .9 * (1 - hx)) + .12 * sstep(.95, .7, r) * (1 - hx)), 0, 1)), 'additive', 'shield hit ripple; animate radius/UV scroll')
# 9 scan ring
save('vfx_scan_ring', rgba((.4, 1, .8), np.clip(np.exp(-((r - .85) / .03) ** 2) + .2 * np.exp(-((r - .85) / .2) ** 2), 0, 1) * sstep(1, .9, r)), 'additive', 'scanner pulse ring')
# 10 lens star
star = np.exp(-(x * 40) ** 2) * np.exp(-np.abs(y) * 2.4) + np.exp(-(y * 40) ** 2) * np.exp(-np.abs(x) * 2.4) + np.exp(-(r * 6) ** 2)
save('vfx_lens_star', rgba((1, .95, .85), np.clip(star, 0, 1)), 'additive', 'star flare / glint')
# 11 jump swirl
sp = .5 + .5 * np.sin(ang * 3 + r * 14 - 0); sw = np.clip(sp * np.exp(-r * 1.6) * (.6 + .6 * n1) * sstep(1, .85, r), 0, 1)
save('vfx_jump_swirl', np.concatenate([ramp(sw, [(0, (.2, .1, .8)), (.6, (.3, .7, 1)), (1, (1, 1, 1))]), sw[..., None]], -1), 'additive', 'jump gate event horizon; rotate in shader')
# 12 nebula dust atlas 2x2
M = 512; mx, my = grid(M); mr = np.hypot(mx, my); at = np.zeros((1024, 1024, 4), np.float32)
tints = [((.35, .45, .85)), ((.55, .35, .8)), ((.3, .6, .7)), ((.7, .45, .55))]
for k in range(4):
    nz = fbm2(M, 7, 30 + k, 3); a = np.clip(sstep(1, .1, mr * (.8 + .5 * nz)) * (nz * 1.3 - .25), 0, 1) * .75
    c = ramp(nz, [(0, np.array(tints[k]) * .35), (1, np.array(tints[k]))])
    at[(k // 2) * M:(k // 2 + 1) * M, (k % 2) * M:(k % 2 + 1) * M] = np.concatenate([c, a[..., None]], -1)
save('vfx_nebula_dust_atlas', at, 'alpha blend', '2x2 cloud variants used by anomaly_dust_nebula', frames=dict(h=2, v=2, count=4))
# 13 ion arc atlas 2x2
arc = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0)); rng = np.random.default_rng(3)
for k in range(4):
    lay = Image.new('L', (512, 512), 0); d = ImageDraw.Draw(lay); pts = [(40, 256)]
    for i in range(1, 14): pts.append((40 + i * 33, 256 + rng.normal(0, 38) * (1 if i < 13 else .1)))
    d.line(pts, fill=255, width=3)
    for _ in range(3):
        j = rng.integers(3, 11); bx, by = pts[j]; q = [(bx, by)]
        for i in range(5): q.append((q[-1][0] + 30, q[-1][1] + rng.normal(0, 30)))
        d.line(q, fill=200, width=2)
    a = np.asarray(lay, np.float32) / 255; a = np.clip(gaussian_filter(a, 1) * 1.5 + gaussian_filter(a, 6) * 2.2, 0, 1)
    cell = rgba((.6, .85, 1), a); cell[..., :3] = np.clip(cell[..., :3] + a[..., None] ** 3, 0, 1)
    arc.paste(Image.fromarray((cell * 255).astype(np.uint8), 'RGBA'), ((k % 2) * 512, (k // 2) * 512))
arc.save(f'{R}/textures/vfx/vfx_ion_arc_atlas.png'); info['vfx_ion_arc_atlas'] = dict(file='textures/vfx/vfx_ion_arc_atlas.png', size=[1024, 1024], blend='additive', note='2x2 lightning arcs for ion storm', frames=dict(h=2, v=2, count=4))

# ---- anomaly_dust_nebula: intersecting alpha cards using the atlas
rng = np.random.default_rng(8); P, UV, T, NN = [], [], [], []
for i in range(10):
    s = rng.uniform(140, 230); cx, cy = (i % 4) % 2, (i % 4) // 2
    q = np.array([[-s / 2, -s / 2, 0], [s / 2, -s / 2, 0], [s / 2, s / 2, 0], [-s / 2, s / 2, 0]])
    Rm = rotmat('x', rng.uniform(0, 180)) @ rotmat('y', rng.uniform(0, 180)) @ rotmat('z', rng.uniform(0, 180))
    q = q @ Rm.T + rng.uniform(-110, 110, 3) * np.array([1, .45, 1])
    n = Rm @ np.array([0, 0, 1.0]); m = 0.006
    uv = np.array([[cx * .5 + m, cy * .5 + .5 - m], [cx * .5 + .5 - m, cy * .5 + .5 - m], [cx * .5 + .5 - m, cy * .5 + m], [cx * .5 + m, cy * .5 + m]])
    b = len(P); P += list(q); UV += list(uv); NN += [n] * 4; T += [[b, b + 1, b + 2], [b, b + 2, b + 3]]
P, UV, NN, T = np.array(P), np.array(UV), np.array(NN), np.array(T)
maps = dict(basecolor=(np.clip(at, 0, 1) * 255).astype(np.uint8), normal=np.tile(np.array([128, 128, 255], np.uint8), (4, 4, 1)), orm=np.tile(np.array([255, 255, 0], np.uint8), (4, 4, 1)))
ext = P.max(0) - P.min(0)
nb = write_glb(f'{R}/models/anomalies/anomaly_dust_nebula.glb', [dict(name='anomaly_dust_nebula', P=P, N=NN, UV=UV, T=T, textured=True, extras=dict(lod=0, cards=10))], maps, 'anomaly_dust_nebula',
               dict(orebound=dict(id='anomaly_dust_nebula', display_name='Dust Nebula', kind='anomaly', category='anomalies', units='m', bounds_m=[round(float(v), 1) for v in ext], vfx_cards=True, note='10 double-sided alpha-blend cards; not a closed mesh by design')),
               'dust_nebula_mat', mat_opts=dict(alphaMode='BLEND', doubleSided=True))
info['anomaly_dust_nebula'] = dict(glb='models/anomalies/anomaly_dust_nebula.glb', glb_bytes=nb, tris=int(len(T)), bounds=[round(float(v), 1) for v in ext], tex=1024)
json.dump(info, open('/home/claude/out/vfx_info.json', 'w'), indent=1)
print(len(info), 'vfx entries; nebula bytes', nb)
