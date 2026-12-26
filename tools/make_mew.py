"""Makes the "bye bye" beat of the mewing emote (needs numpy, scipy, soundfile). Usage: python tools/make_mew.py assets/audio
The tune, the drums, the bass and the synthesizer are made here. The two voices in tools/voice are free recordings (CC0) from
freesound.org: owstu sings "bye bye", Alivvie says "bye-bye". They are cut into syllables and sung on the notes of this tune."""
import os, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, sosfiltfilt, fftconvolve

R = 44100
BPM = 144
STEP = 60 / BPM / 4 * R          # a sixteenth note in samples
BARS = 8
N = int(round(BARS * 16 * STEP))
HERE = os.path.dirname(os.path.abspath(__file__))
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


class Bye:
    """One recorded "bye" that can be sung on any note and for any time. Every swing of the vocal cords is cut out on its own;
    set down closer together they sound higher, used twice they last longer, and the mouth keeps its shape."""
    def __init__(s, file, start, end, about):
        x, r = sf.read(os.path.join(HERE, "voice", file)); assert r == R; x = x if x.ndim == 1 else x.mean(1)
        x = sosfiltfilt(butter(2, 120, "high", fs=R, output="sos"), x); x = x / np.abs(x).max()
        ground = sosfiltfilt(butter(4, [about * 0.62, about * 1.42], "band", fs=R, output="sos"), x)          # the ground tone alone: one top for every swing
        a, b = int(start * R), int(end * R); x, g = x[a:b], ground[a:b]
        loud = np.sqrt(np.maximum(sosfiltfilt(butter(1, 18, fs=R, output="sos"), x ** 2), 0)); x = x / (loud + 0.02) ** 0.72; s.x = x / np.percentile(np.abs(x), 99.5)
        m = np.where((g[1:-1] > g[:-2]) & (g[1:-1] >= g[2:]) & (g[1:-1] > 0.04 * g.max()))[0] + 1; p = R / about
        ok = [int(np.argmax(g[m]))]          # from the clearest swing on to both sides: the next one has to come about as long after it as the last one did
        for side in (1, -1):
            i, gap = ok[0], p
            while True:
                near = [k for k in (range(i + 1, min(i + 4, len(m))) if side > 0 else range(max(0, i - 3), i)) if 0.80 * gap < abs(m[k] - m[i]) < 1.25 * gap]
                if not near: break
                k = min(near, key=lambda k: abs(abs(m[k] - m[i]) - gap)); gap = 0.5 * gap + 0.5 * abs(m[k] - m[i]); i = k; ok.append(k)
        m = m[sorted(set(ok))]
        m = m[(m > p) & (m < len(x) - p)]; off = np.arange(-int(p / 2), int(p / 2)); m = m + off[np.argmax([np.abs(s.x[np.clip(m + o, 0, len(x) - 1)]).sum() for o in off])]          # aim at the loudest moment of a swing
        s.m = m[(m > p) & (m < len(x) - p)]; s.p = np.convolve(np.pad(np.diff(s.m), 2, "edge"), np.ones(4) / 4, "valid")[:len(s.m)]

    def sing(s, note, steps, mouth=1.0, scoop=1.0, wave=0.0, cents=0.0, part=1.0):
        """mouth > 1 is a smaller mouth, scoop = half tones it comes from below, part = how much of the syllable is used."""
        on = int(s.m[0]); D = max(int(steps * STEP), on + int(0.03 * R)); out = np.zeros(D + 2000); q = int(s.p[0])
        out[:on] = s.x[:on]; out[on:on + q] += s.x[on:on + q] * (0.5 + 0.5 * np.cos(np.pi * np.arange(q) / q))          # the lips open: this stays as it was
        last = s.m[0] + (s.m[-1] - s.m[0]) * part; t = float(on); first = True
        while t < D:
            u = (t - on) / (D - on); k = int(np.argmin(np.abs(s.m - (on + u * (last - on))))); T = s.p[k]; L = T / mouth
            n = np.arange(int(np.ceil(t - L)), int(np.floor(t + L)) + 1); n = n[(n >= 0) & (n < len(out))]; j = n - t; w = 0.5 + 0.5 * np.cos(np.pi * j / L)
            if first: w[j < 0] = 0.5 - 0.5 * np.cos(np.pi * np.clip(1 + j[j < 0] / L, 0, 1))
            out[n] += w * np.interp(s.m[k] + j * mouth, np.arange(len(s.x)), s.x); first = False
            f = hz(note + cents / 100 - scoop * np.exp(-(t - on) / (0.018 * R)) + wave * np.sin(2 * np.pi * 5.6 * t / R) * np.clip((t - on) / R / 0.25 - 0.6, 0, 1)); t += R / f
        x = out[:D]; loud = np.sqrt(np.maximum(sosfiltfilt(butter(1, 14, fs=R, output="sos"), x ** 2), 0)); return fade(x / (loud + 0.12) ** 0.6 * 0.5, 0.002, min(0.045, D / R * 0.3))


SOFT = [Bye("bye_bye_owstu.ogg", 0.012, 0.47, 246), Bye("bye_bye_owstu.ogg", 0.592, 1.075, 218)]
CUTE = [Bye("bye_bye_alivvie.ogg", 0.060, 0.254, 386), Bye("bye_bye_alivvie.ogg", 0.402, 1.045, 322)]


# --- instruments ---
def kick():
    t = np.arange(int(0.26 * R)) / R; ph = 2 * np.pi * np.cumsum(47 + 150 * np.exp(-t / 0.022)) / R; x = np.sin(ph) * np.exp(-t / 0.10); x += 0.35 * flt(rng.normal(0, 1, len(t)), "high", 2500) * np.exp(-t / 0.004); return fade(np.tanh(2.2 * x), 0.0005, 0.03)


def clap():
    n = int(0.30 * R); t = np.arange(n) / R; e = sum(np.where(t >= d, np.exp(-(t - d) / 0.006), 0) for d in (0, 0.011, 0.021)) + np.where(t >= 0.030, np.exp(-(t - 0.030) / 0.075), 0); return fade(flt(flt(rng.normal(0, 1, n), "high", 850), "low", 7500) * e, 0.0003, 0.03) * 0.55


def hat(long=0.03):
    n = int(long * 5 * R); t = np.arange(n) / R; return fade(flt(rng.normal(0, 1, n), "high", 7800, 4) * np.exp(-t / long), 0.0003, 0.01) * 0.6


def bass(note, steps, before=None):
    n = int(steps * STEP); t = np.arange(n) / R; f = np.full(n, hz(note)); f = f if before is None else f * (hz(before) / hz(note)) ** np.exp(-t / 0.035); x = np.sin(2 * np.pi * np.cumsum(f) / R)
    return fade(flt(np.tanh(3.6 * x * np.exp(-t / 0.55)) + 0.22 * np.tanh(9 * x) * np.exp(-t / 0.16), "low", 2200), 0.003, 0.03)


def shh(steps):
    n = int(steps * STEP); x = flt(flt(rng.normal(0, 1, n), "band", [2300, 8200]), "band", [2600, 7000], 1); t = np.arange(n) / n; e = np.sin(np.pi * np.clip(t * 1.05, 0, 1)) ** 0.7 * (0.75 + 0.25 * np.sin(t * 9)); x *= e; return fade(x / np.abs(x).max(), 0.03, 0.10)


def rise(steps):
    n = int(steps * STEP); t = np.arange(n) / n; x = rng.normal(0, 1, n); lo, hi = flt(x, "band", [500, 1800]), flt(x, "band", [2500, 9000]); return fade((lo * (1 - t) + hi * t) * t ** 2.2, 0.01, 0.004) * 0.5


def pad(notes, steps):
    n = int(steps * STEP + 0.4 * R); t = np.arange(n) / R; x = np.zeros((n, 2))
    for k in notes:
        for d in (-0.11, -0.04, 0.05, 0.12): ph = hz(k + d) * t + rng.random(); s = 2 * (ph % 1) - 1; p = 0.5 + d * 3; x += s[:, None] * np.array([1 - p, p])
    x = np.stack([flt(x[:, i], "low", 1150, 2) for i in (0, 1)], 1); return x / np.abs(x).max() * np.minimum(1, np.minimum(t / 0.05, (n / R - t) / 0.4))[:, None]


def pluck(note):
    n = int(0.35 * R); t = np.arange(n) / R; f = hz(note); return fade(np.sin(2 * np.pi * f * t + 2.6 * np.exp(-t / 0.05) * np.sin(2 * np.pi * 3.01 * f * t)) * np.exp(-t / 0.11), 0.001, 0.05)


def lead(note, steps):
    """The synthesizer that answers the voice: two slightly different square waves, a little broken on purpose."""
    n = int(steps * STEP + 0.05 * R); t = np.arange(n) / R; x = sum(g * np.tanh(6 * np.sin(2 * np.pi * hz(note + d) * t + p)) for d, g, p in ((0, 1.0, 0), (0.09, 0.6, 1.1), (12.03, 0.22, 2.0)))
    x = np.repeat(x[::3], 3)[:n]; x = np.round(x * 7) / 7; return fade(flt(flt(x, "low", 4200), "high", 350) * np.exp(-t / 0.20), 0.002, 0.04) * 0.6


def room(x, long, wet):
    n = int(long * R); t = np.arange(n) / R; o = [x[:, i] + wet * fftconvolve(np.concatenate([x[:, i], x[:, i]]), flt(rng.normal(0, 1, n), "band", [400, 6500]) * np.exp(-t / (long * 0.28)) / 60)[len(x):len(x) * 2] for i in (0, 1)]; return np.stack(o, 1)


# --- the tune. One bass note and one chord for every bar, moving down, up and home again ---
ROOTS = [29, 25, 32, 27]
CHORDS = [(53, 56, 60, 67), (49, 56, 60, 65), (51, 56, 60, 63), (51, 55, 58, 65)]
KICKS = [0, 4, 8, 11, 14]
LOUD, BACK_OFF = 0.92, 0.60        # how far the voice stands in front, and how much the chords make room for it
CALL = {1: (68, 65), 2: (72, 68), 3: (70, 67)}            # "bye bye" falls like everybody calls it ...
BACK = {5: (65, 68), 6: (68, 72)}                         # ... and the second time round it comes back up
UNDER = {5: (65, 61), 6: (68, 63), 7: (67, 63)}           # a second voice below
ANSWER = {1: [(7, 72, 1), (8, 70, 2), (10, 68, 2), (12, 65, 3)], 2: [(7, 75, 1), (8, 72, 2), (10, 70, 2), (12, 72, 3)], 3: [(7, 70, 1), (8, 67, 2), (10, 70, 2), (12, 72, 2), (14, 75, 2)]}

drums, low, sing, soft = Mix(), Mix(), Mix(), Mix()
duck = np.ones(N)
K, C = kick(), clap()


def cute(which, note, steps, at, gain=1.0, echo=0.0, **k):
    """The bright voice, sung three times at once: once in the middle and twice at the sides, never quite the same."""
    at -= 0.17 if which == 0 else 0.0          # the first syllable needs a moment to be loud
    sing.add(CUTE[which].sing(note, steps, 1.07, **k), at, 0.92 * gain)
    for side, cents, late, mouth in ((-0.8, -11, 0.11, 1.03), (0.8, 12, 0.17, 1.13)): sing.add(CUTE[which].sing(note, steps, mouth, cents=cents, **k), at + late, 0.30 * gain, side)
    for i in range(1, 4 if echo else 1): sing.add(flt(flt(CUTE[which].sing(note, min(steps, 3), 1.07, **k), "high", 700), "low", 3600), at + 3 * i, echo * 0.55 ** (i - 1), 0.7 * (-1) ** i)


for bar in range(BARS):
    o = bar * 16; quiet = bar % 4 == 0          # every fourth bar holds its breath: the finger is on the lips
    if quiet:
        sing.add(shh(7), o, 0.42); drums.add(K, o, 0.9); soft.add(rise(8), o + 8, 0.45)
        for i in range(8, 16): drums.add(hat(0.012 + 0.003 * (i - 8)), o + i, 0.10 + 0.05 * (i - 8), 0.4 * (-1) ** i)
        for i, s in enumerate((14, 14.5, 15, 15.5)): drums.add(C, o + s, 0.25 + 0.12 * i)
        for which, note, under, steps, s in ((0, 65, 60, 2.9, 8), (1, 60, 60, 4.6, 11)):          # close to your ear, before it starts: the bright voice low and calm, the sung one underneath
            sing.add(CUTE[which].sing(note, steps, 1.0, wave=0.12 if which else 0), o + s - (0 if which else 0.17), 0.95)
            y = SOFT[which].sing(under, steps, 1.02); y = y + 3.0 * flt(y, "high", 1000, 1)
            for side in (-0.6, 0.6): sing.add(y, o + s - (0.31 if which else 0.47) + 0.06 + 0.06 * side, 0.20, side)
    else:
        for s in KICKS: drums.add(K, o + s, 1.0)
        for s in (4, 12): drums.add(C, o + s, 0.80)
        for s in range(0, 16, 2): drums.add(hat(0.022), o + s + (0.12 if s % 4 else 0), 0.34 if s % 4 else 0.20, 0.25)
        for s in ((10, 10.67, 11.33) if bar % 2 else (6, 6.5, 7, 7.5)): drums.add(hat(0.014), o + s, 0.22, -0.4)
        drums.add(hat(0.075), o + 14, 0.30, -0.2)
        if bar % 4 == 1: drums.add(hat(0.42), o, 0.34, 0.3); drums.add(hat(0.42), o, 0.34, -0.3)
        a, b = CALL[bar % 4]; cute(0, a, 2.7, o); cute(1, b, 4.2, o + 3, echo=0.16)
        if bar in UNDER:
            for w, s, l in ((0, 0, 2.7), (1, 3, 4.0)): sing.add(CUTE[w].sing(UNDER[bar][w], l, 1.0), o + s + 0.06, 0.34, 0.35)
        if bar in BACK: a, b = BACK[bar]; cute(0, a, 2.7, o + 8, 0.92); cute(1, b, 4.2, o + 11, 0.92, wave=0.15)
        if bar == 7:                            # b-b-b-b-bye ... and then somebody says shh
            for i, (s, note) in enumerate(((8, 67), (9, 67), (10, 70), (11, 70), (12, 72), (12.5, 72), (13, 72), (13.5, 72), (14, 75), (14.5, 75), (15, 75), (15.5, 75))): sing.add(CUTE[0].sing(note, 0.95 if s < 12 else 0.5, 1.07, part=0.6 if s < 12 else 0.35), o + s, 0.62 + 0.02 * i, 0.45 * (-1) ** i)
        for s, note, l in ANSWER[bar % 4] if bar < 4 else []: soft.add(lead(note, l), o + s, 0.40, 0.25 * (-1) ** s); soft.add(lead(note, l * 0.7), o + s + 3, 0.12, -0.6 * (-1) ** s)
    hit = [0] if quiet else KICKS
    for s in hit: i = int((o + s) * STEP); t = np.arange(N) / R; d = (t - i / R) % (N / R); duck = np.minimum(duck, 1 - 0.80 * np.exp(-d / 0.075))
    root, was = ROOTS[bar % 4], ROOTS[(bar - 1) % 4]
    if quiet: low.add(bass(root, 7, was + 12), o, 0.75)
    else:
        for s, l, up in ((0, 4, 0), (4, 3, 0), (7, 1, 12), (8, 3, 0), (11, 3, 0), (14, 2, 12 if bar % 2 else 7)): low.add(bass(root + up, l), o + s, 0.95)
    p = pad(CHORDS[bar % 4], 16)
    for c in (0, 1): soft.b[int(o * STEP):int(o * STEP) + len(p), c] += p[:, c] * (0.50 if quiet else 0.40)
    for i, s in enumerate(range(2, 16, 4)): soft.add(pluck(CHORDS[bar % 4][(i * 3 + bar) % 4] + 24), o + s, 0.12, 0.6 * (-1) ** i); soft.add(pluck(CHORDS[bar % 4][(i * 3 + bar) % 4] + 24), o + s + 3, 0.05, -0.6 * (-1) ** i)

v = sing.loop(); v = np.stack([flt(np.concatenate([v[:, i], v[:, i]]), "high", 190)[N:] for i in (0, 1)], 1); v = v + 0.55 * np.stack([flt(v[:, i], "high", 3000, 1) for i in (0, 1)], 1); v = np.tanh(1.5 * v) / 1.25          # clear and close
v = room(v, 0.7, 0.55); s = room(soft.loop(), 1.2, 0.6); s = s + 0.9 * np.stack([flt(s[:, i], "high", 1800, 1) for i in (0, 1)], 1); d = drums.loop(); d = d + 0.45 * np.stack([flt(d[:, i], "band", [1800, 7000], 1) for i in (0, 1)], 1); b = low.loop(); g = duck[:, None]
free = 1 - BACK_OFF * np.clip(np.sqrt(np.maximum(sosfiltfilt(butter(1, 6, fs=R, output="sos"), (v ** 2).mean(1)), 0)) / 0.25, 0, 1)[:, None]          # chords and synthesizer step back while somebody sings
x = d * 0.80 + b * 0.54 * (0.25 + 0.75 * g) + v * LOUD * (0.70 + 0.30 * g) + s * 0.56 * (0.15 + 0.85 * g) * free
x = np.stack([flt(np.concatenate([x[:, i], x[:, i]]), "high", 28)[N:] for i in (0, 1)], 1)
x = np.tanh(x / np.percentile(np.abs(x), 99.7) * 1.05); x = x / np.abs(x).max() * 0.92
sf.write(sys.argv[1] + "/mewing.wav", x.astype("float32"), R, subtype="PCM_16")
print("mewing.wav %.2f s, loud %.3f, bars of %.3f s" % (N / R, np.sqrt((x ** 2).mean()), 16 * STEP / R))
