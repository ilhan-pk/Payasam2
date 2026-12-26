# Generates the textures and sound effects (needs numpy and Pillow).
# Run from the project folder: python3 tools/make_assets.py
import wave
import numpy as np
from PIL import Image

rng = np.random.default_rng(7)
N = 256


def noise(low, high, sx=1.0, sy=1.0):
    """Seamless band-limited noise in -1..1; sx, sy stretch the grain."""
    fx = np.fft.fftfreq(N)[None, :] * N * sx
    fy = np.fft.fftfreq(N)[:, None] * N * sy
    r = np.hypot(fx, fy)
    band = ((r >= low) & (r <= high)) / np.maximum(r, 1.0)
    out = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * band))
    return np.clip(out / (np.abs(out).std() * 2.5 + 1e-9), -1, 1)


def gray(v):
    return np.repeat(v[:, :, None], 3, axis=2)


def tint(img, mask, rgb):
    return img * (1 - mask[:, :, None]) + np.array(rgb)[None, None, :] * mask[:, :, None]


yy, xx = np.mgrid[0:N, 0:N] / N


def lit(height, strength):
    """Fake relief: light the height map from the upper left."""
    return (np.roll(height, (2, 2), (0, 1)) - height) * strength


layers = []
# 0 flat: skin and small things, barely mottled
layers.append(gray(0.5 + noise(8, 40) * 0.015))
# 1 plaster wall with stains and pits
h = noise(20, 90)
v = 0.5 + noise(2, 8) * 0.055 + lit(h, 0.07) + noise(50, 120) * 0.02
layers.append(tint(gray(v), np.clip(noise(2, 6) - 0.45, 0, 1) * 0.6, [0.40, 0.37, 0.32]))
# 2 wood planks
grain = noise(3, 60, 1.0, 9.0)
v = 0.5 + grain * 0.12 + noise(30, 100, 1.0, 6.0) * 0.05
v[(yy * 4 % 1) < 0.035] *= 0.55
layers.append(gray(v))
# 3 woven cloth
weave = np.sin(xx * N * np.pi / 2) * np.sin(yy * N * np.pi / 2)
layers.append(gray(0.5 + weave * 0.05 + noise(3, 14) * 0.05))
# 4 brushed, scratched metal
v = 0.5 + noise(6, 120, 8.0, 1.0) * 0.07 + noise(3, 9) * 0.04
layers.append(gray(v))
# 5 corrugated tin with rust
v = 0.5 + np.sin(xx * 2 * np.pi * 9) * 0.13 + noise(20, 80) * 0.03
rust = np.clip((noise(3, 22) - 0.25) * 2.0, 0, 1) * (0.5 + 0.5 * yy)
layers.append(tint(gray(v), rust * 0.8, [0.50, 0.29, 0.16]))
# 6 soil with pebbles
h = noise(24, 70)
v = 0.5 + noise(3, 10) * 0.08 + lit(h, 0.08) + noise(70, 127) * 0.04
layers.append(gray(v))
# 7 asphalt with patches and cracks
v = 0.5 + noise(60, 127) * 0.10 + noise(2, 6) * 0.025
v[np.abs(noise(4, 10)) < 0.025] *= 0.7
layers.append(gray(v))
# 8 leaf veins
v = 0.5 + np.sin((yy + np.abs(xx - 0.5) * 0.8) * 2 * np.pi * 10) * 0.07 + noise(4, 30) * 0.08
v[np.abs(xx - 0.5) < 0.012] += 0.15
layers.append(gray(v))
# 9 water ripples
layers.append(gray(0.5 + noise(4, 20, 1.0, 3.0) * 0.15))

strip = np.concatenate(layers, axis=0)
Image.fromarray((np.clip(strip, 0, 1) * 255).astype(np.uint8)).save("assets/detail.png")

# ---------- sounds ----------
RATE = 22050


def t(sec):
    return np.arange(int(sec * RATE)) / RATE


def band(sec, low, high):
    n = int(sec * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec = np.fft.rfft(rng.standard_normal(n)) * ((f >= low) & (f <= high))
    out = np.fft.irfft(spec, n)
    return out / (np.abs(out).max() + 1e-9)


def ring(sec, partials, decay):
    x = t(sec)
    return sum(a * np.sin(2 * np.pi * f * x) * np.exp(-x * decay * (1 + i * 0.4))
               for i, (f, a) in enumerate(partials))


def mix(length, *parts):
    out = np.zeros(int(length * RATE))
    for at, sig in parts:
        i = int(at * RATE)
        n = min(len(sig), len(out) - i)
        out[i:i + n] += sig[:n]
    return out


def fade(sig, a=0.005, r=0.03):
    n, m = int(a * RATE), int(r * RATE)
    sig = sig.copy()
    sig[:n] *= np.linspace(0, 1, n)
    sig[-m:] *= np.linspace(1, 0, m)
    return sig


def voice(sec, pitch, formants, rough=0.0):
    """A throat: a buzzing pitch shaped by resonances. pitch: (time, Hz) points."""
    x = t(sec)
    f = np.interp(x / sec, *zip(*pitch))
    f = f * (1 + 0.015 * np.sin(2 * np.pi * 6 * x))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    out = np.zeros(len(x))
    for k in range(1, 30):
        hz = f * k
        gain = sum(g / (1 + ((hz - c) / w) ** 2) for c, w, g in formants)
        out += np.sin(phase * k) * gain / k ** 0.5 * (hz < RATE / 2)
    out /= np.abs(out).max()
    out *= 1 + rough * band(sec, 30, 120)
    return fade(out, 0.03, 0.08)


def bubble(f, sec=0.07):
    x = t(sec)
    return np.sin(2 * np.pi * (f * x + f * 3.0 * x * x)) * np.exp(-x * 45)


def loop(sig, overlap=0.25):
    """Cross-fades the end into the start so the sound repeats without a click."""
    n = int(overlap * RATE)
    k = np.linspace(0, 1, n)
    head = sig[:n] * k + sig[-n:] * (1 - k)
    return np.concatenate([head, sig[n:-n]])


def save(name, sig, level=0.8):
    sig = sig / (np.abs(sig).max() + 1e-9) * level
    with wave.open(f"assets/sounds/{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((sig * 32767).astype("<i2").tobytes())


metal = [(2093, 1.0), (3136, 0.6), (4699, 0.35), (6272, 0.2)]
save("coin", mix(0.6, (0, ring(0.5, metal, 14)), (0.07, ring(0.5, [(f * 1.19, a) for f, a in metal], 11))), 0.6)
save("buy", mix(1.0, (0, fade(band(0.08, 1500, 6000)) * 0.6), (0.09, ring(0.8, [(1318, 1), (1976, .6), (2637, .4)], 5)),
                (0.22, ring(0.7, [(1760, 1), (2637, .6), (3520, .3)], 5))), 0.65)
save("ready", ring(1.2, [(880, 1), (2350, .55), (4100, .25), (892, .5)], 3.5), 0.55)
x = t(0.8)
save("cook", mix(0.9, (0, ring(0.04, [(3200, 1)], 90)), (0.08, fade(band(0.8, 80, 900), 0.02, 0.4) * np.exp(-x * 3))), 0.7)
save("stir", mix(0.45, (0, fade(band(0.4, 200, 900), 0.08, 0.2) * 0.7), (0.05, ring(0.2, [(1430, .25), (2870, .12)], 22)),
                 (0.16, bubble(260) * 0.6), (0.27, bubble(330) * 0.5)), 0.6)
x = t(1.1)
pour = band(1.1, 500, 3500) * (0.5 + 0.5 * np.abs(band(1.1, 8, 30))) * 0.5
save("pour", fade(mix(1.1, (0, pour), *[(float(a), bubble(float(300 + 700 * a + rng.uniform(0, 150))) * 0.5)
                                         for a in np.sort(rng.uniform(0, 1.0, 22))]), 0.05, 0.3), 0.55)
save("no", voice(0.5, [(0, 165), (0.4, 150), (1, 105)], [(500, 120, 1), (1000, 150, .5)], 0.3), 0.6)
caw = lambda: voice(0.24, [(0, 560), (0.3, 640), (1, 470)], [(1300, 250, 1), (2400, 400, .7)], 0.9)
save("crow", mix(0.75, (0, caw()), (0.38, caw())), 0.6)
save("moo", voice(1.4, [(0, 95), (0.25, 130), (0.8, 118), (1, 90)], [(280, 90, 1), (750, 150, .6), (2200, 400, .1)], 0.2), 0.75)
save("trumpet", voice(1.3, [(0, 300), (0.2, 520), (0.55, 610), (1, 430)], [(900, 300, 1), (1800, 400, .8), (3000, 500, .4)], 0.6), 0.6)


def chenda(hard):
    x = t(0.25)
    body = np.sin(2 * np.pi * np.cumsum(190 - 80 * np.minimum(x * 12, 1)) / RATE) * np.exp(-x * 18)
    return (body + band(0.25, 900, 4500) * np.exp(-x * 45) * 0.8) * (1.0 if hard else 0.55)


beats = [0, .16, .32, .40, .48, .64, .72, .80, .88, .96, 1.12]
save("drum", mix(1.45, *[(b, chenda(i in (0, 2, 5, 10))) for i, b in enumerate(beats)]), 0.75)
horn = fade(sum(np.sign(np.sin(2 * np.pi * f * t(0.35))) for f in (370, 466)), 0.01, 0.05)
spec = np.fft.rfft(horn)
spec[np.fft.rfftfreq(len(horn), 1 / RATE) > 2800] = 0
horn = np.fft.irfft(spec, len(horn))
save("horn", mix(0.95, (0, horn), (0.48, horn)), 0.5)
# loops
x = t(4.25)
save("boil", loop(mix(4.25, (0, band(4.25, 60, 500) * 0.25),
                      *[(float(a), bubble(float(rng.uniform(180, 520))) * float(rng.uniform(.2, .8)))
                        for a in rng.uniform(0, 4.1, 90)])), 0.5)
save("rain", loop(mix(4.25, (0, band(4.25, 800, 7000) * 0.6), (0, band(4.25, 100, 600) * 0.25),
                      *[(float(a), ring(0.03, [(float(rng.uniform(1500, 4000)), .5)], 150))
                        for a in rng.uniform(0, 4.2, 160)])), 0.55)


def chirp(f):
    x = t(0.09)
    return fade(np.sin(2 * np.pi * (f * x + 9000 * x * x)), 0.01, 0.03)


parts = [(0, band(12.25, 60, 420) * (0.6 + 0.4 * band(12.25, 0.1, 0.4)) * 0.3)]
for at in (0.8, 3.9, 7.3, 9.6):
    base = float(rng.uniform(2300, 3400))
    parts += [(at + i * 0.14, chirp(base) * 0.16) for i in range(int(rng.integers(2, 5)))]
x = t(1.2)
parts.append((5.5, fade((np.sin(2 * np.pi * 392 * x) + np.sin(2 * np.pi * 494 * x)) * 0.025, 0.3, 0.5)))
save("street", loop(mix(12.25, *parts)), 0.3)
print("done")
