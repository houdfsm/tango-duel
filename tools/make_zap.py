"""Makes the two electric sounds of the paralyze grenade (needs numpy, scipy, soundfile). Usage: python tools/make_zap.py assets/audio"""
import sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, lfilter, sosfilt

R = 44100
rng = np.random.default_rng(7)
out = sys.argv[1]


def bp(x, lo, hi): return sosfilt(butter(2, [lo, min(hi, R * 0.49)], "band", fs=R, output="sos"), x)
def hp(x, lo): return sosfilt(butter(2, lo, "high", fs=R, output="sos"), x)
def norm(x, peak): return x / np.abs(x).max() * peak


def crackle(n, rate, lo, hi):
    """Random sparks, each one ringing for a moment."""
    x = np.zeros(n)
    at = 0
    while True:
        at += rng.exponential(1 / rate) * R
        if at >= n:
            break
        i = int(at)
        x[i:i + 3] += rng.choice([-1, 1]) * rng.uniform(.25, 1)
    y = np.zeros(n)
    for f in (1700, 2900, 4300, 6900):
        w = 2 * np.pi * f / R
        q = np.exp(-np.pi * f / 9 / R)
        y += lfilter([1 - q], [1, -2 * q * np.cos(w), q * q], x)
    y += 0.5 * hp(x, 2500)
    return bp(y, lo, hi)


def buzz(n, f0, gate):
    """The hum of high voltage, breaking off all the time."""
    x = np.arange(n) / R
    j = np.cumsum(rng.normal(0, 1, n))
    j = bp(j - j.mean(), 2, 40)
    j /= np.abs(j).max() + 1e-9
    ph = 2 * np.pi * np.cumsum(f0 * (1 + 0.04 * j)) / R
    s = np.tanh(4 * np.sin(ph)) * 0.6 + 0.4 * np.sign(np.sin(2 * ph + 0.7))
    g = np.repeat(rng.random(n // int(R / gate) + 2) ** 1.6, int(R / gate))[:n]
    g = sosfilt(butter(1, 300, fs=R, output="sos"), g)
    return bp(s, 180, 6500) * g


def save(name, x, fade):
    k = int(fade * R)
    x[-k:] *= np.linspace(1, 0, k)
    sf.write(f"{out}/{name}.wav", x.astype("float32"), R, subtype="PCM_16")


# the grenade goes off
n = int(1.25 * R)
t = np.arange(n) / R
crack = hp(rng.normal(0, 1, n), 900) * np.exp(-t / 0.018)
low = np.sin(2 * np.pi * np.cumsum(150 * np.exp(-t * 9) + 42) / R) * np.exp(-t / 0.12)
arc = norm(crackle(n, 240, 700, 14000), 1) * np.exp(-t / 0.33)
hum = norm(buzz(n, 110, 38), 1) * np.exp(-t / 0.42) * (1 - np.exp(-t / 0.004))
whoosh = bp(rng.normal(0, 1, n), 500, 9000) * np.exp(-((t - 0.05) / 0.05) ** 2) * 0.4
save("zap", norm(np.tanh(1.5 * (norm(crack, .9) + 0.75 * low + 0.8 * arc + 0.55 * hum + whoosh)), 0.92), 0.1)
# short sparks while somebody stands there paralyzed
n = int(0.34 * R)
t = np.arange(n) / R
s = norm(crackle(n, 170, 1200, 14000), 1) * 0.8 + norm(buzz(n, 120, 45), 1) * 0.5
s *= np.minimum(1, t / 0.01) * np.exp(-t / 0.16)
save("shock", norm(np.tanh(1.4 * s), 0.8), 0.04)
