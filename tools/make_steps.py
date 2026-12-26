"""Cuts the recorded footsteps to game-ready clips (needs numpy, soundfile).
Usage: python tools/make_steps.py <folder with the two unpacked recordings> assets/audio
Sources (CC0): Fantozzi's Footsteps, and 42 Snow and Gravel Footsteps, both on opengameart.org"""
import glob, sys, wave
import numpy as np, soundfile as sf
SR = 44100
src, out = sys.argv[1:3]

def load(f):
    x, r = sf.read(f, always_2d=True); x = x.mean(1)
    return np.interp(np.arange(0, len(x) / r, 1 / SR), np.arange(len(x)) / r, x)
def shape(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(f / np.sqrt(1 + (np.maximum(q, 1) / hi) ** 4) / np.sqrt(1 + (lo / np.maximum(q, 1)) ** 4), len(x))
def loud(x):
    """A-weighted level of the loudest 80 ms."""
    f = np.fft.rfft(x); q = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1) ** 2
    a = 12194**2 * q**2 / ((q + 20.6**2) * np.sqrt((q + 107.7**2) * (q + 737.9**2)) * (q + 12194**2)) * 1.26
    e = np.convolve(np.fft.irfft(f * a, len(x)) ** 2, np.ones(3528) / 3528, 'same')
    return 10 * np.log10(e.max() + 1e-12)
def save(name, x):
    with wave.open(f'{out}/{name}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())

if __name__ == '__main__':
    # surface: files, seconds kept, high cut (softens hard heels)
    for name, pat, keep, hi in (('stone', '**/flac/*Stone*.flac', 0.30, 4200), ('sand', '**/flac/*Sand*.flac', 0.32, 6000), ('snow', '**/*gravel_[01]*.flac', 0.36, 6000)):
        clips = [load(f) for f in sorted(glob.glob(f'{src}/{pat}', recursive=True))]
        clips = [c for c in clips if len(c) > SR * 0.15][:6]
        for i, x in enumerate(clips):
            x = shape(x, 60, hi)
            e = np.abs(x); a = max(0, int(np.argmax(e > e.max() * 0.12)) - 200)
            x = x[a:a + int(SR * keep)]
            x[:150] *= np.linspace(0, 1, 150)
            k = int(len(x) * 0.45); x[-k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
            x = x * 10 ** ((-26 - loud(x)) / 20)        # every step equally loud
            m = np.abs(x).max()
            if m > 0.95: x *= 0.95 / m
            save(f'{name}{i}', x)
            print(f'{name}{i} {len(x) / SR:.2f}s peak {np.abs(x).max():.2f} level {loud(x):.1f}')
    # Slide: many overlapping scraps of the sand and stone recordings, fading as you slow down.
    rng = np.random.default_rng(3)
    grains = [shape(load(f), 120, 5000) for f in sorted(glob.glob(f'{src}/**/flac/*.flac', recursive=True)) if 'Fantozzi' in f]
    for n in range(2):
        D = int(SR * 0.95); y = np.zeros(D)
        for at in np.arange(0, 0.85, 0.012):
            g = grains[rng.integers(len(grains))]; L = int(SR * 0.09)
            i = rng.integers(0, max(1, len(g) - L)); p = g[i:i + L]; p = p / (np.sqrt((p ** 2).mean()) + 1e-4)
            a = int(at * SR); m = min(len(p), D - a)
            y[a:a + m] += (p * np.hanning(len(p)))[:m] * min(1, 0.3 + at * 12) * np.exp(-at / 0.42)
        y = np.tanh(y / np.abs(y).max() * 1.5)
        y *= 10 ** ((-22 - loud(y)) / 20)
        save(f'slide{n}', y); print(f'slide{n} peak {np.abs(y).max():.2f} level {loud(y):.1f}')
