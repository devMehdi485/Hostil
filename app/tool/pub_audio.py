"""Bande-son de la vidéo de publicité, calée au temps près sur tool/render/pub.dart.

    python tool/pub_audio.py build/pub/reperes.json build/pub/son.wav
"""
import json, pathlib, subprocess, sys
import numpy as np
from synth import *

plan = json.load(open(sys.argv[1]))
B, LAST = 60 / plan["bpm"], 64
SOUNDS = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
N = int(SR * B * LAST)

class Bus:
    """Piste stéréo dont les positions se comptent en temps."""
    def __init__(s): s.b = np.zeros((2, N + SR * 3))
    def add(s, x, at, v=1.0, pan=0.0):
        i = int(at * B * SR); a = (pan + 1) * np.pi / 4
        s.b[0, i:i + len(x)] += x * v * np.cos(a) * 1.414; s.b[1, i:i + len(x)] += x * v * np.sin(a) * 1.414
        return s

rhythm, low, keys, horns, voice, fx = (Bus() for _ in range(6))

# --- Batterie et basse ----------------------------------------------------------
def clap(v=1.0):
    n = highpass(noise(.18), 900); x = np.arange(len(n)) / SR
    return v * lowpass(n, 6500) * (np.exp(-x*32) + sum(.6*np.exp(-((x-d)/.003)**2) for d in (.006, .014, .022)))
def snap(v=1.0): return v * (np.sin(2*np.pi*2100*t(.06)) * env(int(SR*.06), .0008, .014) + .7*highpass(noise(.06), 3000) * env(int(SR*.06), .0008, .012))
def drums(a, b, clapping=True):
    q = a
    while q < b:
        step = round((q - a) * 4) % 16
        if step in (0, 6, 8): rhythm.add(kick(), q, .95 if step != 6 else .6)
        if step in (4, 12):
            rhythm.add(snare(), q, .55)
            if clapping: rhythm.add(clap(), q, .5, .15)
        if step % 2 == 0: rhythm.add(hat(), q, .34 if step % 4 == 2 else .2, .3)
        else: rhythm.add(hat(d=.03), q + .04, .1, -.3)
        q += .25
CHORDS = {"D": (38, [54, 60, 64, 69]), "G": (43, [53, 59, 64, 67]), "A": (45, [55, 61, 64, 71]), "B": (47, [57, 61, 63, 69]), "E": (40, [55, 59, 62, 67])}
def walk(name, a, beats, organs=True):
    root, notes = CHORDS[name]
    for k, (n, d, v) in enumerate([(0, .8, 1), (0, .4, .6), (12, .45, .8), (7, .8, .9), (9, .8, .8), (10, .45, .9), (12, .4, .7), (7, .7, .8)]):
        if k / 2 < beats: low.add(bass(root + n - (12 if root > 43 and n > 9 else 0), d * B), a + k / 2, .62 * v)
    if organs:
        for at in (.5, 1.5, 2.5, 3.5):
            if at < beats:
                for n in notes: keys.add(organ(n, .3 * B), a + at, .085, -.35)
def groove(a, chords, organs=True, clapping=True):
    for name, beats in chords:
        drums(a, a + beats, clapping); walk(name, a, beats, organs); a += beats
def stab(at, notes, d=.45, v=.3):
    for k, n in enumerate(notes): horns.add(brass(n, d * B), at, v, (k - 1.5) * .28)
def riff(a, line, v=.26):
    for at, n, d in line: horns.add(brass(n, d * B), a + at, v, .2); horns.add(brass(n - 12, d * B), a + at, v * .6, -.25)
def roll(a, b, v=.5):
    k, n = 0, int((b - a) * 8)
    while k < n: rhythm.add(snare(), a + k / 8, v * (.25 + .75 * k / n)); k += 1

# --- Victor : un trombone bouché, une syllabe par note -----------------------------
def wah(m, d, v=1.0):
    x = t(d); f = hz(m) * (1 + .05*np.exp(-x*22) - .03*(x/d)) * (1 + .006*np.sin(2*np.pi*5.6*x)); p = 2*np.pi*np.cumsum(f)/SR
    centre = 380 + 950 * np.sin(np.pi * np.minimum(1, (x / d) ** .7)) ** 1.5; s = np.zeros_like(x)
    for k in range(1, 22): s += np.sin(k * p) * k**-.35 * np.exp(-(np.log2(k * f / centre) / .62) ** 2)
    return fade(v * s * np.minimum(1, x / .018) * np.minimum(1, (d - x) / .05), 8)
speaking = []
def say(at, syllables, step=.25):
    """`syllables` : hauteurs, une par syllabe ; un couple (note, longueur) pour traîner."""
    start = at
    for s in syllables:
        n, k = s if isinstance(s, tuple) else (s, 1)
        if n: voice.add(wah(n, step * k * B * .96), at, .5)
        at += step * k
    speaking.append((start, at))

# --- Partition --------------------------------------------------------------------
minor = [CHORDS["D"][0], 41, 44, 45]
for q, n in enumerate(minor): low.add(pluck(n + 12, .45), q, .55); keys.add(pluck(n + 24, .3), q + .5, .16, .4); rhythm.add(snap(), q + .5, .2, -.3)     # sur la pointe des pieds
for q in (1, 3): rhythm.add(snap(), q, .4, .25)
low.add(brass(26, 2.2 * B), 4, .5).add(brass(33, 2.2 * B), 4, .3); rhythm.add(kick(1.2), 4)                                                                  # arrêt : projecteur
for q in np.arange(4, 6.5, .5): rhythm.add(rim(), q, .22, .5 if q % 1 else -.5)
say(5, [50, 50, 53, 51, (46, 2.4)])                                                                                                                              # « On va vérifier. »
roll(6.5, 8); keys.add(lowpass(noise(1.5 * B), 3000) * np.linspace(0, 1, int(SR * 1.5 * B)) ** 2, 6.5, .22)

groove(8, [("D", 4), ("G", 4), ("A", 4)])                                                                                                  # titre, salon
rhythm.add(crash(1.8), 8, .5, .3); stab(8, [62, 66, 69, 74], .5); stab(8.75, [62, 66, 69, 74], .3, .24)
riff(8, [(1.5, 74, .4), (2, 72, .4), (2.5, 69, .4), (3, 72, .8)]); stab(11.5, [60, 64, 69, 72], .9, .34)
riff(12, [(0, 74, .3), (.5, 77, .4), (1, 79, .8)]); stab(14, [59, 65, 67, 74], .4); rhythm.add(crash(1.2), 14, .3, -.3)
riff(14, [(1, 71, .4), (1.5, 74, .4), (2, 76, .8)]); say(17, [50, 50, 52, 52, 55, 53, (48, 2)], .22)                                                                # « Huit joueurs, zéro talent. »
riff(18, [(.75, 69, .25), (1, 73, .25), (1.25, 76, .25), (1.5, 79, .4)])

groove(20, [("D", 3)]); rhythm.add(crash(1.2), 20, .4, .3); stab(20, [62, 66, 69, 72], .4)                                                                      # punchline
stab(23, [62, 66, 72, 76], .7, .36); groove(23.5, [("G", 1), ("D", 1.5)]); riff(24.5, [(0, 74, .2), (.25, 78, .2), (.5, 81, .8)], .22)
rhythm.add(kick(1.2), 26); low.add(bass(26, 1.2), 26, .5)
for q in np.arange(26, 29.5, .5): rhythm.add(rim(), q, .2, .5 if q % 1 else -.5)
say(26.2, [48, 48, (43, 1.6)], .22); say(27.25, [50, 50, 50, 53, 52, 50, (45, 2)], .22); roll(29.4, 30, .5)                                                           # « J'ai ri. » « Ça ne se reproduira pas. »

rhythm.add(crash(1.0), 30, .3, -.3)                                                                                                                              # dessin : ça grimpe avec le trait
for k in range(7):
    at = 30 + k / 2; n = [50, 54, 57, 60, 62, 66, 69][k]
    keys.add(pluck(n, .35), at, .42, -.3); keys.add(pluck(n + 12, .25), at + .25, .2, .35); rhythm.add(hat(), at + .25, .3, .3); rhythm.add(kick(), at, .5 if k % 2 == 0 else 0)
    if k % 2: rhythm.add(snap(), at, .35, .2)
for q in np.arange(30.7, 33.3, .2): fx.add(highpass(lowpass(noise(.07), 5200), 1500) * np.sin(np.pi * np.linspace(0, 1, int(SR * .07))), q + rng.uniform(-.02, .02), rng.uniform(.05, .13), rng.uniform(-.4, .4))
stab(33.5, [62, 66, 69, 74, 78], .8, .34); rhythm.add(crash(1.0), 33.5, .4).add(kick(), 33.5, .9).add(snare(), 34, .5)
rhythm.add(kick(1.2), 34.5); low.add(bass(26, 1.2), 34.5, .5)
for q in np.arange(34.5, 37.5, .5): rhythm.add(rim(), q, .2, .5 if q % 1 else -.5)
say(34.6, [50, 50, 48, 52, (50, 1.7)], .25); say(36.5, [46, 45, (41, 2)], .27); roll(37.4, 38, .5)                                                                # « J'y vois mon banquier. » « Un lundi. »

groove(38, [("E", 2)]); stab(38, [59, 62, 67, 71], .4); rhythm.add(crash(1.0), 38, .35, .3)                                                                       # le doigt cherche un coupable
for k in range(8): keys.add(pluck(64 + k, .2), 40 + k / 4, .4, .5 * (-1) ** k); rhythm.add(rim(), 40 + k / 4, .4, -.5 * (-1) ** k)
for q in np.arange(40, 42, .5): rhythm.add(kick(), q, .5)
stab(42, [61, 64, 67, 73], .5, .34); rhythm.add(kick(1.2), 42)
say(44, [48, 47, 46, (43, 2.6)], .25); drums(44, 46, False); low.add(bass(33, .8 * B), 45, .5).add(bass(37, .45 * B), 45.5, .5)                                     # « Évidemment. »

for q, (r_, notes) in enumerate([(38, [62, 66, 69, 74]), (40, [64, 67, 71, 76]), (42, [66, 69, 73, 78])]):                                                          # quiz, bluff, débat
    stab(46 + q, notes, .55, .36); low.add(bass(r_, .7 * B), 46 + q, .7); rhythm.add(kick(1.1), 46 + q).add(clap(), 46.5 + q, .45); rhythm.add(hat(), 46.25 + q, .3).add(hat(), 46.75 + q, .3)
groove(49, [("G", 1.5), ("A", 1.5)]); rhythm.add(crash(1.4), 49, .45); stab(49, [59, 65, 67, 74], .5, .34)
riff(50, [(0, 73, .25), (.5, 76, .25), (1, 79, .25), (1.5, 81, .45)], .3); roll(51, 52, .55)

groove(52, [("D", 2), ("A", 2)]); rhythm.add(crash(1.6), 53, .6)                                                                                                 # podium : fanfare
for at, notes, d in [(52, [57, 62, 66, 69], .2), (52.25, [57, 62, 66, 69], .2), (52.5, [57, 62, 66, 69], .3), (53, [62, 66, 69, 74], .9), (54, [61, 64, 69, 73], .4), (54.5, [61, 67, 69, 76], .4), (55, [61, 67, 73, 79], .9)]: stab(at, notes, d, .32)
for k, n in enumerate([86, 90, 93, 98, 93, 98, 102, 105]): keys.add(vibes(n, .7), 53 + k / 8, .13, .5 * (-1) ** k)

groove(56, [("D", 2.5)]); rhythm.add(crash(2.0), 56, .55, -.2); stab(56, [62, 66, 69, 74, 78], .7, .34)                                                          # carton de fin
riff(56, [(1, 74, .3), (1.5, 72, .3), (2, 74, .5)]); stab(58.5, [62, 66, 69, 74], .4, .36); rhythm.add(kick(1.2), 58.5)
for q in (59, 59.5, 60, 60.5, 61, 61.5): rhythm.add(rim(), q, .16, .5 if q % 1 else -.5)
say(59.1, [(53, 1.6), (0, .8), 50, 50, 50, 52, 50, 50, 48, 48, (43, 2.4)], .2)                                                                      # « Venez. On m'a viré de partout ailleurs. »
rhythm.add(bongo(50, 1.4), 62.05, .8, -.2).add(bongo(45, 1.4), 62.3, .8, .2).add(kick(1.1), 62.6).add(snare(), 62.6, .5).add(crash(1.0), 62.6, .6)               # ba-dum tss

# --- Bruitages --------------------------------------------------------------------
def sample(name):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(SOUNDS / f"{name}.ogg"), "-f", "f32le", "-ar", str(SR), "-ac", "1", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)
def gate():
    """Grille de prison : des partiels qui ne s'accordent pas, plus le choc."""
    x = t(1.3); s = sum(np.sin(2*np.pi*f*x) * np.exp(-x*k) * v for f, k, v in [(187, 5, 1), (311, 4, .8), (523, 5, .7), (871, 6, .6), (1433, 8, .45), (2311, 11, .3)])
    s[:int(SR*.2)] += 1.6 * kick(1.0)[:int(SR*.2)] + .8 * noise(.2) * np.exp(-t(.2) * 60)
    return fade(s * .45, 5)
bank = {}
for at, name, v in plan["cues"]:
    if name not in bank: bank[name] = gate() if name == "grille" else sample(name)
    fx.add(bank[name], at, v * .62)

# --- Mixage -----------------------------------------------------------------------
def room(x, wet, d=.5):
    """Petite salle : un souffle de studio, pas une cathédrale."""
    out = x.copy(); n = int(SR * d)
    for c in (0, 1):
        ir = lowpass(rng.normal(size=n), 4500) * np.exp(-np.arange(n) / SR * 11); ir /= np.sqrt(np.sum(ir ** 2)); size = x.shape[1] + n
        out[c] += wet * np.fft.irfft(np.fft.rfft(x[c], size) * np.fft.rfft(ir, size), size)[:x.shape[1]]
    return out
duck = np.ones(N + SR * 3)
for a, b in speaking: duck[int((a - .1) * B * SR):int((b + .1) * B * SR)] = .5
k = int(SR * .05); duck = np.convolve(np.pad(duck, k, mode="edge"), np.ones(k) / k, "same")[k:-k]
band = (rhythm.b * .8 + low.b * .85 + room(keys.b, .18) + room(horns.b, .16)) * duck
mixed = (band + room(voice.b, .12) * 1.05 + room(fx.b, .06))[:, :N]
mixed = np.tanh(mixed / np.percentile(np.abs(mixed), 99.7) * .8)
end = int(SR * .35); mixed[:, -end:] *= np.linspace(1, 0, end) ** 1.5
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "pcm_s24le", sys.argv[2]], input=mixed.T.astype(np.float32).tobytes(), check=True)
