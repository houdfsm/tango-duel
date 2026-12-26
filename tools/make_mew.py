"""Makes the beat of the mewing emote (needs numpy, scipy, soundfile). Usage: python tools/make_mew.py assets/audio
Everything in it is made here: the melody, the drums, the bass, and a voice that never belonged to anybody and only says "mew"."""
import sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve

R = 44100
BPM = 144
STEP = 60 / BPM / 4 * R          # a sixteenth note in samples
BARS = 8
N = int(round(BARS * 16 * STEP))
rng = np.random.default_rng(21)


def flt(x, kind, f, o=2): return sosfilt(butter(o, f, kind, fs=R, output="sos"), x)
def hz(note): return 440 * 2 ** ((note - 69) / 12)          # note = number on the piano, 69 is the A in the middle
def fade(x, a, b):
    a, b = max(1, int(a * R)), max(1, int(b * R)); x = x.copy(); x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b); return x


class Mix:
    """Left and right, with an end that runs on into the beginning, so the loop has no seam."""
    def __init__(s): s.b = np.zeros((N * 2, 2))
    def add(s, x, step, gain=1.0, pan=0.0):
        i = int(round(step * STEP)); g = np.array([np.sqrt(0.5 * (1 - pan)), np.sqrt(0.5 * (1 + pan))]) * gain * 1.414; n = min(len(x), len(s.b) - i); s.b[i:i + n] += x[:n, None] * g
    def loop(s): return s.b[:N] + s.b[N:]


# --- instruments ---
def kick():
    t = np.arange(int(0.26 * R)) / R; ph = 2 * np.pi * np.cumsum(47 + 150 * np.exp(-t / 0.022)) / R; x = np.sin(ph) * np.exp(-t / 0.10); x += 0.35 * flt(rng.normal(0, 1, len(t)), "high", 2500) * np.exp(-t / 0.004); return fade(np.tanh(2.2 * x), 0.0005, 0.03)


def clap():
    n = int(0.30 * R); t = np.arange(n) / R; e = sum(np.where(t >= d, np.exp(-(t - d) / 0.006), 0) for d in (0, 0.011, 0.021)) + np.where(t >= 0.030, np.exp(-(t - 0.030) / 0.075), 0); return fade(flt(flt(rng.normal(0, 1, n), "high", 850), "low", 7500) * e, 0.0003, 0.03) * 0.55


def hat(long=0.03):
    n = int(long * 5 * R); t = np.arange(n) / R; return fade(flt(rng.normal(0, 1, n), "high", 7800, 4) * np.exp(-t / long), 0.0003, 0.01) * 0.6


def bass(note, steps, before=None):
    n = int(steps * STEP); t = np.arange(n) / R; f = np.full(n, hz(note)); f = f if before is None else f * (hz(before) / hz(note)) ** np.exp(-t / 0.035); x = np.sin(2 * np.pi * np.cumsum(f) / R)
    return fade(flt(np.tanh(3.2 * x * np.exp(-t / 0.55)) + 0.18 * np.tanh(9 * x) * np.exp(-t / 0.16), "low", 2400), 0.003, 0.03)


def voice(note, steps, bend=0.0, open_=1.0):
    """m - i - u: a hum with closed lips, then the mouth opens and gets round."""
    n = int(steps * STEP + 0.05 * R); t = np.arange(n) / R; d = n / R; vib = 0.10 * np.sin(2 * np.pi * 6.1 * t) * np.clip((t - 0.10) / 0.12, 0, 1); f = hz(note) * 2 ** ((bend * (t / d) ** 2 + vib - 1.3 * np.exp(-t / 0.018)) / 12); out = np.zeros(n)
    for det, g in ((0, 1.0), (0.10, 0.45), (-0.10, 0.45)):
        ph = np.cumsum(f * 2 ** (det / 12)) / R + rng.random(); saw = 2 * (ph % 1) - 1; out += g * saw
    src = flt(out, "low", 6500) + 0.05 * flt(rng.normal(0, 1, n), "high", 2500); u = np.clip((t - 0.045) / max(0.10, d - 0.10), 0, 1); shapes = [((270, 60, 1.0), (1100, 160, 0.10), (2300, 220, 0.05)), ((300, 70, 1.0), (2350, 160, 0.75), (3050, 220, 0.40)), ((330, 80, 1.0), (1650, 170, 0.60), (2600, 220, 0.25)), ((340, 80, 1.0), (900, 150, 0.60), (2350, 220, 0.14))]; at = np.where(t < 0.045, t / 0.045, 1 + 2 * u ** 0.8); y = np.zeros(n)
    for i, sh in enumerate(shapes):
        w = np.clip(1 - np.abs(at - i), 0, 1); z = sum(g * flt(src, "band", [max(60, c - b), c + b], 1) for c, b, g in sh); y += w * z * (0.55 if i == 0 else 1)
    return fade(np.tanh(1.8 * y / (np.abs(y).max() + 1e-9)), 0.012, min(0.06, d * 0.3)) * open_


def shh(steps):
    n = int(steps * STEP); x = flt(flt(rng.normal(0, 1, n), "band", [2300, 8200]), "band", [2600, 7000], 1); t = np.arange(n) / n; e = np.sin(np.pi * np.clip(t * 1.05, 0, 1)) ** 0.7 * (0.75 + 0.25 * np.sin(t * 9)); x *= e; return fade(x / np.abs(x).max(), 0.03, 0.10)


def pad(notes, steps):
    n = int(steps * STEP + 0.4 * R); t = np.arange(n) / R; x = np.zeros((n, 2))
    for k in notes:
        for d in (-0.11, -0.04, 0.05, 0.12): ph = hz(k + d) * t + rng.random(); s = 2 * (ph % 1) - 1; p = 0.5 + d * 3; x += s[:, None] * np.array([1 - p, p])
    x = np.stack([flt(x[:, i], "low", 1150, 2) for i in (0, 1)], 1); return x / np.abs(x).max() * np.minimum(1, np.minimum(t / 0.05, (n / R - t) / 0.4))[:, None]


def pluck(note):
    n = int(0.35 * R); t = np.arange(n) / R; f = hz(note); return fade(np.sin(2 * np.pi * f * t + 2.6 * np.exp(-t / 0.05) * np.sin(2 * np.pi * 3.01 * f * t)) * np.exp(-t / 0.11), 0.001, 0.05)


def room(x, long, wet):
    n = int(long * R); t = np.arange(n) / R; o = [x[:, i] + wet * fftconvolve(np.concatenate([x[:, i], x[:, i]]), flt(rng.normal(0, 1, n), "band", [300, 6500]) * np.exp(-t / (long * 0.28)) / 60)[len(x):len(x) * 2] for i in (0, 1)]; return np.stack(o, 1)


# --- the tune: steps, notes, lengths. Two bars of question, two of answer ---
TUNE = [[(0, 72, 3), (3, 75, 2), (5, 72, 1), (6, 70, 2), (8, 67, 4), (13, 70, 1), (14, 72, 2)], [(0, 77, 3), (3, 75, 3), (6, 72, 2), (8, 70, 2), (10, 72, 2), (12, 67, 3)],
        [(0, 72, 3), (3, 75, 2), (5, 79, 1), (6, 77, 2), (8, 75, 4), (13, 72, 1), (14, 70, 2)], [(0, 68, 3), (3, 70, 3), (6, 67, 2), (8, 65, 4), (12, 65, 1), (13, 65, 1), (14, 72, 2)]]
ROOTS = [29, 25, 32, 27]         # one bass note for every bar, moving down, up and home again
CHORDS = [(53, 56, 60, 67), (49, 56, 60, 65), (51, 56, 60, 63), (51, 55, 58, 65)]
KICKS = [0, 4, 8, 11, 14]

drums, low, sing, soft = Mix(), Mix(), Mix(), Mix()
duck = np.ones(N)
K, C = kick(), clap()
for bar in range(BARS):
    o = bar * 16; quiet = bar % 4 == 0          # every fourth bar holds its breath: the finger is on the lips
    if quiet:
        sing.add(shh(7), o, 0.55); drums.add(K, o, 0.9)
        for i in range(8, 16): drums.add(hat(0.012 + 0.003 * (i - 8)), o + i, 0.10 + 0.05 * (i - 8), 0.4 * (-1) ** i)
        for i, s in enumerate((12, 13, 14, 14.5, 15, 15.5)): drums.add(C, o + s, 0.18 + 0.09 * i)
    else:
        for s in KICKS: drums.add(K, o + s, 1.0)
        for s in (4, 12): drums.add(C, o + s, 0.80)
        for s in range(0, 16, 2): drums.add(hat(0.022), o + s + (0.12 if s % 4 else 0), 0.34 if s % 4 else 0.20, 0.25)
        for s in ((10, 10.67, 11.33) if bar % 2 else (6, 6.5, 7, 7.5)): drums.add(hat(0.014), o + s, 0.22, -0.4)
        drums.add(hat(0.075), o + 14, 0.30, -0.2)
    hit = [0] if quiet else KICKS
    for s in hit: i = int((o + s) * STEP); t = np.arange(N) / R; d = (t - i / R) % (N / R); duck = np.minimum(duck, 1 - 0.80 * np.exp(-d / 0.075))
    root, was = ROOTS[bar % 4], ROOTS[(bar - 1) % 4]
    if quiet: low.add(bass(root, 7, was + 12), o, 0.75)
    else:
        for s, l, up in ((0, 4, 0), (4, 3, 0), (7, 1, 12), (8, 3, 0), (11, 3, 0), (14, 2, 12 if bar % 2 else 7)): low.add(bass(root + up, l), o + s, 0.95)
    p = pad(CHORDS[bar % 4], 16)
    for c in (0, 1): soft.b[int(o * STEP):int(o * STEP) + len(p), c] += p[:, c] * (0.55 if quiet else 0.42)
    for s, note, l in TUNE[bar % 4]:
        if quiet and s < 8: continue
        sing.add(voice(note, l, -5 if l >= 4 else 0), o + s, 0.80, 0.12 * (-1) ** s)
        if bar >= 4: sing.add(voice(note + (12 if bar % 2 else 7), l * 0.8), o + s, 0.20, -0.5)
        if bar % 4 == 3 and s == 14:
            for i in range(1, 4): sing.add(voice(note, 0.5), o + 14 + i * 0.5, 0.5 - 0.1 * i, 0.4 * (-1) ** i)
    for i, s in enumerate(range(2, 16, 4)): soft.add(pluck(CHORDS[bar % 4][(i * 3 + bar) % 4] + 24), o + s, 0.16, 0.6 * (-1) ** i); soft.add(pluck(CHORDS[bar % 4][(i * 3 + bar) % 4] + 24), o + s + 3, 0.07, -0.6 * (-1) ** i)

v = room(sing.loop(), 0.9, 0.9); s = room(soft.loop(), 1.2, 0.6); d = drums.loop(); b = low.loop(); g = duck[:, None]
x = d * 0.80 + b * 0.62 * (0.25 + 0.75 * g) + v * 0.66 * (0.45 + 0.55 * g) + s * 0.50 * (0.15 + 0.85 * g)
x = np.stack([flt(np.concatenate([x[:, i], x[:, i]]), "high", 28)[N:] for i in (0, 1)], 1)
x = np.tanh(x / np.percentile(np.abs(x), 99.7) * 1.05); x = x / np.abs(x).max() * 0.92
sf.write(sys.argv[1] + "/mewing.wav", x.astype("float32"), R, subtype="PCM_16")
print("mewing.wav %.2f s, loud %.3f, bars of %.3f s" % (N / R, np.sqrt((x ** 2).mean()), 16 * STEP / R))
