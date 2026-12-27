"""Instruments et effets de synthèse, partagés par les sons du jeu et la bande-son de la pub."""
import numpy as np

SR = 44100
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def env(n, a=0.004, d=0.2, curve=4.0):
    x = np.arange(n) / SR
    return np.minimum(1, x / a) * np.exp(-curve * np.maximum(0, x - a) / d)
def fade(x, ms=6):
    n = min(len(x) // 2, int(SR * ms / 1000)); x = x.copy()
    x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n); return x
def lowpass(x, fc):
    f = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(f / np.sqrt(1 + (w / fc) ** 6), len(x))
def highpass(x, fc):
    f = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(f * (w / fc) ** 3 / np.sqrt(1 + (w / fc) ** 6), len(x))
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def glide(f0, f1, d, k=1.0):
    x = t(d); f = f0 + (f1 - f0) * (x / d) ** k; return np.sin(2 * np.pi * np.cumsum(f) / SR)

def vibes(m, d=0.9, v=1.0):
    x = t(d); f = hz(m)
    return v * (np.sin(2*np.pi*f*x) * env(len(x), .003, d*.9) + .35*np.sin(2*np.pi*4*f*x) * env(len(x), .002, d*.25) + .12*np.sin(2*np.pi*10*f*x)*env(len(x), .001, .04)) * (1 + .18*np.sin(2*np.pi*5.2*x))
def pluck(m, d=0.35, v=1.0):
    x = t(d); f = hz(m); s = sum(np.sin(2*np.pi*f*k*x) / k**1.4 * np.exp(-x*k*5) for k in range(1, 9))
    return v * s * env(len(x), .002, d, 5)
def bass(m, d=0.3, v=1.0):
    x = t(d); f = hz(m); s = np.sin(2*np.pi*f*x) + .45*np.sin(4*np.pi*f*x)*np.exp(-x*9) + .2*np.sin(6*np.pi*f*x)*np.exp(-x*16)
    return fade(v * np.tanh(1.5*s) * env(len(x), .004, d*1.6, 2.4), 8)
def organ(m, d, v=1.0):
    x = t(d); f = hz(m); s = np.sin(2*np.pi*f*x) + .5*np.sin(4*np.pi*f*x) + .28*np.sin(6*np.pi*f*x) + .12*np.sin(8*np.pi*f*x)
    return fade(v * s * env(len(x), .006, d*1.5, 2.2), 10)
def brass(m, d, v=1.0):
    x = t(d); f = hz(m) * (1 - .035*np.exp(-x*38)) * (1 + .004*np.sin(2*np.pi*5.5*x)*np.minimum(1, x*4)); p = 2*np.pi*np.cumsum(f)/SR
    a = np.minimum(1, x/.03); s = sum(np.sin(k*p)/k * np.exp(-k*.16/(a+.05)) for k in range(1, 14))
    return fade(v * s * a * (0.75 + .25*np.exp(-x*6)), 18)
def kick(v=1.0): return v * glide(150, 46, .2, .35) * env(int(SR*.2), .001, .16)
def snare(v=1.0): return v * (.7*highpass(noise(.16), 1400) * env(int(SR*.16), .001, .1) + .5*glide(230, 160, .16) * env(int(SR*.16), .001, .06))
def hat(v=1.0, d=.05): return v * highpass(noise(d), 7500) * env(int(SR*d), .001, d*.6)
def rim(v=1.0): return v * np.sin(2*np.pi*1700*t(.04)) * env(int(SR*.04), .0005, .02)
def bongo(m, v=1.0): return v * glide(hz(m)*1.12, hz(m), .16, .3) * env(int(SR*.16), .001, .1)
def crash(d=1.4, v=1.0): return v * highpass(noise(d), 3800) * env(int(SR*d), .001, d*.8, 3)

class Mix:
    def __init__(s, d): s.b = np.zeros(int(SR * d))
    def add(s, x, at, v=1.0, wrap=False):
        i = int(at * SR); n = len(s.b)
        if wrap:
            idx = (i + np.arange(len(x))) % n; np.add.at(s.b, idx, x * v)
        else:
            x = x[: max(0, n - i)]; s.b[i:i + len(x)] += x * v
        return s
