"""Full audio set, part 2 (new loops, beds, music stems, one-shots). Same mastering rules as audio.py."""
import numpy as np, os, json, subprocess, soundfile as sf, pyloudnorm as pyln
from audio import SR, sstep, tt, snoise, bp, hp, lp, dec, tp
R = '/home/claude/out/orebound_slice/audio'
for d in ('loops', 'oneshots', 'beds', 'music'): os.makedirs(f'{R}/{d}', exist_ok=True)
rng = np.random.default_rng(42)
def pw(buf, x, at):  # place with wrap-around (seamless loops)
    n = len(buf); i = int(at * SR) % n; m = min(len(x), n)
    idx = (i + np.arange(m)) % n; buf[idx] += x[:m]; return buf
def sin(f, t, ph=0): return np.sin(2 * np.pi * f * t + ph)
def noiseb(d, lo, hi, seed, slope=0.0): return snoise(d, lo, hi, seed, slope)
def clank(f0=300, dur=.5, g=1.0):
    t = tt(dur); return g * (sum(a * sin(f0 * m, t) for a, m in ((.6, 1), (.4, 2.76), (.3, 5.4), (.2, 8.9))) * dec(t, dur * .3) + .4 * hp(noiseb(dur, 600, 8000, int(f0)), 600) * dec(t, .02))
def thump(f=60, dur=.4, g=1.0): t = tt(dur); return g * sin(f * (1 + .6 * np.exp(-t / .05)), t) * dec(t, dur * .3, .001)
def ping(f, dur=.6, g=1.0): t = tt(dur); return g * (sin(f, t) + .3 * sin(2 * f, t)) * dec(t, dur * .3, .003)
def sweep(f0, f1, dur, curve=1.0): t = tt(dur); f = f0 + (f1 - f0) * (t / dur) ** curve; return np.sin(2 * np.pi * np.cumsum(f) / SR)
# ---------------- engine class loops (4 s)
def eng_idle(f0):
    t = tt(4.0); s = sum((1.0 / k) * sin(f0 * k, t, k) for k in range(1, 7)) * (1 + .15 * sin(2, t))
    return .5 * s / np.abs(s).max() + .6 * noiseb(4.0, f0 * .6, f0 * 4.5, int(f0), -1.0)
def eng_thrust(f0):
    t = tt(4.0); s = .5 * sin(2 * f0, t) + .3 * sin(4 * f0, t, 1) + .2 * sin(6 * f0, t, 2)
    return .35 * s + .9 * noiseb(4.0, f0 * 2.2, f0 * 30, int(f0) + 5, -.6) * (1 + .12 * sin(3, t))
LOOPS = {}
for cls, f0 in (('m', 44.0), ('l', 33.0), ('xl', 22.0)):
    LOOPS[f'engine_idle_loop_{cls}'] = (lambda f=f0: eng_idle(f), -16, 'engine stem layer 0 for class ' + cls.upper())
    LOOPS[f'engine_thrust_loop_{cls}'] = (lambda f=f0: eng_thrust(f * 2.0), -16, 'engine stem layer 1 for class ' + cls.upper())
def refinery_machine():
    d = 6.0; t = tt(d); b = .5 * sin(60, t) + .3 * sin(120, t, 1) + .5 * noiseb(d, 60, 600, 31, -1)
    for k in range(12): pw(b, .8 * lp(noiseb(.25, 100, 900, 40 + k), 600) * dec(tt(.25), .08, .004), k * .5)
    return b
def fabricator():
    d = 4.0; t = tt(d); return .4 * sin(600 + 40 * sin(1, t) * 1, t) * (.6 + .4 * sin(4, t)) + .3 * sin(1200, t) * (.5 + .5 * sin(2, t)) + .3 * noiseb(d, 1500, 6000, 51) * (.5 + .5 * sin(8, t))
def conveyor():
    d = 4.0; t = tt(d); b = .25 * sin(70, t) + .3 * noiseb(d, 80, 500, 61)
    for k in range(32): pw(b, .6 * clank(900, .06, .5), k * .125)
    return b
def jump_hum():
    d = 8.0; t = tt(d); return sum(a * sin(f, t, i) for i, (f, a) in enumerate(((110, .5), (165, .4), (220, .3), (330, .2)))) * (.7 + .3 * sin(.25, t)) + .4 * noiseb(d, 300, 4000, 71, -.5) * (.6 + .4 * sin(.125, t))
def scanner():
    d = 4.0; t = tt(d); f = 600 + 500 * (.5 + .5 * np.sin(2 * np.pi * .5 * t)); return .5 * np.sin(2 * np.pi * np.cumsum(f) / SR) * (.6 + .4 * sin(2, t)) + .1 * noiseb(d, 2000, 7000, 81)
def alarm():
    d = 2.0; t = tt(d); f = np.where(t < 1, 440.0, 330.0); ph = np.cumsum(2 * np.pi * f / SR); s = lp(np.sign(np.sin(ph)) * .6 + np.sin(ph) * .4, 2200); g = np.minimum(1, ((t % 1) / .01)) * (1 - sstep(.9, 1.0, t % 1)); return s * g
def shield_hum():
    d = 4.0; t = tt(d); return .5 * sin(220, t) + .5 * sin(222, t) + .3 * sin(440, t) * (.5 + .5 * sin(.5, t)) + .2 * noiseb(d, 800, 5000, 91)
def beacon_pulse():
    b = np.zeros(int(4 * SR))
    for k in range(4): pw(b, ping(1200, .5), k * 1.0)
    return b + .08 * noiseb(4.0, 200, 1000, 101)
LOOPS.update(refinery_machine_loop=(refinery_machine, -16, 'machine bed'), fabricator_loop=(fabricator, -16, 'fabricator servo loop'), conveyor_loop=(conveyor, -16, 'conveyor loop'),
             jump_gate_hum_loop=(jump_hum, -16, 'gate hum, charge layer'), scanner_loop=(scanner, -16, 'scan sweep loop'), alarm_red_loop=(alarm, -16, 'red alert klaxon'),
             shield_hum_loop=(shield_hum, -18, 'shield idle'), claim_beacon_pulse_loop=(beacon_pulse, -18, 'beacon ping every 1 s'))
# ---------------- beds (stereo, 16 s or 8 s, -20 LUFS)
def bed(d, drones, nz, events=(), lfo=(.25, .3), seed=0):
    t = tt(d); out = []
    for ch in (0, 1):
        s = sum(a * sin(f, t, i + ch * 1.7) for i, (f, a) in enumerate(drones)) * (1 - lfo[1] + lfo[1] * (.5 + .5 * np.sin(2 * np.pi * lfo[0] * t + ch)))
        for (lo, hi, a) in nz: s = s + a * noiseb(d, lo, hi, seed + ch * 13 + int(lo), -1.0)
        for ev, times, g in events:
            for at in times: pw(s, g * ev(), at + ch * .013)
        out.append(s)
    return np.stack(out, 1)
BEDS = {
 'station_transit_bed': (lambda: bed(16, [(60, .5), (90, .3), (120, .2)], [(200, 1500, .3)], [(lambda: ping(880, 1.0, .15) + ping(660, 1.0, .1), [3.0, 10.5], 1)], seed=1), 'transit hub hum + soft PA tones'),
 'station_bastion_bed': (lambda: bed(16, [(40, .6), (60, .4), (80, .3)], [(100, 700, .25)], [(lambda: thump(50, .5), [i * 2.0 for i in range(8)], .8), (lambda: ping(520, 1.2, .12), [9.0], 1)], (.125, .4), 2), 'armoured station: heavy hum + heartbeat pulse'),
 'station_refinery_bed': (lambda: bed(16, [(50, .5), (75, .35)], [(80, 900, .45), (3000, 9000, .06)], [(lambda: clank(260, .6), [1.5, 5.25, 9.0, 13.75], .5), (lambda: hp(noiseb(1.2, 2000, 9000, 4), 2000) * dec(tt(1.2), .5, .1), [3.0, 11.0], .25)], seed=3), 'refinery: rumble, clanks, steam'),
 'station_research_bed': (lambda: bed(16, [(55, .3), (220, .1), (330, .08), (440, .06)], [(2000, 8000, .02)], [(lambda: ping(1760, .8, .1), [2.0, 6.5, 12.25], 1), (lambda: ping(1320, .6, .07), [4.5, 9.5], 1)], seed=4), 'research: quiet hum + glints'),
 'station_habitat_bed': (lambda: bed(16, [(70, .4), (105, .3)], [(300, 3000, .25)], [], (.0625, .5), 5), 'habitat: warm hum + air'),
 'station_shipyard_bed': (lambda: bed(16, [(45, .5), (67.5, .3)], [(100, 800, .25), (3000, 8000, .04)], [(lambda: clank(420, .4), [i * 1.0 + .0 for i in (1, 2.5, 4, 7, 8.5, 11, 13, 14.5)], .4)], seed=6), 'shipyard: hammering + hum'),
 'anomaly_derelict_bed': (lambda: bed(8, [(33, .5), (49.5, .3)], [(60, 500, .2)], [(lambda: clank(180, .9), [1.0, 5.5], .35)], seed=7), 'derelict: creaks + low hum'),
 'anomaly_gravity_well_bed': (lambda: bed(8, [(27.5, .7), (41.25, .4)], [(40, 400, .5)], [], (.5, .6), 8), 'gravity well: deep swirl'),
 'anomaly_ion_storm_bed': (lambda: bed(8, [(80, .15)], [(2000, 9000, .35)], [(lambda: hp(noiseb(.05, 1500, 9000, 5), 1500) * dec(tt(.05), .01, .0005), list(np.round(np.sort(rng.uniform(0, 8, 40)), 3)), .9)], (2, .3), 9), 'ion storm: hiss + crackle'),
 'anomaly_signal_source_bed': (lambda: bed(8, [(110, .2)], [(300, 1200, .08)], [(lambda: .5 * np.sign(sin(800, tt(.12))) * lp(np.ones(int(.12 * SR)), 3000), [0, .5, 1.5, 2, 4, 4.25, 4.5, 6], .35), (lambda: ping(1200, .3, .3), [1.0, 5.0], 1)], seed=10), 'signal source: digital pulses'),
 'anomaly_crystal_bloom_bed': (lambda: bed(8, [(1320, .1), (1760, .08), (2640, .05), (55, .3)], [(3000, 9000, .03)], [(lambda: ping(2093, 1.5, .15), [.5, 2.75, 5.0, 6.5], 1)], (3, .5), 11), 'crystal bloom: shimmering chimes'),
 'anomaly_spatial_rift_bed': (lambda: bed(8, [(55, .5), (110.5, .25)], [(200, 3000, .4)], [], (.75, .6), 12), 'spatial rift: tearing drone'),
 'anomaly_dust_nebula_bed': (lambda: bed(8, [(65, .12)], [(100, 800, .45)], [], (.125, .6), 13), 'dust nebula: wind hush'),
}
# ---------------- music stems (16 s @ 120 BPM = 32 beats, stereo, -18 LUFS)
def music_explore():
    t = tt(16); L = []
    for ch in (0, 1):
        s = sum(a * sin(f, t, i + ch * .9) for i, (f, a) in enumerate(((110, .5), (165, .4), (220, .35), (247.5, .25), (330, .2), (495, .1)))) * (.6 + .4 * np.sin(2 * np.pi * (1 / 16) * t + ch))
        for k in range(8): pw(s, ping(660 * (1.5 if k % 3 else 1), 2.0, .12), k * 2.0 + ch * .01)
        L.append(s)
    return np.stack(L, 1)
def music_tension():
    t = tt(16); s = .6 * sin(55, t) + .4 * sin(82.5, t) + .3 * sin(110, t) * (.5 + .5 * np.sin(2 * np.pi * 2 * t)); b = np.zeros(len(t))
    for k in range(32): pw(b, thump(48, .35, .55 if k % 4 == 0 else .3), k * .5)
    n = noiseb(16, 200, 4000, 14, -.5) * (.1 + .25 * (t / 16))
    return np.stack([s + b + n, s + b + np.roll(n, 480)], 1)
def music_combat():
    t = tt(16); b = np.zeros(len(t)); h = np.zeros(len(t)); bass = np.zeros(len(t))
    for k in range(32):
        kk = thump(55, .3, 1.2); kk[:2400] += .3 * hp(noiseb(.05, 1000, 7000, k), 1000) * dec(tt(.05), .01); pw(b, kk, k * .5)
        pw(h, .25 * hp(noiseb(.06, 6000, 12000, 200 + k), 6000) * dec(tt(.06), .015), k * .5 + .25)
    for k, f in enumerate((55, 55, 82.5, 55, 73.4, 55, 98, 82.5) * 4):
        tt_ = tt(.24); pw(bass, .6 * lp(np.sign(sin(f, tt_)) * .7 + sin(f, tt_) * .3, 400) * dec(tt_, .12, .004), k * .5 + .25 * 0)
    x = b + h + bass; return np.stack([x, x * .98 + np.roll(h, 240) * .1], 1)
MUSIC = {'music_explore_stem': (music_explore, -18, 'calm exploration pad, 120 BPM, 32 beats'), 'music_tension_stem': (music_tension, -18, 'rising tension layer, 120 BPM'), 'music_combat_stem': (music_combat, -18, 'driving combat layer, 120 BPM')}
# ---------------- one-shots
def whoosh(d, f0, f1, seed): t = tt(d); return bp(noiseb(d, 200, 9000, seed), f0, f1) * np.sin(np.pi * t / d) ** 1.5
ONE = {
 'pulse_cannon_fire': lambda: (sweep(1800, 300, .5, .4) * dec(tt(.5), .12, .001) + .5 * hp(noiseb(.5, 1000, 9000, 1), 1000) * dec(tt(.5), .03, .0005)),
 'laser_burst': lambda: (np.sin(2 * np.pi * np.cumsum(2400 - 1500 * (tt(.4) / .4) + 300 * sin(60, tt(.4))) / SR) * dec(tt(.4), .1, .001)),
 'missile_launch': lambda: (whoosh(1.2, 400, 4000, 2) * .9 + thump(70, 1.2, .8) + np.pad(.3 * noiseb(1.15, 80, 700, 3) * dec(tt(1.15), .6), (int(round(.05 * SR)), 0))),
 'railgun_fire': lambda: (.8 * hp(noiseb(.9, 800, 12000, 4), 800) * dec(tt(.9), .02, .0003) + thump(45, .9, 1.2) + ping(3200, .9, .25)),
 'shield_hit': lambda: ((sweep(1400, 500, .5, .5) * .5 + .3 * np.sin(2 * np.pi * 900 * tt(.5) + 6 * sin(40, tt(.5)))) * dec(tt(.5), .15, .001) + .2 * noiseb(.5, 2000, 9000, 5) * dec(tt(.5), .06)),
 'shield_down': lambda: (sweep(900, 80, 1.0, .6) * dec(tt(1.0), .5, .005) + .4 * noiseb(1.0, 1500, 8000, 6) * dec(tt(1.0), .25)),
 'explosion_small': lambda: (thump(60, 1.1, 1.0) + .8 * lp(noiseb(1.1, 100, 6000, 7), 2500) * dec(tt(1.1), .22, .001)),
 'explosion_large': lambda: (thump(40, 2.4, 1.2) + .9 * lp(noiseb(2.4, 40, 5000, 8), 1500) * dec(tt(2.4), .6, .002) + .4 * thump(28, 2.4, 1)),
 'hull_breach': lambda: (whoosh(1.5, 300, 5000, 9) + .5 * clank(140, 1.5, .6) * np.exp(-tt(1.5) / .8)),
 'mining_hit_rock': lambda: (.8 * bp(noiseb(.35, 300, 4000, 10), 300, 4000) * dec(tt(.35), .06, .0008) + thump(90, .35, .7)),
 'mining_hit_ice': lambda: (.7 * hp(noiseb(.4, 2000, 10000, 11), 2000) * dec(tt(.4), .05, .0005) + ping(2400, .4, .3) + thump(120, .4, .4)),
 'mining_hit_crystal': lambda: (ping(1760, .6, .5) + ping(2637, .6, .3) + ping(3520, .6, .2) + .4 * hp(noiseb(.6, 3000, 11000, 12), 3000) * dec(tt(.6), .04)),
 'refinery_start': lambda: (sweep(30, 140, 1.5, 1.6) * dec(tt(1.5), 1.2, .05) * .6 + .5 * noiseb(1.5, 60, 900, 13) * np.sin(np.pi * tt(1.5) / 1.5)),
 'refinery_stop': lambda: (sweep(140, 25, 1.2, .7) * dec(tt(1.2), .6, .005) * .6 + .4 * noiseb(1.2, 60, 700, 14) * dec(tt(1.2), .5)),
 'fabricator_complete': lambda: (np.concatenate([ping(880, .5, .7), np.zeros(0)]) + np.pad(ping(1318.5, .5, .6), (int(.18 * SR), 0))[:int(.9 * SR)] if False else (lambda a, b: a + b)(np.pad(ping(880, .5, .7), (0, int(.4 * SR))), np.pad(ping(1318.5, .5, .6), (int(.18 * SR), int(.22 * SR))))),
 'docking_request_chime': lambda: sum(np.pad(ping(f, .5, .6), (int(o * SR), int((.8 - o - .5 + .3) * SR)))[:int(.8 * SR)] for f, o in ((660, 0), (880, .12), (990, .24))),
 'airlock_cycle': lambda: (.5 * hp(noiseb(2.0, 1500, 9000, 15), 1500) * np.sin(np.pi * tt(2.0) / 2.0) ** .5 + np.pad(clank(200, .5, .8), (0, int(1.5 * SR)))[:int(2 * SR)] + np.pad(clank(250, .4, .6), (int(1.55 * SR), int(.05 * SR)))[:int(2 * SR)]),
 'docking_clamp_release': lambda: (np.pad(clank(240, .6, 1.0), (0, int(.3 * SR))) + np.pad(.4 * hp(noiseb(.5, 2000, 9000, 16), 2000) * dec(tt(.5), .2, .02), (int(.25 * SR), int(.15 * SR)))[:int(.9 * SR)]),
 'jump_gate_charge': lambda: (sweep(80, 1400, 3.0, 2.0) * np.minimum(1, tt(3.0) / 1.5) * .5 + .5 * noiseb(3.0, 200, 6000, 17) * (tt(3.0) / 3.0) ** 2),
 'jump_gate_transit': lambda: (whoosh(2.2, 300, 7000, 18) * 1.0 + thump(35, 2.2, .9) * 1.0 + sweep(1500, 80, 2.2, .5) * dec(tt(2.2), .9) * .4),
 'warp_arrive': lambda: (sweep(2000, 100, 1.5, .4) * dec(tt(1.5), .5, .002) * .6 + thump(50, 1.5, .8)),
 'scan_ping': lambda: sum(g * np.pad(ping(1400, .5, 1), (int(o * SR), 0))[:int(1.2 * SR)] if False else np.pad(g * ping(1400, .5), (int(o * SR), int((1.2 - o - .5) * SR)))[:int(1.2 * SR)] for g, o in ((1, 0), (.4, .3), (.18, .6))),
 'claim_beacon_deploy': lambda: (np.pad(clank(180, .5, 1), (0, int(.8 * SR)))[:int(1.3 * SR)] + np.pad(sweep(500, 1500, .5, 1) * dec(tt(.5), .3), (int(.7 * SR), int(.1 * SR)))[:int(1.3 * SR)]),
 'claim_confirm': lambda: np.pad(ping(880, .4, .7), (0, int(.2 * SR))) + np.pad(ping(1320, .4, .7), (int(.15 * SR), int(.05 * SR))),
 'cargo_pod_release': lambda: (thump(110, .7, .6) + .5 * hp(noiseb(.7, 2500, 9000, 19), 2500) * dec(tt(.7), .12, .004)),
 'comms_blip': lambda: np.pad(sweep(1800, 2400, .1) * dec(tt(.1), .05), (0, int(.12 * SR))) + np.pad(sweep(2400, 1900, .1) * dec(tt(.1), .05), (int(.12 * SR), 0))[:int(.22 * SR)],
 'ui_click': lambda: hp(noiseb(.08, 1500, 9000, 20), 1500) * dec(tt(.08), .012, .0003) + ping(1800, .08, .5),
 'ui_hover': lambda: ping(2200, .06, .5) * (1 - sstep(.04, .06, tt(.06))),
 'ui_error': lambda: lp(np.sign(sin(150, tt(.35))) * dec(tt(.35), .2, .004), 1200),
 'ui_open': lambda: sweep(500, 1400, .3, .7) * dec(tt(.3), .15, .004),
 'ui_close': lambda: sweep(1400, 500, .3, .7) * dec(tt(.3), .15, .004),
 'ui_tick': lambda: ping(3000, .05, .6) * (1 - sstep(.03, .05, tt(.05))),
 'alert_hostile_warn': lambda: sum(np.pad(lp(np.sign(sin(900, tt(.2))), 3000) * np.minimum(1, tt(.2) / .005) * (1 - sstep(.15, .2, tt(.2))), (int(o * SR), int((1.2 - o - .2) * SR))) for o in (0, .35, .7)),
 'low_power_warn': lambda: np.pad(ping(660, .45, .7), (0, int(.55 * SR))) + np.pad(ping(440, .5, .7), (int(.4 * SR), int(.1 * SR))),
 'thruster_burst': lambda: bp(noiseb(.8, 150, 4000, 21), 200, 3500) * dec(tt(.8), .25, .02) + thump(70, .8, .4),
 'rcs_puff': lambda: hp(noiseb(.3, 1500, 9000, 22), 1500) * dec(tt(.3), .07, .004),
 'collision_scrape': lambda: (bp(noiseb(1.2, 300, 6000, 23), 600, 4000) * (.6 + .4 * sin(9, tt(1.2))) * np.sin(np.pi * tt(1.2) / 1.2) ** .5 + .3 * clank(330, 1.2, .5) * dec(tt(1.2), .8)),
 'debris_hit_small': lambda: (ping(1900, .4, .4) + .7 * bp(noiseb(.4, 500, 6000, 24), 500, 6000) * dec(tt(.4), .05, .0005)),
}

def at(x, start, total):
    n = int(round(total * SR)); out = np.zeros(n); i = int(round(start * SR)); m = max(0, min(len(x), n - i)); out[i:i + m] = x[:m]; return out
ONE['fabricator_complete'] = lambda: at(ping(880, .5, .7), 0, .9) + at(ping(1318.5, .5, .6), .18, .9)
ONE['docking_request_chime'] = lambda: sum(at(ping(f, .5, .6), o, .8) for f, o in ((660, 0), (880, .12), (990, .24)))
ONE['airlock_cycle'] = lambda: .5 * hp(noiseb(2.0, 1500, 9000, 15), 1500) * np.sin(np.pi * tt(2.0) / 2.0) ** .5 + at(clank(200, .5, .8), 0, 2.0) + at(clank(250, .4, .6), 1.55, 2.0)
ONE['docking_clamp_release'] = lambda: at(clank(240, .6, 1.0), 0, .9) + at(.4 * hp(noiseb(.5, 2000, 9000, 16), 2000) * dec(tt(.5), .2, .02), .25, .9)
ONE['scan_ping'] = lambda: sum(at(g * ping(1400, .5), o, 1.2) for g, o in ((1, 0), (.4, .3), (.18, .6)))
ONE['claim_beacon_deploy'] = lambda: at(clank(180, .5, 1), 0, 1.3) + at(sweep(500, 1500, .5, 1) * dec(tt(.5), .3), .7, 1.3)
ONE['claim_confirm'] = lambda: at(ping(880, .4, .7), 0, .6) + at(ping(1320, .4, .7), .15, .6)
ONE['comms_blip'] = lambda: at(sweep(1800, 2400, .1) * dec(tt(.1), .05), 0, .22) + at(sweep(2400, 1900, .1) * dec(tt(.1), .05), .12, .22)
ONE['alert_hostile_warn'] = lambda: sum(at(lp(np.sign(sin(900, tt(.2))), 3000) * np.minimum(1, tt(.2) / .005) * (1 - sstep(.15, .2, tt(.2))), o, 1.2) for o in (0, .35, .7))
ONE['low_power_warn'] = lambda: at(ping(660, .45, .7), 0, 1.0) + at(ping(440, .5, .7), .4, 1.0)
def master(x, target, loop):
    x = np.asarray(x, np.float64); meter = pyln.Meter(SR)
    if len(x) / SR >= 0.5:
        x = x * 10 ** ((target - meter.integrated_loudness(x)) / 20)
    else: x = x / np.abs(x).max() * 10 ** (-3 / 20)
    p = tp(x); lim = 10 ** (-1 / 20)
    return x * lim / p if p > lim else x
def run():
    rep = {}
    for group, src, sub, tgt in (('loop', LOOPS, 'loops', None), ('bed', BEDS, 'beds', -20), ('music', MUSIC, 'music', None)):
        for name, v in src.items():
            fn, t_, note = (v[0], v[1], v[2]) if group != 'bed' else (v[0], -20, v[1])
            x = master(fn(), t_, True); L = pyln.Meter(SR).integrated_loudness(x)
            rep[name] = dict(kind=group, seconds=round(len(x) / SR, 2), channels=1 if x.ndim == 1 else 2, lufs=round(float(L), 1), true_peak_dbtp=round(float(20 * np.log10(tp(x))), 2), seam_jump=round(float(np.mean(np.abs(x[0] - x[-1]))), 4), note=note, dir=sub)
            sf.write(f'{R}/{sub}/{name}.wav', x, SR, subtype='PCM_16')
    for name, fn in ONE.items():
        x = np.asarray(fn(), np.float64); x = master(x, -18, False); x = x + (rng.random(len(x)) - rng.random(len(x))) / 32768.0 * .5
        L = pyln.Meter(SR).integrated_loudness(x) if len(x) / SR >= .5 else None
        rep[name] = dict(kind='oneshot', seconds=round(len(x) / SR, 2), channels=1, lufs=None if L is None else round(float(L), 1), true_peak_dbtp=round(float(20 * np.log10(tp(x))), 2), dir='oneshots')
        sf.write(f'{R}/oneshots/{name}.wav', x, SR, subtype='PCM_16')
    for name, r in rep.items():
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f'{R}/{r["dir"]}/{name}.wav', '-c:a', 'libvorbis', '-q:a', '5', f'{R}/{r["dir"]}/{name}.ogg'], check=True)
    json.dump(rep, open('/home/claude/out/audio_info2.json', 'w'), indent=1); return rep
if __name__ == '__main__':
    rep = run(); print(len(rep), 'assets'); bad = {k: v for k, v in rep.items() if v['true_peak_dbtp'] > -0.99}; print('over ceiling:', bad)
    print('loop LUFS range', min(v['lufs'] for v in rep.values() if v['lufs'] is not None and v['kind'] == 'loop'), max(v['lufs'] for v in rep.values() if v['lufs'] is not None and v['kind'] == 'loop'))
    print('max seam', max(v['seam_jump'] for v in rep.values() if 'seam_jump' in v))
