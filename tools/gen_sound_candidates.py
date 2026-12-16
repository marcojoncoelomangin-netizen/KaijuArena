"""Procedurally synthesise Sound Board candidates: 4 sonic directions x 3 sounds.
License-free (pure synthesis, no samples).
Run: uv run --with numpy --with scipy python tools/gen_sound_candidates.py
"""
import os
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "audio", "candidates")
rng = np.random.default_rng(1216)


# ---------- building blocks ----------
def t_axis(d):
    return np.arange(int(SR * d)) / SR


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def _sos(kind, f, order):
    return signal.butter(order, f, kind, fs=SR, output="sos")


def lp(x, f, order=4):
    return signal.sosfilt(_sos("low", f, order), x)


def hp(x, f, order=4):
    return signal.sosfilt(_sos("high", f, order), x)


def bp(x, lo, hi, order=4):
    return signal.sosfilt(_sos("band", [lo, hi], order), x)


def sweep(f0, f1, d, curve=2.0, wave=np.sin):
    """Frequency glide f0 -> f1; curve > 1 moves fast first then settles."""
    t = t_axis(d)
    f = f1 + (f0 - f1) * (1 - t / d) ** curve
    return wave(2 * np.pi * np.cumsum(f) / SR)


def env_exp(d, k, attack=0.002):
    t = t_axis(d)
    return np.clip(t / attack, 0, 1) * np.exp(-t * k)


def env_ad(d, a):
    t = t_axis(d)
    return np.clip(t / a, 0, 1) * np.clip((d - t) / max(d - a, 1e-3), 0, 1)


def ramp(d, p=2.0):
    return np.linspace(0, 1, int(SR * d)) ** p


def dist(x, drive):
    return np.tanh(x * drive) / np.tanh(drive)


def mix(*parts):
    out = np.zeros(max(len(p) for p in parts))
    for p in parts:
        out[: len(p)] += p
    return out


def at(x, secs):
    return np.concatenate([np.zeros(int(SR * secs)), x])


def norm(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def reverb(x, size=0.6, wet=0.3, decay=2.5):
    d = size * 2.5
    ir = lp(noise(d) * np.exp(-t_axis(d) * decay / size), 5000)
    w = norm(signal.fftconvolve(x, ir)[: len(x) + int(SR * d)])
    return mix(x * (1 - wet), w * wet * np.max(np.abs(x)))


def metallic(d, freqs, decays, amps):
    t = t_axis(d)
    return sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * k)
               for f, k, a in zip(freqs, decays, amps))


def roar_voice(d, f0_fn, formants, grit, drive, breath=0.4):
    """Sawtooth 'vocal cords' through band-pass formants, then saturated."""
    t = t_axis(d)
    ph = 2 * np.pi * np.cumsum(f0_fn(t) * (1 + 0.03 * noise(d))) / SR
    src = signal.sawtooth(ph) + grit * noise(d)
    out = sum(a * bp(src, f * 0.8, f * 1.2, 2) for f, a in formants)
    out += breath * bp(noise(d), 300, 3000, 2)
    return dist(out * drive, drive)


def compress(x, thresh=0.1, ratio=8.0, att=0.002, rel=0.08):
    """Feed-forward peak compressor with make-up gain."""
    x = norm(x)
    a, r = np.exp(-1 / (SR * att)), np.exp(-1 / (SR * rel))
    env = np.maximum(signal.lfilter([1 - r], [1, -r], np.abs(x)), signal.lfilter([1 - a], [1, -a], np.abs(x)))
    gain = np.where(env > thresh, (thresh + (env - thresh) / ratio) / (env + 1e-9), 1.0)
    return norm(x * gain)


def crush(x, rate=11025, bits=6):
    """Down-sample and quantise; the result is meant to be saved at `rate`."""
    y = signal.resample_poly(lp(x, rate * 0.45), rate, SR)
    q = 2 ** (bits - 1)
    return np.round(norm(y) * q) / q


def tape(x, wow=0.004, flutter=0.0015, hiss=0.01):
    """Wow/flutter pitch wobble + hiss + gentle saturation and top-end loss."""
    t = np.arange(len(x)) / SR
    speed = 1 + wow * np.sin(2 * np.pi * 0.6 * t) + flutter * np.sin(2 * np.pi * 7.3 * t)
    idx = np.clip(np.cumsum(speed) - 1, 0, len(x) - 1)
    y = np.interp(idx, np.arange(len(x)), x)
    return lp(dist(norm(y) + hiss * noise(len(x) / SR), 1.6), 6000, 2)


def save(name, x, rate=SR, peak=0.89, max_len=None):
    x = np.asarray(x, dtype=np.float64)
    x = norm(x - np.mean(x)) * peak
    loud = np.nonzero(np.abs(x) > 0.002)[0]  # drop near-silent reverb tail
    x = x[: min(len(x), loud[-1] + int(rate * 0.05))]
    n = int(rate * 0.015)
    if max_len and len(x) > rate * max_len:
        x = x[: int(rate * max_len)]
        n = int(rate * 1.0)  # long fade so a capped reverb tail still decays naturally
    x[-n:] *= np.linspace(1, 0, n)
    os.makedirs(OUT, exist_ok=True)
    wavfile.write(os.path.join(OUT, name + ".wav"), rate, (x * 32767).astype(np.int16))
    print(f"{name}  {len(x)/rate:.2f}s @ {rate} Hz")


# ---------- A: compressed / crushed ----------
def dir_a():
    # Drift: square hum rising, stuttering gated glitches, crushed lock-in hit + confirm beep.
    d = 4.5
    t = t_axis(d)
    hum = sweep(55, 220, d, 0.6, signal.square) * 0.35 * ramp(d, 1.5)
    gate = (np.sin(2 * np.pi * (2 + 14 * (t / d) ** 2) * t) > 0).astype(float)
    glitch = bp(noise(d), 800, 4000) * gate * ramp(d, 2) * 0.6
    blips = mix(*[at(signal.square(2 * np.pi * rng.choice([660, 990, 1320]) * t_axis(0.03)) * 0.3, s)
                  for s in np.sort(rng.uniform(1.0, d, 18))])
    hit = mix(sweep(140, 40, 0.9) * env_exp(0.9, 5), noise(0.9) * env_exp(0.9, 14))
    beep = np.concatenate([signal.square(2 * np.pi * 880 * t_axis(0.08)),
                           signal.square(2 * np.pi * 1760 * t_axis(0.18))]) * 0.4
    x = mix(hum + glitch, blips, at(dist(hit * 3, 4), d), at(beep, d + 0.15))
    save("A_crushed_drift", crush(compress(x, 0.08, 10), 11025, 6), 11025)
    # Punch: short, fat, slammed.
    x = mix(sweep(160, 45, 0.7) * env_exp(0.7, 7), noise(0.7) * env_exp(0.7, 18) * 1.2,
            bp(noise(0.04), 1500, 5000) * env_exp(0.04, 80))
    save("A_crushed_punch", crush(compress(dist(x * 3, 5), 0.06, 12), 11025, 6), 11025)
    # Roar: gritty mid growl, crushed hard so it buzzes like an old cartridge.
    d = 2.6
    t = t_axis(d)
    shape = np.clip(t / 0.2, 0, 1) * np.clip((d - t) / 0.8, 0, 1)
    x = roar_voice(d, lambda t: 70 + 50 * np.sin(np.pi * t / d), [(350, 1), (800, 0.8), (1700, 0.5)], 0.9, 4)
    save("A_crushed_roar", crush(compress(x * shape, 0.05, 12), 8000, 5), 8000)


# ---------- B: big cinematic ----------
def dir_b():
    # Drift: deep swelling drone + shimmer chord, heartbeat pulses, huge sub boom lock-in with long tail.
    d = 5.0
    t = t_axis(d)
    drone = sum(a * sweep(f, f * 1.5, d, 0.5) for f, a in [(36.7, 1), (55, 0.6), (73.4, 0.4)]) * ramp(d, 1.3)
    shimmer = sum(0.12 * np.sin(2 * np.pi * f * t * (1 + 0.002 * np.sin(2 * np.pi * 0.3 * t + i)))
                  for i, f in enumerate([440, 554, 659, 880])) * ramp(d, 3)
    beat = mix(sweep(70, 40, 0.18) * env_exp(0.18, 20), at(sweep(65, 38, 0.2) * env_exp(0.2, 18) * 0.7, 0.22))
    beats = mix(*[at(beat * (0.4 + 0.6 * s / d), s) for s in np.cumsum(np.linspace(0.9, 0.4, 8))])
    rise = bp(noise(d), 500, 6000, 2) * ramp(d, 4) * 0.3
    boom = mix(sweep(60, 22, 4.0) * env_exp(4.0, 1.3) * 1.6, lp(noise(4.0), 600) * env_exp(4.0, 2.5),
               hp(noise(0.15), 2000) * env_exp(0.15, 25) * 0.6)
    x = mix(drone * 0.5 + shimmer + rise, beats, at(boom, d))
    save("B_cinematic_drift", reverb(x, 1.6, 0.4, 1.4), max_len=8.0)
    # Punch: deep sub thump + steel ring, cavernous reverb.
    x = mix(sweep(110, 30, 2.0) * env_exp(2.0, 2.8) * 1.3, lp(noise(1.0), 900) * env_exp(1.0, 7),
            metallic(2.0, [180, 431, 777, 1290], [3, 4, 6, 9], [0.4, 0.3, 0.2, 0.12]),
            hp(noise(0.06), 1500) * env_exp(0.06, 50) * 0.5)
    save("B_cinematic_punch", reverb(dist(x, 1.5), 1.4, 0.45, 1.6), max_len=3.0)
    # Roar: layered low growl + high rasp + sub, huge hall.
    d = 4.5
    t = t_axis(d)
    shape = np.clip(t / 0.5, 0, 1) * np.clip((d - t) / 1.6, 0, 1)
    low = roar_voice(d, lambda t: 40 + 12 * np.sin(np.pi * t / d), [(220, 1), (480, 0.7), (900, 0.3)], 0.5, 3)
    high = roar_voice(d, lambda t: 220 + 120 * np.sin(np.pi * t / d) ** 2,
                      [(900, 1), (1800, 0.6), (3200, 0.3)], 1.0, 4, 0.3)
    sub = sweep(38, 30, d, 1) * 0.7
    save("B_cinematic_roar", reverb(mix(low, high * 0.45, sub) * shape, 2.0, 0.5, 1.2), max_len=7.0)


# ---------- C: industrial / mechanical ----------
def dir_c():
    # Drift: grinding servo whine rising, relay clicks speeding up, hydraulic hiss, heavy clamp lock.
    d = 5.0
    t = t_axis(d)
    servo = sweep(180, 1100, d, 0.7, signal.sawtooth) * 0.25 * (0.7 + 0.3 * np.sin(2 * np.pi * 31 * t))
    servo = bp(dist(servo, 3), 200, 4000, 2) * ramp(d, 1.2)
    grind = bp(noise(d), 300, 1500) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 17 * t))) * 0.3 * ramp(d, 1)
    click = mix(bp(noise(0.015), 1500, 7000) * env_exp(0.015, 250), sweep(400, 200, 0.03) * env_exp(0.03, 120) * 0.5)
    times = np.cumsum(np.geomspace(0.45, 0.05, 30))
    clicks = mix(*[at(click * 0.5, s) for s in times[times < d]])
    hiss = hp(noise(0.7), 3000) * env_ad(0.7, 0.05) * 0.5
    clamp = mix(metallic(2.0, [140, 333, 571, 1013, 1650], [3, 5, 7, 10, 14], [0.7, 0.5, 0.35, 0.25, 0.15]),
                sweep(90, 35, 1.2) * env_exp(1.2, 5), bp(noise(0.12), 800, 4000) * env_exp(0.12, 30) * 0.6)
    save("C_industrial_drift", mix(servo + grind, clicks, at(hiss, d - 0.6), at(clamp * 1.4, d + 0.05)))
    # Punch: hydraulic hiss wind-up -> dry steel-on-steel clank with clatter.
    hiss = hp(noise(0.25), 2500) * env_ad(0.25, 0.2) * 0.35
    clank = mix(metallic(1.2, [210, 497, 860, 1390, 2210], [5, 7, 9, 13, 18], [0.6, 0.5, 0.4, 0.25, 0.15]),
                sweep(120, 45, 0.6) * env_exp(0.6, 9), noise(0.02) * env_exp(0.02, 150) * 0.8)
    clatter = mix(*[at(bp(noise(0.03), 1500, 6000) * env_exp(0.03, 80) * rng.uniform(0.1, 0.35),
                       rng.uniform(0.03, 0.4)) for _ in range(10)])
    save("C_industrial_punch", mix(hiss, at(dist(mix(clank, clatter), 2), 0.22)))
    # Roar: a beast that sounds like machinery: growl through a grinding ring-mod, dry.
    d = 3.2
    t = t_axis(d)
    shape = np.clip(t / 0.3, 0, 1) * np.clip((d - t) / 1.0, 0, 1)
    v = roar_voice(d, lambda t: 55 + 25 * np.sin(np.pi * t / d), [(300, 1), (650, 0.7), (1400, 0.4)], 0.8, 4)
    ring = np.sin(2 * np.pi * (90 + 30 * t) * t)
    grind = bp(noise(d), 300, 1500) * np.abs(np.sin(2 * np.pi * 17 * t))
    save("C_industrial_roar", dist((v * (0.6 + 0.4 * ring) + grind * 0.4) * shape, 2.5))


# ---------- D: eerie / analog ----------
def dir_d():
    # Drift: detuned saw drone on warbling tape, synaptic flutter, dissonant chord on lock.
    d = 5.0
    t = t_axis(d)
    drone = sum(signal.sawtooth(2 * np.pi * f * (1 + det) * t) for f in [65.4, 98] for det in (-0.006, 0, 0.007))
    drone = lp(drone, 900, 2) * ramp(d, 1.2) * 0.25
    flutter = np.sin(2 * np.pi * (330 + 40 * np.sin(2 * np.pi * 0.7 * t)) * t) * \
        (0.5 + 0.5 * np.sin(2 * np.pi * (1 + 9 * t / d) * t)) ** 4 * 0.2 * ramp(d, 1.5)
    whisper = bp(noise(d), 1500, 4000, 2) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.4 * t)) * 0.08
    ch = t_axis(3.5)
    chord = sum(signal.sawtooth(2 * np.pi * f * ch) for f in [130.8, 155.6, 196, 233]) * np.exp(-ch * 0.9) * 0.25
    lock = mix(lp(chord, 1800, 2), sweep(80, 40, 1.5) * env_exp(1.5, 3) * 0.8)
    save("D_eerie_drift", tape(reverb(mix(drone + flutter + whisper, at(lock, d)), 1.5, 0.45, 1.2), 0.006, 0.002), max_len=8.0)
    # Punch: muffled, warbly thump with a detuned metallic shimmer, like a hit heard through old tape.
    x = mix(sweep(90, 35, 1.2) * env_exp(1.2, 5), lp(noise(0.5), 500) * env_exp(0.5, 12),
            metallic(1.6, [311, 329, 622, 659], [3, 3, 5, 5], [0.25, 0.25, 0.15, 0.15]))
    save("D_eerie_punch", tape(reverb(x, 1.0, 0.4), 0.008, 0.003), max_len=3.0)
    # Roar: slow alien/whale moan with detuned layers, haunting.
    d = 5.0
    t = t_axis(d)
    moan = sweep(85, 210, d, 0.6) + 0.5 * sweep(172, 431, d, 0.6) + 0.35 * sweep(43, 104, d, 0.6)
    moan = bp(dist(moan, 2), 70, 2000, 2) * np.sin(np.pi * t / d) ** 1.5
    moan += bp(noise(d), 400, 1200, 2) * np.sin(np.pi * t / d) * 0.3
    save("D_eerie_roar", tape(reverb(moan, 2.0, 0.6, 1.0), 0.01, 0.003), max_len=7.0)


if __name__ == "__main__":
    for f in (dir_a, dir_b, dir_c, dir_d):
        f()
