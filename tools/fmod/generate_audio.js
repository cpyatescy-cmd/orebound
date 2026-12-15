// Generates the placeholder FMOD source audio for Orebound.
//
// The goal is a coherent set of original, deterministic, procedurally
// synthesized sounds. They are placeholders for production audio, not final
// assets: every sound can be replaced in FMOD Studio without touching code.
//
// Usage: node tools/fmod/generate_audio.js [output-dir]

const fs = require("fs");
const path = require("path");

const SR = 44100;
const TAU = Math.PI * 2;
const outDir = process.argv[2] || path.join(__dirname, "..", "..", "audio", "fmod", "source");

function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a += 0x6d2b79f5;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function clamp(v, lo, hi) {
  return Math.max(lo, Math.min(hi, v));
}

function fadeInOut(buf, fadeIn, fadeOut) {
  const n = buf.length;
  const inN = Math.floor(fadeIn * SR);
  const outN = Math.floor(fadeOut * SR);
  for (let i = 0; i < inN && i < n; i++) buf[i] *= i / inN;
  for (let i = 0; i < outN && i < n; i++) buf[n - 1 - i] *= i / outN;
}

function normalize(buf, peak = 0.9) {
  let max = 0;
  for (let i = 0; i < buf.length; i++) max = Math.max(max, Math.abs(buf[i]));
  if (max <= 1e-9) return;
  const gain = peak / max;
  for (let i = 0; i < buf.length; i++) buf[i] *= gain;
}

function writeWav(name, left, right = left, sr = SR) {
  const n = left.length;
  const data = Buffer.alloc(44 + n * 4);
  data.write("RIFF", 0);
  data.writeUInt32LE(36 + n * 4, 4);
  data.write("WAVE", 8);
  data.write("fmt ", 12);
  data.writeUInt32LE(16, 16);
  data.writeUInt16LE(1, 20);
  data.writeUInt16LE(2, 22);
  data.writeUInt32LE(sr, 24);
  data.writeUInt32LE(sr * 4, 28);
  data.writeUInt16LE(4, 32);
  data.writeUInt16LE(16, 34);
  data.write("data", 36);
  data.writeUInt32LE(n * 4, 40);
  for (let i = 0; i < n; i++) {
    const l = Math.round(clamp(left[i], -1, 1) * 32767);
    const r = Math.round(clamp(right[i], -1, 1) * 32767);
    data.writeInt16LE(l, 44 + i * 4);
    data.writeInt16LE(r, 46 + i * 4);
  }
  const file = path.join(outDir, name + ".wav");
  fs.writeFileSync(file, data);
  const seconds = (n / sr).toFixed(2);
  console.log(`  ${name}.wav  ${seconds}s  ${(data.length / 1024).toFixed(0)} KB`);
}

function make(duration, seed, fn) {
  const n = Math.floor(duration * SR);
  const buf = new Float32Array(n);
  const rng = mulberry32(seed);
  let phase = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const dt = 1 / SR;
    buf[i] = fn(t, dt, i, n, rng, () => phase, (v) => (phase = v));
  }
  return buf;
}

function sweep(phase, freq, dt) {
  return phase + TAU * freq * dt;
}

function lowpass(prev, input, alpha) {
  return prev + alpha * (input - prev);
}

function bell(t, freq, decay = 3.0, amp = 1.0) {
  return Math.sin(TAU * freq * t) * Math.exp(-t * decay) * amp;
}

function noiseBurst(rng, duration, decay) {
  return (rng() * 2 - 1) * Math.exp(-duration * decay);
}

// ---------------------------------------------------------------------------
// One-shots
// ---------------------------------------------------------------------------

function weaponPulse() {
  const buf = make(0.22, 11, (t, dt, i, n, rng, getPhase, setPhase) => {
    const p = t / 0.22;
    const freq = 260 - 190 * p;
    setPhase(sweep(getPhase(), freq, dt));
    let s = Math.sin(getPhase()) * Math.exp(-t * 16) * 0.8;
    s += (rng() * 2 - 1) * Math.exp(-t * 90) * 0.3;
    s += Math.sin(TAU * 70 * t) * Math.exp(-t * 12) * 0.25;
    return s;
  });
  fadeInOut(buf, 0.004, 0.02);
  normalize(buf, 0.92);
  writeWav("weapon_pulse", buf);
}

function weaponMissile() {
  let lp = 0;
  const buf = make(0.75, 12, (t, dt, i, n, rng, getPhase, setPhase) => {
    const attack = clamp(t / 0.05, 0, 1);
    const tail = Math.exp(-Math.max(0, t - 0.15) * 3.2);
    const freq = 760 - 520 * clamp(t / 0.7, 0, 1);
    setPhase(sweep(getPhase(), freq, dt));
    lp = lowpass(lp, rng() * 2 - 1, 0.08);
    let s = lp * attack * tail * 0.8;
    s += Math.sin(getPhase()) * attack * tail * 0.25;
    s += Math.sin(TAU * 55 * t) * Math.exp(-t * 2.2) * 0.2;
    return s;
  });
  fadeInOut(buf, 0.01, 0.03);
  normalize(buf, 0.85);
  writeWav("weapon_missile", buf);
}

function weaponPlasma() {
  let lp = 0;
  const buf = make(0.62, 13, (t, dt, i, n, rng, getPhase, setPhase) => {
    const p = t / 0.62;
    setPhase(sweep(getPhase(), 125 - 80 * p, dt));
    const square = Math.sin(getPhase()) >= 0 ? 1 : -1;
    let s = square * Math.exp(-t * 5.5) * 0.35;
    s += Math.sin(TAU * 58 * t) * Math.exp(-t * 3.4) * 0.3;
    lp = lowpass(lp, rng() * 2 - 1, 0.12);
    s += lp * Math.exp(-t * 7.5) * 0.65;
    s += Math.sin(TAU * 1400 * t) * Math.exp(-t * 55) * 0.2;
    return s;
  });
  fadeInOut(buf, 0.005, 0.03);
  normalize(buf, 0.9);
  writeWav("weapon_plasma", buf);
}

function weaponDrone() {
  const buf = make(0.32, 14, (t, dt, i, n, rng, getPhase, setPhase) => {
    const p = t / 0.32;
    const freq = p < 0.5 ? 820 + 520 * (p * 2) : 1340 - 520 * ((p - 0.5) * 2);
    setPhase(sweep(getPhase(), freq, dt));
    const square = Math.sin(getPhase()) >= 0 ? 1 : -1;
    let s = square * Math.exp(-t * 7) * 0.28;
    s += Math.sin(TAU * 1760 * t) * Math.exp(-t * 18) * 0.12;
    return s;
  });
  fadeInOut(buf, 0.003, 0.02);
  normalize(buf, 0.75);
  writeWav("weapon_drone", buf);
}

function combatImpact() {
  const buf = make(0.26, 15, (t, dt, i, n, rng, getPhase, setPhase) => {
    setPhase(sweep(getPhase(), 150 - 100 * clamp(t / 0.2, 0, 1), dt));
    let s = Math.sin(getPhase()) * Math.exp(-t * 20) * 0.8;
    s += Math.sin(TAU * 940 * t) * Math.exp(-t * 28) * 0.2;
    s += (rng() * 2 - 1) * Math.exp(-t * 60) * 0.25;
    return s;
  });
  fadeInOut(buf, 0.003, 0.03);
  normalize(buf, 0.9);
  writeWav("combat_impact", buf);
}

function combatExplosion() {
  let lp = 0;
  const buf = make(1.7, 16, (t, dt, i, n, rng, getPhase, setPhase) => {
    setPhase(sweep(getPhase(), 95 - 65 * clamp(t / 1.2, 0, 1), dt));
    lp = lowpass(lp, rng() * 2 - 1, 0.045);
    let s = lp * Math.exp(-t * 2.4) * 0.95;
    s += Math.sin(getPhase()) * Math.exp(-t * 2.8) * 0.35;
    if (t > 0.18 && t < 0.5) {
      s += (rng() * 2 - 1) * Math.exp(-(t - 0.18) * 9) * 0.18;
    }
    s += Math.sin(TAU * 42 * t) * Math.exp(-t * 2.1) * 0.3;
    return s;
  });
  fadeInOut(buf, 0.005, 0.12);
  normalize(buf, 0.95);
  writeWav("combat_explosion", buf);
}

function combatCollapse() {
  let lp = 0;
  const buf = make(3.1, 17, (t, dt, i, n, rng, getPhase, setPhase) => {
    const p = clamp(t / 3.0, 0, 1);
    setPhase(sweep(getPhase(), 240 - 218 * p, dt));
    lp = lowpass(lp, rng() * 2 - 1, 0.02);
    const swell = clamp(t / 0.4, 0, 1) * Math.exp(-t * 0.7);
    let s = lp * swell * 0.85;
    s += Math.sin(getPhase()) * swell * 0.28;
    s += Math.sin(TAU * 29 * t) * Math.exp(-t * 0.8) * 0.25;
    return s;
  });
  fadeInOut(buf, 0.02, 0.3);
  normalize(buf, 0.9);
  writeWav("combat_collapse", buf);
}

function shipAlarm() {
  const buf = make(0.95, 18, (t, dt, i, n, rng) => {
    const step = Math.floor(t / 0.24);
    const freq = step % 2 === 0 ? 210 : 320;
    const local = t - step * 0.24;
    const env = Math.min(1, local / 0.01) * Math.exp(-local * 4.5);
    const square = Math.sin(TAU * freq * t) >= 0 ? 1 : -1;
    return square * env * 0.35 + Math.sin(TAU * freq * t) * env * 0.25;
  });
  fadeInOut(buf, 0.005, 0.04);
  normalize(buf, 0.8);
  writeWav("ship_alarm", buf);
}

function shipJump() {
  let lp = 0;
  const buf = make(1.7, 19, (t, dt, i, n, rng, getPhase, setPhase) => {
    const p = clamp(t / 1.7, 0, 1);
    const freq = p < 0.55 ? 130 + 900 * (p / 0.55) : 1030 - 880 * ((p - 0.55) / 0.45);
    setPhase(sweep(getPhase(), freq, dt));
    lp = lowpass(lp, rng() * 2 - 1, 0.06);
    const env = Math.exp(-Math.pow((p - 0.5) / 0.28, 2));
    let s = Math.sin(getPhase()) * env * 0.45;
    s += lp * env * 0.35;
    s += Math.sin(TAU * 55 * t) * Math.exp(-t * 0.8) * 0.25;
    return s;
  });
  fadeInOut(buf, 0.01, 0.2);
  normalize(buf, 0.88);
  writeWav("ship_jump", buf);
}

function shipWarpSpool() {
  let lp = 0;
  const buf = make(2.15, 39, (t, dt, i, n, rng, getPhase, setPhase) => {
    const p = clamp(t / 2.05, 0, 1);
    const freq = 70 + 760 * Math.pow(p, 2.1);
    setPhase(sweep(getPhase(), freq, dt));
    lp = lowpass(lp, rng() * 2 - 1, 0.035 + 0.18 * p);
    const swell = 0.22 + 0.78 * Math.pow(p, 1.6);
    let s = Math.sin(getPhase()) * swell * 0.40;
    s += Math.sin(getPhase() * 0.5) * swell * 0.20;
    s += lp * (0.12 + 0.35 * p);
    s += Math.sin(TAU * (180 + 520 * p) * t) * swell * 0.10;
    return s;
  });
  fadeInOut(buf, 0.06, 0.12);
  normalize(buf, 0.82);
  writeWav("ship_warp_spool", buf);
}

function uiClick() {
  const buf = make(0.07, 20, (t, dt, i, n, rng) => {
    let s = (rng() * 2 - 1) * Math.exp(-t * 140) * 0.5;
    s += Math.sin(TAU * 1050 * t) * Math.exp(-t * 90) * 0.35;
    return s;
  });
  normalize(buf, 0.6);
  writeWav("ui_click", buf);
}

function uiConfirm() {
  const buf = make(0.34, 21, (t, dt, i, n, rng) => {
    const first = t < 0.13 ? Math.sin(TAU * 520 * t) * Math.exp(-t * 12) : 0;
    const local = t - 0.13;
    const second = t >= 0.13 ? Math.sin(TAU * 780 * local) * Math.exp(-local * 10) : 0;
    return first * 0.3 + second * 0.35;
  });
  fadeInOut(buf, 0.003, 0.03);
  normalize(buf, 0.7);
  writeWav("ui_confirm", buf);
}

function uiError() {
  const buf = make(0.46, 22, (t, dt, i, n, rng) => {
    const local = t < 0.2 ? t : t - 0.2;
    const freq = t < 0.2 ? 220 : 165;
    const env = Math.min(1, local / 0.005) * Math.exp(-local * 5.5);
    const square = Math.sin(TAU * freq * t) >= 0 ? 1 : -1;
    return (square * 0.25 + Math.sin(TAU * freq * t) * 0.2) * env;
  });
  fadeInOut(buf, 0.003, 0.04);
  normalize(buf, 0.65);
  writeWav("ui_error", buf);
}

function uiScan() {
  let lp = 0;
  const buf = make(0.48, 23, (t, dt, i, n, rng, getPhase, setPhase) => {
    const p = clamp(t / 0.42, 0, 1);
    setPhase(sweep(getPhase(), 420 + 520 * p, dt));
    lp = lowpass(lp, rng() * 2 - 1, 0.15);
    const env = Math.exp(-t * 5.5);
    return Math.sin(getPhase()) * env * 0.28 + lp * env * 0.12;
  });
  fadeInOut(buf, 0.005, 0.05);
  normalize(buf, 0.65);
  writeWav("ui_scan", buf);
}

function uiChime() {
  const buf = make(1.1, 24, (t, dt, i, n, rng) => {
    return (
      bell(t, 620, 3.4, 0.32) +
      bell(t + 0.04, 930, 4.2, 0.22) +
      bell(t + 0.08, 1240, 6.0, 0.14)
    );
  });
  normalize(buf, 0.7);
  writeWav("ui_chime", buf);
}

// ---------------------------------------------------------------------------
// Loops
// ---------------------------------------------------------------------------

function seamlessNoise(seconds, seed) {
  // A repeating noise block gives a loopable noise texture without a seam.
  const block = Math.floor(SR * 0.05);
  const rng = mulberry32(seed);
  const noise = new Float32Array(block);
  for (let i = 0; i < block; i++) noise[i] = rng() * 2 - 1;
  const n = Math.floor(seconds * SR);
  const out = new Float32Array(n);
  for (let i = 0; i < n; i++) out[i] = noise[i % block];
  return out;
}

function shipEngine() {
  const dur = 2.0;
  const noise = seamlessNoise(dur, 31);
  let lp = 0;
  const buf = make(dur, 31, (t, dt, i, n, rng, getPhase, setPhase) => {
    const am = 0.7 + 0.3 * Math.sin(TAU * 2 * t);
    let s = Math.sin(TAU * 55 * t) * 0.3;
    s += Math.sin(TAU * 110 * t) * 0.18;
    s += Math.sin(TAU * 165 * t) * 0.1;
    s += Math.sin(TAU * 220 * t) * 0.07;
    s += Math.sin(TAU * 330 * t) * 0.03;
    lp = lowpass(lp, noise[i], 0.035);
    s += lp * 0.28;
    return s * am;
  });
  normalize(buf, 0.55);
  writeWav("ship_engine", buf);
}

function worldMiningLaser() {
  const dur = 2.0;
  const noise = seamlessNoise(dur, 32);
  let lp = 0;
  const buf = make(dur, 32, (t, dt, i, n, rng, getPhase, setPhase) => {
    const saw = ((t * 140) % 1) * 2 - 1;
    const am = 0.75 + 0.25 * Math.sin(TAU * 8 * t);
    lp = lowpass(lp, noise[i], 0.2);
    let s = saw * 0.18;
    s += Math.sin(TAU * 280 * t) * 0.12;
    s += lp * 0.22;
    s += Math.sin(TAU * 1120 * t) * 0.04;
    return s * am;
  });
  normalize(buf, 0.6);
  writeWav("world_mining_laser", buf);
}

function worldStationAmbience() {
  const dur = 8.0;
  const buf = make(dur, 33, (t, dt, i, n, rng) => {
    const drone = 0.7 + 0.3 * Math.sin(TAU * 0.125 * t);
    let s = Math.sin(TAU * 43.65 * t) * 0.15;
    s += Math.sin(TAU * 65.41 * t) * 0.1;
    s += Math.sin(TAU * 87.31 * t) * 0.06;
    s += Math.sin(TAU * 174.61 * t) * 0.02;
    const beepTimes = [1.0, 3.5, 6.0];
    for (const bt of beepTimes) {
      const local = t - bt;
      if (local >= 0 && local < 0.5) {
        const env = Math.exp(-local * 7);
        s += Math.sin(TAU * 880 * local) * env * 0.035;
        s += Math.sin(TAU * 1320 * local) * env * 0.02;
      }
    }
    return s * drone;
  });
  normalize(buf, 0.55);
  writeWav("world_station_ambience", buf);
}

function worldAnomalyHum() {
  const dur = 6.0;
  const buf = make(dur, 34, (t, dt, i, n, rng) => {
    const shimmer = 0.6 + 0.4 * Math.sin(TAU * 0.5 * t);
    let s = Math.sin(TAU * 70 * t) * 0.18;
    s += Math.sin(TAU * 72 * t) * 0.16;
    s += Math.sin(TAU * 105 * t) * 0.07;
    s += Math.sin(TAU * 660 * t) * 0.05 * shimmer;
    s += Math.sin(TAU * 662 * t) * 0.05 * shimmer;
    return s;
  });
  normalize(buf, 0.55);
  writeWav("world_anomaly_hum", buf);
}

function musicExplore() {
  const dur = 16.0;
  const chords = [
    [55.0, 65.41, 82.41, 110.0],
    [65.41, 77.78, 98.0, 130.81],
  ];
  const arpNotes = [220.0, 261.63, 329.63, 392.0, 329.63, 261.63, 196.0, 261.63];
  const buf = make(dur, 35, (t, dt, i, n, rng) => {
    const chordIndex = Math.min(1, Math.floor(t / 8));
    const localChord = t - chordIndex * 8;
    const chord = chords[chordIndex];
    const padEnv = Math.min(1, localChord / 0.35) * Math.min(1, (8.0 - localChord) / 0.5);
    let s = 0;
    for (let v = 0; v < chord.length; v++) {
      const detune = 0.08 * (v + 1);
      const amp = 0.08 / (1 + v * 0.4);
      s += Math.sin(TAU * (chord[v] - detune) * t) * amp * padEnv;
      s += Math.sin(TAU * (chord[v] + detune) * t) * amp * padEnv;
    }
    s += Math.sin(TAU * (chord[0] * 0.5) * t) * 0.06 * padEnv;
    const arpIndex = Math.floor(t / 2.0) % arpNotes.length;
    const localArp = t % 2.0;
    const arpFreq = arpNotes[arpIndex];
    s += bell(localArp, arpFreq, 2.8, 0.06);
    s += bell(localArp + 0.02, arpFreq * 2, 4.0, 0.02);
    return s;
  });
  fadeInOut(buf, 0.4, 0.6);
  normalize(buf, 0.7);
  writeWav("music_explore", buf);
}

function musicCombat() {
  const dur = 16.0;
  const chords = [
    [49.0, 58.27, 73.42, 98.0],
    [55.0, 65.41, 82.41, 110.0],
  ];
  const arp = [196.0, 233.08, 293.66, 349.23];
  const noise = seamlessNoise(0.5, 36);
  let lp = 0;
  const buf = make(dur, 36, (t, dt, i, n, rng) => {
    const chordIndex = Math.min(1, Math.floor(t / 8));
    const localChord = t - chordIndex * 8;
    const chord = chords[chordIndex];
    const padEnv = Math.min(1, localChord / 0.2) * Math.min(1, (8.0 - localChord) / 0.35);
    let s = 0;
    for (let v = 0; v < chord.length; v++) {
      const amp = 0.06 / (1 + v * 0.35);
      s += Math.sin(TAU * chord[v] * t) * amp * padEnv;
    }
    const beat = t % 0.5;
    s += Math.sin(TAU * 55 * beat) * Math.exp(-beat * 7) * 0.3;
    if (t % 1.0 > 0.25) {
      const hat = (t % 0.5);
      s += (rng() * 2 - 1) * Math.exp(-hat * 35) * 0.05;
    }
    const arpIndex = Math.floor(t / 0.25) % arp.length;
    const localArp = t % 0.25;
    s += bell(localArp, arp[arpIndex], 12.0, 0.045);
    lp = lowpass(lp, noise[i % noise.length], 0.15);
    s += lp * 0.03;
    return s;
  });
  fadeInOut(buf, 0.25, 0.4);
  normalize(buf, 0.75);
  writeWav("music_combat", buf);
}

function main() {
  fs.mkdirSync(outDir, { recursive: true });
  console.log(`Writing FMOD placeholder audio to ${outDir}`);
  weaponPulse();
  weaponMissile();
  weaponPlasma();
  weaponDrone();
  combatImpact();
  combatExplosion();
  combatCollapse();
  shipAlarm();
  shipJump();
  shipWarpSpool();
  uiClick();
  uiConfirm();
  uiError();
  uiScan();
  uiChime();
  shipEngine();
  worldMiningLaser();
  worldStationAmbience();
  worldAnomalyHum();
  musicExplore();
  musicCombat();
  console.log("Done.");
}

main();
