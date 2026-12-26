"""Synthesises every sound effect in the game (needs numpy). Usage: python tools/make_audio.py assets/audio"""
import sys, wave
import numpy as np
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def noise(d): return rng.standard_normal(int(SR * d))
def env(d, tau, attack=0.0006):
    x = t(d); return np.minimum(1, x / attack) * np.exp(-x / tau)
def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (np.maximum(q, 1) / hi) ** 4) * (1 - 1 / (1 + (q / max(lo, 1)) ** 4))
    return np.fft.irfft(f * g, len(x))
def sweep(d, f0, f1, tau):
    x = t(d); f = f1 + (f0 - f1) * np.exp(-x / tau); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def mix(d, *parts):
    y = np.zeros(int(SR * d))
    for off, p in parts:
        i = int(off * SR); n = min(len(p), len(y) - i)
        if n > 0: y[i:i + n] += p[:n]
    return y
def norm(x): return x / (np.abs(x).max() + 1e-9)
def tail(x, d, wet, lo=150, hi=3500, tau=0.35):
    n = len(x) + int(SR * d); ir = band(noise(d), lo, hi) * np.exp(-t(d) / tau)
    m = 1 << int(np.ceil(np.log2(n + len(ir))))
    w = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[:n]
    y = np.zeros(n); y[:len(x)] = x
    return y + norm(w) * wet
def save(name, x, peak=0.9, drive=1.0):
    x = np.tanh(norm(x) * drive); x = norm(x) * peak
    k = min(400, len(x) // 4); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(f'{out}/{name}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())

def gun(name, crack, body, thump, tau, wet, d=0.5, drive=2.2, tl=0.7):
    c = band(noise(d), 1800, 12000) * env(d, 0.012) * crack
    b = band(noise(d), 180, 2600) * env(d, tau) * body
    th = sweep(d, 190, 48, 0.03) * env(d, tau * 1.5) * thump
    mech = band(noise(0.05), 2500, 9000) * env(0.05, 0.008) * 0.18
    save(name, tail(mix(d, (0, c * 0.35), (0, b * 1.3), (0, th), (0.055, mech)), tl, wet, tau=tl * 0.35), 0.92, drive)
gun('ar', 1.0, 1.0, 0.8, 0.045, 0.22)
gun('smg', 1.1, 0.8, 0.45, 0.028, 0.14, 0.35, tl=0.45)
gun('shotgun', 0.9, 1.5, 1.3, 0.085, 0.38, 0.6, 3.0, 0.9)
gun('sniper', 1.5, 1.3, 1.3, 0.09, 0.55, 0.7, 3.2, 1.5)
gun('lmg', 0.9, 1.1, 1.0, 0.05, 0.24)
gun('pistol', 1.1, 0.85, 0.55, 0.035, 0.2, 0.4, tl=0.5)
gun('revolver', 1.2, 1.2, 1.2, 0.07, 0.4, 0.6, 2.8, 0.9)

d = 0.4
save('plasma', tail((sweep(d, 1900, 220, 0.05) + 0.5 * sweep(d, 2870, 330, 0.05)) * env(d, 0.07) + band(noise(d), 900, 6000) * env(d, 0.03) * 0.25, 0.4, 0.2), 0.7, 1.6)
d = 1.0
save('rocket', tail(band(noise(d), 120, 2200) * env(d, 0.22, 0.01) + sweep(d, 160, 50, 0.06) * env(d, 0.12), 0.8, 0.3), 0.9, 2)
d = 1.6
save('explosion', tail(band(noise(d), 25, 900) * env(d, 0.28) * 1.6 + sweep(d, 120, 28, 0.12) * env(d, 0.35) * 1.4 + band(noise(d), 1500, 9000) * env(d, 0.03) * 0.3, 1.4, 0.5, 40, 1400, 0.5), 0.95, 3)
d = 0.35
wh = band(noise(d), 700, 5000) * np.exp(-((t(d) - 0.11) / 0.05) ** 2)
save('swing', wh, 0.5)
save('slash_hit', mix(0.4, (0, band(noise(0.2), 400, 5000) * env(0.2, 0.03)), (0, sweep(0.3, 2400, 2100, 0.1) * env(0.3, 0.07) * 0.3), (0, sweep(0.2, 150, 60, 0.03) * env(0.2, 0.05))), 0.8, 1.8)

def click(f, tau, a): return (band(noise(0.08), f, f * 3) * env(0.08, tau) + 0.3 * sweep(0.08, f, f * 0.8, 0.02) * env(0.08, tau * 1.6)) * a
save('mag_out', mix(0.25, (0, click(1800, 0.008, 0.8)), (0.05, band(noise(0.12), 500, 2500) * env(0.12, 0.04, 0.02) * 0.4)), 0.45)
save('mag_in', mix(0.25, (0, click(900, 0.014, 1)), (0.035, click(2400, 0.007, 0.8))), 0.55)
save('bolt', mix(0.35, (0, click(2000, 0.01, 0.8)), (0.12, click(1400, 0.013, 1))), 0.5)
save('empty', click(3000, 0.006, 1), 0.35)
save('switch', mix(0.2, (0, band(noise(0.15), 600, 3500) * env(0.15, 0.04, 0.02) * 0.5), (0.07, click(2200, 0.007, 0.7))), 0.35)
for i in range(4):
    save(f'impact{i}', mix(0.25, (0, band(noise(0.2), 500 + 300 * i, 7000) * env(0.2, 0.02)), (0.0, sweep(0.2, 2600 - 300 * i, 900, 0.04) * env(0.2, 0.03) * 0.25)), 0.6)
save('land', mix(0.3, (0, band(noise(0.25), 60, 700) * env(0.25, 0.05)), (0, sweep(0.2, 110, 50, 0.03) * env(0.2, 0.05))), 0.55)
save('hit', mix(0.12, (0, sweep(0.1, 1500, 1200, 0.03) * env(0.1, 0.018)), (0, band(noise(0.1), 2500, 8000) * env(0.1, 0.008) * 0.6)), 0.5)
save('headshot', mix(0.4, (0, sweep(0.35, 2500, 2400, 0.1) * env(0.35, 0.08)), (0, sweep(0.35, 3760, 3700, 0.1) * env(0.35, 0.06) * 0.5), (0, band(noise(0.1), 2500, 8000) * env(0.1, 0.01) * 0.7)), 0.6)
save('hurt', mix(0.3, (0, band(noise(0.25), 120, 1200) * env(0.25, 0.04)), (0, sweep(0.25, 170, 70, 0.04) * env(0.25, 0.06))), 0.7, 1.5)
save('shield_hit', mix(0.35, (0, sweep(0.3, 900, 1500, 0.05) * env(0.3, 0.06) * 0.6), (0, band(noise(0.3), 2000, 9000) * env(0.3, 0.03) * 0.5)), 0.5)
gl = mix(1.0, *[(rng.uniform(0, 0.12), np.sin(2 * np.pi * rng.uniform(1800, 6500) * t(0.7)) * env(0.7, rng.uniform(0.04, 0.2)) * rng.uniform(0.2, 0.6)) for _ in range(26)])
save('shield_break', gl + mix(1.0, (0, band(noise(0.3), 1500, 10000) * env(0.3, 0.05))), 0.75)
def gulp(f): 
    x = t(0.2); return np.sin(2 * np.pi * np.cumsum(f * (1 + 0.9 * np.sin(np.pi * x / 0.2))) / SR) * np.sin(np.pi * x / 0.2) ** 2
save('drink', mix(1.6, *[(0.1 + 0.42 * i, gulp(170 + 14 * i) + band(noise(0.2), 300, 1500) * 0.06) for i in range(4)]), 0.6)
x = t(0.9); up = sum(np.sin(2 * np.pi * f * x) * np.clip((x - o) / 0.02, 0, 1) * np.exp(-np.clip(x - o, 0, 9) / 0.25) for f, o in ((523, 0), (784, .09), (1046, .18)))
save('shield_up', up, 0.5)
save('heal', sum(np.sin(2 * np.pi * f * x) * np.clip((x - o) / 0.02, 0, 1) * np.exp(-np.clip(x - o, 0, 9) / 0.25) for f, o in ((392, 0), (494, .09), (587, .18))), 0.5)
d = 0.8
save('deploy', mix(d, (0, sweep(d, 90, 420, 0.25) * env(d, 0.25, 0.05) * 0.6), (0, band(noise(d), 1200, 7000) * env(d, 0.12, 0.05) * 0.4), (0.3, click(700, 0.03, 1))), 0.65, 1.4)
save('pickup', mix(0.3, (0, sweep(0.12, 700, 720, 0.1) * env(0.12, 0.05)), (0.08, sweep(0.2, 1050, 1060, 0.1) * env(0.2, 0.06))), 0.45)
save('pin', mix(0.3, (0, click(3500, 0.012, 1)), (0.09, click(2600, 0.01, 0.7))), 0.45)
save('bounce', mix(0.2, (0, sweep(0.2, 1300, 1000, 0.05) * env(0.2, 0.03) * 0.5), (0, click(800, 0.02, 1))), 0.5)
save('beep', sweep(0.18, 760, 760, 1) * env(0.18, 0.09, 0.004), 0.4)
save('go', (sweep(0.6, 1140, 1140, 1) + 0.4 * sweep(0.6, 1710, 1710, 1)) * env(0.6, 0.2, 0.004), 0.5)
def chord(fs, d, tau, step=0.0): return mix(d, *[(i * step, (np.sin(2 * np.pi * f * t(d)) + 0.35 * np.sin(4 * np.pi * f * t(d))) * env(d, tau, 0.01)) for i, f in enumerate(fs)])
save('win', tail(chord((392, 523, 659, 784), 1.4, 0.45, 0.1), 0.8, 0.25), 0.6)
save('lose', tail(chord((392, 349, 311, 233), 1.6, 0.5, 0.16), 0.8, 0.25), 0.55)
save('ui_hover', sweep(0.05, 1200, 1300, 0.02) * env(0.05, 0.012), 0.15)
save('ui_click', mix(0.15, (0, sweep(0.12, 900, 640, 0.03) * env(0.12, 0.03)), (0, click(2600, 0.006, 0.4))), 0.35)

# Loopable beds: circular filtering keeps the seam silent.
def loop(name, x, peak):
    x = norm(x) * peak
    with wave.open(f'{out}/{name}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
D = 12; x = t(D)
wind = band(noise(D), 90, 520) * (1 + 0.55 * np.sin(2 * np.pi * x / D * 2) + 0.3 * np.sin(2 * np.pi * x / D * 5 + 1))
loop('amb_wind', wind, 0.5)
loop('amb_city', band(noise(D), 40, 260) * 1.2 + 0.05 * np.sin(2 * np.pi * 100 * x) * wind.std() + 0.12 * band(noise(D), 800, 2400), 0.45)
# Menu/match score: 112 bpm, 8 bars, minor synth pulse.
beat = 60 / 112; D = beat * 32; N = int(SR * D); m = np.zeros(N)
def put(at, p):
    i = int(at * SR) % N; idx = (i + np.arange(len(p))) % N; np.add.at(m, idx, p)
roots = [55, 55, 65.41, 49, 55, 55, 43.65, 49]
def saw(f, d, h=14): return sum(np.sin(2 * np.pi * f * k * t(d)) / k * np.exp(-k / 7) for k in range(1, h))
for b in range(8):
    r = roots[b]; bar = b * 4 * beat
    pad = sum(np.sin(2 * np.pi * r * q * t(4.6 * beat) + q) for q in (2, 2.378, 2.997, 4.004)) * np.sin(np.pi * t(4.6 * beat) / (4.6 * beat)) ** 0.7
    put(bar, pad * 0.10)
    for s in range(16):
        put(bar + s * beat / 4, saw(r * (2 if s % 8 == 6 else 1), 0.2) * env(0.2, 0.07, 0.003) * (0.42 if s % 4 else 0.25))
        if s % 2 == 0 and s % 4: put(bar + s * beat / 4, band(noise(0.06), 6000, 14000) * env(0.06, 0.018) * 0.12)
    for q in range(4): put(bar + q * beat, sweep(0.3, 150, 45, 0.03) * env(0.3, 0.1) * 0.85)
    for q in (1, 3): put(bar + q * beat, band(noise(0.25), 900, 7000) * env(0.25, 0.06) * 0.32)
    if b % 2: 
        for k, f in enumerate((8, 9.514, 11.99, 8)): put(bar + (2 + k * 0.5) * beat, np.sin(2 * np.pi * r * f * t(0.6)) * env(0.6, 0.18, 0.005) * 0.10)
loop('music', np.tanh(norm(m) * 1.6), 0.7)
# Dance loop: 116 bpm, 4 bars of clavinet funk with an octave bass, claps and an open hat.
beat = 60 / 116; D = beat * 16; N = int(SR * D); m = np.zeros(N)
def pluck(f, d, tau): return np.tanh(saw(f, d, 18) * env(d, tau, 0.002) * 1.8)
bass = [(0, 1), (0.75, 1), (1.5, 2), (2, 1), (2.75, 1.189), (3.25, 1.335), (3.5, 2)]
stab = [0.5, 1.25, 1.75, 2.5, 3.0, 3.75]
for b, r in enumerate((55, 55, 73.42, 65.41)):
    bar = b * 4 * beat
    for at, k in bass: put(bar + at * beat, pluck(r * k, 0.28, 0.11) * 0.42)
    for i, at in enumerate(stab):
        for q in (4, 4.757, 5.993): put(bar + at * beat, pluck(r * q, 0.14, 0.035 if i % 2 else 0.06) * 0.075)
    for q in range(4):
        put(bar + q * beat, sweep(0.3, 170, 48, 0.03) * env(0.3, 0.11) * 0.95)
        put(bar + (q + 0.5) * beat, band(noise(0.2), 7000, 15000) * env(0.2, 0.05) * 0.16)
    for s_ in range(16): put(bar + s_ * beat / 4, band(noise(0.05), 8000, 15000) * env(0.05, 0.012) * (0.10 if s_ % 2 else 0.06))
    for q in (1, 3):
        for o in (0, 0.011, 0.023): put(bar + q * beat + o, band(noise(0.2), 900, 5000) * env(0.2, 0.045) * 0.22)
    for k, f in enumerate((8, 9.514, 10.68, 11.99, 10.68, 9.514) if b % 2 else (11.99, 0, 10.68, 0, 9.514, 8)):
        if f: put(bar + (0.5 + k * 0.5) * beat, (np.sin(2 * np.pi * r * f * t(0.3)) + 0.4 * np.sign(np.sin(2 * np.pi * r * f * t(0.3)))) * env(0.3, 0.09, 0.004) * 0.085)
loop('dance', np.tanh(norm(m) * 1.7), 0.75)
# Stadium horn for killstreaks.
def horn(d): return sum(saw(f, d, 16) for f in (466, 587, 470)) * np.clip(t(d) / 0.01, 0, 1) * np.clip((d - t(d)) / 0.05, 0, 1)
save('airhorn', mix(1.2, (0, horn(0.12)), (0.16, horn(0.12)), (0.32, horn(0.6))), 0.6, 1.8)
# War: distant guns and shells over the wind, your own heartbeat, a bullet passing close, a held breath.
D = 24; x = t(D); N = len(x)
war = norm(band(noise(D), 60, 420)) * 0.16 * (1 + 0.4 * np.sin(2 * np.pi * x / D * 3))
def far(at, p, g):
    i = int(at * SR); idx = (i + np.arange(len(p))) % N; np.add.at(war, idx, norm(p) * g)
def shell(): return tail(band(noise(2.2), 22, 190) * env(2.2, 0.55, 0.03) + 0.8 * sweep(2.2, 62, 24, 0.2) * env(2.2, 0.6, 0.02), 1.8, 0.6, 25, 260, 0.8)
for at, g in ((1.6, 0.5), (6.9, 0.28), (8.1, 0.62), (13.4, 0.35), (17.8, 0.55), (18.6, 0.3), (22.3, 0.24)): far(at, shell(), g)
for at, n, gap, g in ((3.6, 5, 0.1, 0.09), (4.6, 3, 0.1, 0.07), (10.6, 9, 0.075, 0.08), (15.4, 4, 0.13, 0.11), (20.1, 7, 0.09, 0.07)):
    for k in range(n): far(at + k * gap + rng.uniform(0, 0.012), tail(band(noise(0.16), 120, 900) * env(0.16, 0.03), 0.7, 0.45, 100, 700, 0.3), g)
loop('amb_war', war, 0.6)
def thud(f): return sweep(0.26, f * 1.9, f, 0.02) * env(0.26, 0.055, 0.006) + 0.25 * band(noise(0.26), 40, 260) * env(0.26, 0.03, 0.004)
save('heart', mix(0.6, (0, thud(46)), (0.19, thud(39) * 0.75)), 0.85, 1.6)
d = 0.22
save('whiz', band(noise(d), 1500, 7000) * np.exp(-((t(d) - 0.05) / 0.022) ** 2) + 0.7 * sweep(d, 3400, 900, 0.05) * np.exp(-((t(d) - 0.055) / 0.03) ** 2) + mix(d, (0.03, band(noise(0.02), 3000, 12000) * env(0.02, 0.003) * 1.2)), 0.6, 1.3)
d = 0.7
save('breath', band(noise(d), 500, 3200) * np.sin(np.pi * np.clip(t(d) / 0.55, 0, 1)) ** 1.5, 0.35)
print('ok')
