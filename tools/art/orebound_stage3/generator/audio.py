"""Procedural interactive-audio set for Orebound. Mono SFX, 48 kHz / 16-bit WAV + Vorbis OGG. Loops are seamless by construction."""
import numpy as np, os, json, subprocess, soundfile as sf, pyloudnorm as pyln
from scipy.signal import resample_poly, butter, sosfilt
SR = 48000
R = '/home/claude/out/orebound_slice/audio'
os.makedirs(R + '/loops', exist_ok=True); os.makedirs(R + '/oneshots', exist_ok=True)
def sstep(a, b, x):
    t = np.clip((x - a) / (b - a + 1e-12), 0, 1); return t * t * (3 - 2 * t)
def tt(d): return np.arange(int(round(d * SR))) / SR
def snoise(d, lo, hi, seed, slope=0.0):
    n = int(round(d * SR)); X = np.fft.rfft(np.random.default_rng(seed).normal(size=n)); f = np.fft.rfftfreq(n, 1 / SR)
    g = sstep(lo * 0.7, lo, f) * (1 - sstep(hi, hi * 1.3, f)) * ((f + 50) / 1000.0) ** slope
    y = np.fft.irfft(X * g, n); return y / (np.abs(y).max() + 1e-9)
def bp(x, lo, hi, order=4):
    return sosfilt(butter(order, [lo, hi], btype='band', fs=SR, output='sos'), x)
def hp(x, f): return sosfilt(butter(4, f, btype='high', fs=SR, output='sos'), x)
def lp(x, f): return sosfilt(butter(4, f, btype='low', fs=SR, output='sos'), x)
def dec(t, tau, atk=0.002): return np.minimum(1, t / atk) * np.exp(-t / tau)
def place(buf, x, at):
    i = int(at * SR); buf[i:i + len(x)] += x[:len(buf) - i]; return buf

# ---------------- loops (durations chosen so every sinusoid has an integer number of cycles)
def engine_idle():
    d = 4.0; t = tt(d); f0 = 55.0
    s = sum((1.0 / k) * np.sin(2 * np.pi * f0 * k * t + k) for k in range(1, 7)) * (1 + 0.15 * np.sin(2 * np.pi * 2 * t))
    return 0.5 * s / np.abs(s).max() + 0.6 * snoise(d, 35, 220, 1, slope=-1.0)
def engine_thrust():
    d = 4.0; t = tt(d)
    s = 0.5 * np.sin(2 * np.pi * 110 * t) + 0.3 * np.sin(2 * np.pi * 220 * t + 1) + 0.2 * np.sin(2 * np.pi * 330 * t + 2)
    return 0.35 * s + 0.9 * snoise(d, 180, 3200, 2, slope=-0.6) * (1 + 0.12 * np.sin(2 * np.pi * 3 * t))
def mining_beam_loop():
    d = 3.0; t = tt(d)
    s = np.sin(2 * np.pi * 420 * t + 1.8 * np.sin(2 * np.pi * 7 * t)) * 0.6 + 0.25 * np.sin(2 * np.pi * 840 * t + 0.9 * np.sin(2 * np.pi * 14 * t))
    return (s + 0.35 * snoise(d, 2000, 7000, 3)) * (0.8 + 0.2 * np.sin(2 * np.pi * 12 * t))
def space_ambience():
    d = 12.0; t = tt(d); out = []
    for ch, sd in enumerate((4, 5)):
        s = 0.6 * np.sin(2 * np.pi * 41.0 * t + ch) + 0.4 * np.sin(2 * np.pi * 61.5 * t + 2 * ch) + 0.25 * np.sin(2 * np.pi * 82.5 * t)
        s = s * (0.75 + 0.25 * np.sin(2 * np.pi * (2 / d) * t + ch)) + 0.7 * snoise(d, 30, 420, sd, slope=-1.2) * (0.7 + 0.3 * np.sin(2 * np.pi * (1 / d) * t))
        out.append(s)
    return np.stack(out, 1)
# ---------------- one-shots
def mining_start():
    t = tt(0.6); ph = 2 * np.pi * np.cumsum(200 + 220 * sstep(0, 0.45, t)) / SR
    return (0.7 * np.sin(ph) + 0.3 * hp(snoise(0.6, 1500, 8000, 6), 1500) * dec(t, 0.12, 0.005)) * np.minimum(1, t / 0.03) * (1 - sstep(0.5, 0.6, t))
def mining_stop():
    t = tt(0.5); ph = 2 * np.pi * np.cumsum(420 - 280 * sstep(0, 0.4, t)) / SR
    return (0.7 * np.sin(ph) + 0.2 * snoise(0.5, 1000, 5000, 7)) * np.exp(-t / 0.18)
def ore_break():
    b = np.zeros(int(0.9 * SR)); t = tt(0.9)
    b += 0.9 * hp(snoise(0.9, 600, 9000, 8), 600) * dec(t, 0.09, 0.0008) + 0.8 * np.sin(2 * np.pi * 70 * t) * dec(t, 0.12, 0.002)
    rng = np.random.default_rng(9)
    for at in np.sort(rng.uniform(0.05, 0.6, 7)):
        tc = tt(0.08); place(b, 0.3 * bp(snoise(0.08, 800, 6000, int(at * 1000)), 900, 5000) * dec(tc, 0.015, 0.0005), at)
    return b
def dock_clamp():
    b = np.zeros(int(1.3 * SR))
    for at, g in ((0.0, 1.0), (0.38, 0.8)):
        t = tt(0.9); thud = np.sin(2 * np.pi * 85 * t) * dec(t, 0.12)
        met = sum(a * np.sin(2 * np.pi * f * t) for a, f in ((0.5, 380), (0.35, 970), (0.25, 1650), (0.15, 2430))) * dec(t, 0.22)
        place(b, g * (thud + 0.35 * met + 0.4 * hp(snoise(0.9, 800, 9000, int(at * 10 + 11)), 800) * dec(t, 0.03)), at)
    t = tt(0.5); place(b, 0.25 * bp(snoise(0.5, 2500, 9000, 12), 2500, 9000) * np.minimum(1, t / 0.05) * (1 - sstep(0.3, 0.5, t)), 0.7)
    return b
def pickup():
    t = tt(0.7); s = 0.0
    for at, f in ((0.0, 659.3), (0.12, 987.8)):
        tc = t[t >= at] - at; x = np.sin(2 * np.pi * f * tc + 1.2 * np.sin(2 * np.pi * 2 * f * tc) * np.exp(-tc / 0.1)) * dec(tc, 0.25, 0.004)
        s = s + np.pad(x, (len(t) - len(x), 0)) if False else s + np.concatenate([np.zeros(len(t) - len(tc)), x])
    return s
def ui_confirm():
    t = tt(0.25); f = 880 + 440 * sstep(0.0, 0.08, t)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * dec(t, 0.08, 0.003) * (1 - sstep(0.2, 0.25, t))
def ui_warning():
    t = tt(0.6); s = np.zeros_like(t)
    for at in (0.0, 0.3):
        tc = t[t >= at] - at; x = lp(np.sign(np.sin(2 * np.pi * 740 * tc)) , 2500) * np.minimum(1, tc / 0.01) * (1 - sstep(0.17, 0.2, tc)); s[len(t) - len(tc):] += x[:len(tc)] if False else 0
        s[int(at * SR):int(at * SR) + len(x)] += x[:len(t) - int(at * SR)]
    return s
def hull_impact():
    t = tt(0.9)
    return 0.9 * np.sin(2 * np.pi * (60 - 20 * t / 0.9) * t) * dec(t, 0.2, 0.002) + 0.7 * bp(snoise(0.9, 200, 5000, 14), 200, 5000) * dec(t, 0.1, 0.001)
LOOPS = dict(engine_idle_loop=(engine_idle, 'engine stem, crossfade on thrust 0..1 (layer 0)'),
             engine_thrust_loop=(engine_thrust, 'engine stem, crossfade on thrust 0..1 (layer 1)'),
             mining_beam_loop=(mining_beam_loop, 'looped while the beam is active; pitch_scale tracks heat'),
             space_ambience_loop=(space_ambience, 'stereo bed, 12 s'))
ONE = dict(mining_beam_start=mining_start, mining_beam_stop=mining_stop, ore_chunk_break=ore_break, docking_clamp_engage=dock_clamp,
           cargo_pod_pickup=pickup, ui_confirm=ui_confirm, ui_warning=ui_warning, hull_impact=hull_impact)
def tp(x): return float(np.abs(resample_poly(x, 4, 1, axis=0)).max())
def master(x, loop):
    meter = pyln.Meter(SR); dur = len(x) / SR
    if dur >= 0.5:
        L = meter.integrated_loudness(x); target = -16.0 if loop else -18.0
        x = x * 10 ** ((target - L) / 20)
    else:
        x = x / np.abs(x).max() * 10 ** (-3 / 20)
    p = tp(x); lim = 10 ** (-1.0 / 20)
    if p > lim: x = x * lim / p
    return x
def run():
    rep = {}
    rng = np.random.default_rng(0)
    for name, (fn, note) in LOOPS.items():
        x = master(fn().astype(np.float64), True)
        L = pyln.Meter(SR).integrated_loudness(x)
        seam = float(np.mean(np.abs(x[0] - x[-1])))
        rep[name] = dict(kind='loop', seconds=round(len(x) / SR, 2), channels=1 if x.ndim == 1 else 2, lufs=round(L, 1), true_peak_dbtp=round(20 * np.log10(tp(x)), 2), seam_jump=round(seam, 4), note=note)
        sf.write(f'{R}/loops/{name}.wav', x, SR, subtype='PCM_16')
    for name, fn in ONE.items():
        x = master(fn().astype(np.float64), False)
        x = x + (rng.random(len(x)) - rng.random(len(x))) / 32768.0 * 0.5  # TPDF dither
        L = pyln.Meter(SR).integrated_loudness(x) if len(x) / SR >= 0.5 else None
        rep[name] = dict(kind='oneshot', seconds=round(len(x) / SR, 2), channels=1, lufs=None if L is None else round(L, 1), true_peak_dbtp=round(20 * np.log10(tp(x)), 2))
        sf.write(f'{R}/oneshots/{name}.wav', x, SR, subtype='PCM_16')
    for sub in ('loops', 'oneshots'):
        for fn in sorted(os.listdir(f'{R}/{sub}')):
            if fn.endswith('.wav'):
                subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f'{R}/{sub}/{fn}', '-c:a', 'libvorbis', '-q:a', '5', f'{R}/{sub}/{fn[:-4]}.ogg'], check=True)
    json.dump(rep, open('/home/claude/out/audio_info.json', 'w'), indent=1)
    return rep
if __name__ == '__main__':
    for k, v in run().items(): print(k, v)
