"""Cuts the game's gun sounds out of real recordings: "The Free Firearm Sound Library" (CC0),
https://opengameart.org/content/the-free-firearm-sound-library
usage: python tools/make_guns.py <folder "Prepared SFX Library"> [picture.png]

Every shot is a dry recording from close by plus the echo from a microphone further away. For each gun:
  <id>_0..2   your own gun, stereo       <id>_m0..2  somebody else's, mono       <id>_f0..1  far away, mono"""
import os, sys
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly, fftconvolve
from fractions import Fraction

LIB, OUT, SR = sys.argv[1], "assets/audio", 44100
rng = np.random.default_rng(3)
# id: close shots [(file, seconds)], echo shots, pitch, length, level (dB), share of the echo
GUNS = {
    "ak47": ([("AK-47/C_28P", 3.26), ("AK-47/C_28P", .61), ("AK-47/C_28P", 6.02)], [("AK-47/C_31P", .34), ("AK-47/C_31P", 4.40)], .97, 1.25, -9.0, .32),
    "m4a1": ([("AR-15/D_32P", .70), ("AR-15/D_32P", 5.64)], [("AR-15/D_24P", .55), ("AR-15/D_24P", 3.91)], 1.0, 1.15, -9.5, .32),
    "mp5": ([("Carl Gustav M45/G_31P", .30), ("Carl Gustav M45/G_31P", 3.50), ("Carl Gustav M45/G_31P", 6.72)], [("Carl Gustav M45/G_20P", .34), ("Carl Gustav M45/G_20P", 2.26), ("Carl Gustav M45/G_20P", 5.26)], 1.0, .85, -10.5, .45),
    "mac10": ([("PPSh/P_30P", .97), ("PPSh/P_30P", 4.37), ("PPSh/P_30P", 8.24)], [("Carl Gustav M45/G_20P", 2.26), ("Carl Gustav M45/G_20P", 5.26)], 1.05, .7, -11.0, .3),
    "shotgun": ([("Mossberg/N_30P", 1.69), ("Mossberg/N_30P", 4.96), ("Nova/O_21P", .43)], [("Mossberg/N_26P", .77), ("Mossberg/N_26P", 4.57), ("Nova/O_17P", .69)], .94, 2.0, -7.0, .7),
    "m700": ([("Mosin Nagant/M_21P", 1.03), ("Mosin Nagant/M_21P", 5.02), ("Mosin Nagant/M_21P", 9.15)], [("Mosin Nagant/M_26P", 1.14), ("Tikka/W_24P", .75), ("Mosin Nagant/M_26P", 6.10)], .92, 2.6, -6.5, .65),
    "m14": ([("SKS/U_14P", 3.58), ("SKS/U_14P", 6.75), ("SKS/U_14P", 10.21)], [("SKS/U_19P", 2.61), ("SKS/U_19P", 8.01), ("SKS/U_19P", 12.78)], .93, 1.7, -8.0, .7),
    "deagle": ([("Marlin 336/I_22P", .74), ("Marlin 336/I_22P", 7.00)], [("Marlin 336/I_17P", .60), ("Marlin 336/I_17P", 6.84)], .92, 1.6, -7.0, .5),
    "m1911": ([("1911/A_42P", .94), ("1911/A_42P", 5.00)], [("1911/A_34P", 1.54), ("1911/A_34P", 6.65)], .97, 1.2, -9.0, .3),
}
_c = {}
db = lambda x: 10 ** (x / 20)

def cut(name, t, pitch, secs):
    if name not in _c: _c[name] = sf.read(f"{LIB}/{name}.wav", always_2d=True)
    a, sr = _c[name]
    s = int((t - .03) * sr); x = a[max(0, s):s + int(sr * .09)]
    m = np.abs(x).max(1); on = max(0, s) + int(np.argmax(m > .25 * m.max())) - int(sr * .0015)      # exactly where the bang starts
    x = a[on:on + int(sr * (secs * pitch + .1))]
    f = Fraction(SR / (sr * pitch)).limit_denominator(400)
    x = resample_poly(x, f.numerator, f.denominator, axis=0)
    n = int(SR * secs); x = np.pad(x, ((0, max(0, n - len(x))), (0, 0)))[:n]
    return x / np.abs(x[:int(SR * .1)]).max()

def filt(x, kind, hz, order=2): return sosfilt(butter(order, hz, kind, fs=SR, output="sos"), x, axis=0)

def squash(x, amount, release=.11):
    """Brings up what follows the bang, the way an ear (and a film mixer) hears it."""
    p = np.abs(x).max(1); e = np.empty_like(p); k = np.exp(-1 / (SR * release)); v = 0.
    for i, q in enumerate(p):
        v = q if q > v else v * k
        e[i] = v
    return x * ((np.maximum(e, .004) / e.max()) ** -amount)[:, None]

def finish(x, level, fade=.35):
    n = len(x); f = int(SR * min(fade, n / SR * .5))
    x = x.copy(); x[-f:] *= (np.cos(np.linspace(0, np.pi, f)) * .5 + .5)[:, None]
    w = filt(x, "highpass", 120, 1); r = int(SR * .12)
    x = x * db(level) / np.sqrt((w[:r] ** 2).mean())
    return np.tanh(x * 1.05) * .97                                  # a soft ceiling instead of clipping

def room(secs, seed, rise=.03, top=1500):
    r = np.random.default_rng(seed); t = np.arange(int(SR * secs)) / SR
    x = r.standard_normal((len(t), 1)) * np.exp(-t * 6.9 / secs)[:, None] * np.minimum(1, t / rise)[:, None]
    x = filt(x, "lowpass", top); return x / np.sqrt((x ** 2).sum())

def write(name, x): sf.write(f"{OUT}/{name}.wav", x if x.shape[1] == 2 else x[:, 0], SR, subtype="PCM_16")

shown = {}
for g, (near, far, pitch, secs, level, echo) in GUNS.items():
    for i in range(3):
        c = cut(*near[i % len(near)], pitch * (1 + .012 * (i - 1)), secs); e = cut(*far[i % len(far)], pitch, secs)
        walls = fftconvolve(c, np.hstack([room(.45, 20 + i, .004, 5000), room(.45, 40 + i, .004, 5000)]), axes=0)[:len(c)]
        x = c + e * echo + walls / np.abs(walls).max() * .16          # the walls of the arena
        x = x + .55 * filt(x, "lowpass", 170)                         # weight in the chest
        x = squash(filt(x, "highpass", 35), .26 if echo < .5 else .36)
        t = np.arange(len(x)) / SR; wide = np.clip((t - .02) / .12, .15, .9)[:, None]
        m, s = x.mean(1, keepdims=True), (x[:, :1] - x[:, 1:]) * .5
        own = finish(np.hstack([m + s * wide, m - s * wide]), level)
        write(f"{g}_{i}", own); shown[g] = shown.get(g, own)
        write(f"{g}_m{i}", finish(m, level - .5))
    for i in range(2):
        e = cut(*far[i % len(far)], pitch * .97, max(1.6, secs + .5)).mean(1, keepdims=True)
        e = filt(filt(e, "lowpass", 2600), "highpass", 60)
        w = fftconvolve(e, room(1.3, i), axes=0)[:len(e)]
        write(f"{g}_f{i}", finish(squash(e / np.abs(e).max() + w / np.abs(w).max() * .6, .3), level - 2, .7))

# explosions and the rocket: the same blasts slowed down
for i in range(2):
    n = int(SR * 3.0); x = np.zeros((n, 2))
    for f, t, p, v in [("Tikka/W_29P", [.58, 5.66][i], .5, 1.0), ("Mossberg/N_26P", [.77, 4.57][i], .42, .9), ("Mosin Nagant/M_26P", [1.14, 6.10][i], .55, .8), ("Nova/O_17P", [.69, 3.70][i], .33, .6)]:
        x += cut(f, t, p, 3.0) * v
    x += .8 * filt(x, "lowpass", 110); x = squash(filt(x, "highpass", 28), .45, .2)
    m = x.mean(1, keepdims=True); w = fftconvolve(m, room(2.2, 9 + i), axes=0)[:n]
    write(f"explosion{i}", finish(m / np.abs(m).max() + w / np.abs(w).max() * .5, -4.5, 1.2))
r, _ = sf.read(f"{OUT}/rocket.wav", always_2d=True)
r = r.mean(1, keepdims=True); r = r / np.abs(r).max()
b = cut("Tikka/W_29P", .58, .8, len(r) / SR).mean(1, keepdims=True)
write("rpg7_0", finish(squash(b, .3) + r * .5, -8.0))

if len(sys.argv) > 2:
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (1500, 150 * len(shown)), (16, 18, 24)); d = ImageDraw.Draw(im)
    for k, (g, x) in enumerate(shown.items()):
        y = k * 150 + 75; m = x.mean(1); n = int(SR * 1.5 / 700)
        for px in range(min(700, len(m) // n)):
            q = np.abs(m[px * n:(px + 1) * n]).max(); d.line([px, y - q * 70, px, y + q * 70], fill=(255, 140, 60))
        for px in range(700):
            a = int(px / 700 * SR * 1.0); w = m[a:a + 2048]
            if len(w) < 2048: break
            p = np.abs(np.fft.rfft(w * np.hanning(2048)))
            for py in range(140):
                f = 40 * (400 ** (py / 140)); v = 20 * np.log10(p[int(f / SR * 2048)] + 1e-6); c = int(np.clip((v + 30) * 4.2, 0, 255))
                im.putpixel((790 + px, k * 150 + 145 - py), (c, c // 2, 255 - c if c > 20 else 0))
        q = m ** 2; e = 10 * np.log10(q[:int(SR * .12)].mean()); tl = 10 * np.log10(q[int(SR * .3):int(SR * .6)].mean() + 1e-12)
        d.text((4, k * 150 + 4), f"{g}  bang {e:.1f} dB  0.3-0.6s {tl:.1f} dB", fill="white")
    im.save(sys.argv[2])
