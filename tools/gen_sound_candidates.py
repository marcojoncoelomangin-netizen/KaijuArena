"""Procedurally synthesise Sound Board candidates (license-free, pure synthesis, no samples).
Heavy metal punch variants and creepy T-rex-style Kaiju roars. B and C punches are kept
as committed WAVs from an earlier pass. Run:
    uv run --with numpy --with scipy python tools/gen_sound_candidates.py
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


def drift_noise(d, rate, depth):
    """Slow random wobble (for pitch jitter), roughly +-depth."""
    return norm(lp(noise(d), rate, 2)) * depth


def rasp(x, rate, depth):
    """Rough, torn-throat texture: amplitude-modulate by band-limited noise."""
    m = np.abs(norm(bp(noise(len(x) / SR), rate * 0.5, rate * 1.5, 2)))
    return x * (1 - depth + depth * m)


def rattle(d, rate_fn, sharp=40.0):
    """Glottal-fry pulse train (throat rattle) as an amplitude envelope, 0..1."""
    t = t_axis(d)
    ph = np.cumsum(rate_fn(t) * (1 + drift_noise(d, 6, 0.15))) / SR
    return np.exp(-(ph % 1.0) * sharp / 10.0)


def beast(d, f0_fn, formants, grit=0.6, drive=3.0, breath=0.3, jitter=0.04):
    """Animal vocal tract: jittery saw + subharmonic through formant band-passes, saturated."""
    t = t_axis(d)
    f0 = f0_fn(t) * (1 + drift_noise(d, 9, jitter))
    ph = 2 * np.pi * np.cumsum(f0) / SR
    src = signal.sawtooth(ph) + 0.5 * signal.sawtooth(ph / 2) + grit * noise(d)
    out = sum(a * bp(src, f * 0.85, f * 1.15, 2) for f, a in formants)
    out += breath * bp(noise(d), 250, 3500, 2)
    return dist(norm(out) * drive, drive)


def contour(points):
    """Piecewise-linear pitch contour from (time, Hz) pairs."""
    ts, fs = zip(*points)
    return lambda t: np.interp(t, ts, fs)


def swell(d, a, r):
    t = t_axis(d)
    return np.clip(t / a, 0, 1) ** 1.5 * np.clip((d - t) / r, 0, 1) ** 1.2


# ---------- punches: heavier metal hits building on B (cinematic) and C (industrial) ----------
def punches():
    # D: thick steel-on-steel slam. Dense low-mid plate modes, broadband smack, sub thump, short room.
    d = 1.6
    modes = metallic(d, [118, 167, 239, 311, 422, 587, 733, 941],
                     [9, 8, 10, 11, 13, 15, 18, 22], [0.9, 0.8, 0.7, 0.6, 0.5, 0.4, 0.3, 0.2])
    smack = hp(noise(0.05), 300) * env_exp(0.05, 60) * 1.6
    sub = sweep(95, 34, d, 2.5) * env_exp(d, 4) * 1.4
    x = dist(mix(modes, smack, sub) * 1.6, 3)
    save("punch_D_steel_slam", reverb(x, 0.5, 0.22, 3))

    # E: deep sub thump with a crunchy, distorted transient on top.
    d = 2.0
    sub = sweep(70, 24, d, 2.0) * env_exp(d, 2.2) * 1.6
    body = lp(noise(0.5), 500) * env_exp(0.5, 9)
    crunch = crush(dist(mix(hp(noise(0.12), 600) * env_exp(0.12, 30),
                            metallic(0.12, [480, 910, 1630], [30, 35, 40], [0.6, 0.5, 0.4])) * 4, 6), 11025, 5)
    crunch = signal.resample_poly(crunch, SR, 11025)  # back to 44.1k to layer
    x = mix(sub, body, crunch * 0.9)
    save("punch_E_sub_crunch", compress(x, 0.2, 6))

    # F: hard clank with a short metallic ring-off (beating partial pairs), like C hit harder.
    d = 2.2
    hit = mix(sweep(130, 40, 0.7) * env_exp(0.7, 8) * 1.2, noise(0.03) * env_exp(0.03, 120),
              metallic(0.5, [205, 380, 640], [12, 14, 18], [0.8, 0.6, 0.4]))
    ring = metallic(d, [1180, 1187, 1730, 1741, 2590, 2604, 3420],
                    [3.5, 3.5, 4.5, 4.5, 6, 6, 8], [0.3, 0.3, 0.22, 0.22, 0.15, 0.15, 0.08])
    x = mix(dist(hit * 2, 3), at(ring, 0.01))
    save("punch_F_clank_ring_off", reverb(x, 0.7, 0.25, 2.5))


# ---------- roars: creepy, T-rex / hybrid-predator inspired (pure synthesis) ----------
def roars():
    # A: rex bellow. Throat rattle opens into a huge chesty bellow that rises then sags, long decay.
    d = 5.0
    t = t_axis(d)
    chest = beast(d, contour([(0, 32), (1.2, 42), (3.0, 38), (5, 26)]), [(140, 1), (330, 0.8), (620, 0.4)], 0.4, 3)
    bellow = beast(d, contour([(0, 55), (0.8, 85), (1.8, 118), (3.2, 96), (5, 60)]),
                   [(420, 1), (900, 0.8), (1700, 0.5), (2600, 0.25)], 0.7, 4, 0.4)
    rat = rattle(d, lambda t: 18 + 6 * t / d)
    lead = np.clip(1 - t / 1.0, 0, 1)  # rattle dominates the opening, then the bellow takes over
    voice = chest * (lead * rat + (1 - lead) * (0.75 + 0.25 * rat)) + rasp(bellow, 60, 0.6) * 0.8 * np.clip((t - 0.5) / 0.7, 0, 1)
    save("roar_A_rex_bellow", reverb(voice * swell(d, 0.25, 2.2), 1.8, 0.45, 1.3), max_len=7.0)

    # B: hybrid shriek. Low snarl, then a piercing, ragged high shriek layered on top, cold and nasty.
    d = 4.5
    t = t_axis(d)
    snarl = beast(d, contour([(0, 48), (2, 60), (4.5, 40)]), [(300, 1), (700, 0.7)], 0.8, 4)
    shriek = beast(d, contour([(0, 380), (0.7, 820), (1.6, 960), (2.8, 700), (4.5, 420)]),
                   [(1900, 1), (3100, 0.8), (4700, 0.4)], 1.2, 5, 0.5, 0.06)
    shriek = rasp(shriek, 90, 0.75) * np.clip((t - 0.35) / 0.4, 0, 1)
    low = sweep(36, 28, d, 1) * 0.5
    save("roar_B_hybrid_shriek",
         reverb(mix(snarl * 0.8, shriek * 0.75, low) * swell(d, 0.15, 1.8), 1.6, 0.42, 1.4), max_len=6.5)

    # C: stalker. Slow, creepy throat-rattle purr that builds into a short, wet snarl, very close and spooky.
    d = 5.5
    t = t_axis(d)
    purr = beast(d, contour([(0, 28), (3, 34), (5.5, 30)]), [(180, 1), (420, 0.6)], 0.3, 2.5, 0.15)
    purr *= rattle(d, lambda t: 11 + 10 * (t / d) ** 2, 55)
    breath = bp(noise(d), 600, 2400, 2) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.45 * t)) * 0.25
    sn_d = 1.6
    snarl = beast(sn_d, contour([(0, 90), (0.4, 170), (1.6, 70)]), [(800, 1), (1500, 0.8), (2900, 0.4)], 1.0, 5, 0.5)
    snarl = rasp(snarl, 70, 0.7) * swell(sn_d, 0.05, 1.0)
    x = mix(purr * swell(d, 1.5, 0.8) * 0.8 + breath * ramp(d, 1), at(snarl, 3.6))
    save("roar_C_stalker_rattle", reverb(x, 1.2, 0.35, 1.5), max_len=7.0)

    # D: titan. Everything stacked: chest rumble, bellow, high rasp and rattle, dropping in pitch into a long hall tail.
    d = 6.0
    t = t_axis(d)
    pitch = np.interp(t, [0, 1.5, 6], [1.0, 1.08, 0.7])
    chest = beast(d, lambda t: 30 * np.interp(t, [0, 1.5, 6], [1.0, 1.08, 0.7]), [(120, 1), (280, 0.8), (540, 0.4)], 0.5, 3)
    bellow = beast(d, contour([(0, 70), (1.5, 105), (6, 62)]), [(500, 1), (1100, 0.7), (2000, 0.4)], 0.8, 4)
    high = beast(d, contour([(0, 300), (1.2, 620), (6, 330)]), [(2200, 1), (3600, 0.6)], 1.2, 5, 0.3, 0.07)
    rat = rattle(d, lambda t: 22 * np.interp(t, [0, 6], [1.0, 0.6]))
    sub = sweep(34, 22, d, 1) * pitch * 0.7
    x = mix(chest * (0.6 + 0.4 * rat), rasp(bellow, 55, 0.6) * 0.75, rasp(high, 100, 0.8) * 0.35, sub)
    save("roar_D_titan_layered", reverb(dist(x * swell(d, 0.4, 2.8), 1.8), 2.2, 0.5, 1.1), max_len=8.0)


if __name__ == "__main__":
    punches()
    roars()


