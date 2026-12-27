"""Fabrique tous les sons et musiques du jeu par synthèse. Aucun échantillon externe.

    pip install numpy && python tool/make_sounds.py      (ffmpeg requis)
"""
import pathlib, subprocess, sys
import numpy as np
from synth import *

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
def save(name, x, peak=.8, q=5):
    x = np.tanh(x / (np.max(np.abs(x)) + 1e-9) * 1.15) / np.tanh(1.15) * peak
    p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), str(OUT / f"{name}.ogg")], input=x.astype(np.float32).tobytes())
    if p.returncode: sys.exit(p.returncode)

OUT.mkdir(parents=True, exist_ok=True)

# --- Interface -------------------------------------------------------------
save("tap", Mix(.09).add(glide(520, 300, .07, .5) * env(int(SR*.07), .001, .05), 0).add(rim(.25), 0).b, .5)
save("pop", Mix(.2).add(glide(260, 880, .11, .6) * env(int(SR*.11), .004, .1), 0).add(vibes(88, .15, .25), .06).b, .6)
save("leave", glide(620, 180, .2, .7) * env(int(SR*.2), .004, .16), .5)
save("whoosh", (lambda n: lowpass(n, 2600) * np.sin(np.pi * np.linspace(0, 1, len(n)) ** .6) ** 2)(noise(.34)), .4)
save("submit", Mix(.45).add(pluck(76, .2), 0).add(pluck(83, .3), .07).add(vibes(88, .3, .4), .07).b, .6)
save("vote", Mix(.3).add(bongo(62), 0).add(bongo(69), .08).add(rim(.6), .08).b, .6)
save("error", Mix(.42).add(np.sign(np.sin(2*np.pi*116*t(.16))) * env(int(SR*.16), .003, .3), 0, .5).add(np.sign(np.sin(2*np.pi*92*t(.22))) * env(int(SR*.22), .003, .3), .17, .5).b, .45)
save("tick", Mix(.07).add(rim(1), 0).add(glide(1300, 1000, .03) * env(int(SR*.03), .001, .02), 0, .5).b, .5)
save("timeup", Mix(.9).add(organ(57, .75), 0).add(organ(58, .75), 0).add(crash(.8, .3), 0).b, .6)

# --- Plateau ---------------------------------------------------------------
j = Mix(1.7)
for i, (m, at, d) in enumerate([(62, 0, .13), (66, .14, .13), (69, .28, .13), (74, .42, .62)]):
    j.add(brass(m, d), at, .6).add(brass(m + 4 if i < 3 else 78, d), at, .35)
j.add(kick(), 0).add(snare(), .28).add(kick(), .42).add(crash(1.2, .5), .42)
for k in range(5): j.add(snare(.3 + k*.1), .30 + k*.024)
save("jingle", j.b, .8)

r = Mix(2.6)
for k in range(150):
    p = k / 150; r.add(snare(.22 + .5*p) * rng.uniform(.8, 1), 2.45 * p + rng.uniform(0, .004))
save("drumroll", lowpass(r.b, 5200), .55)
save("reveal", Mix(1.3).add(kick(1.2), 0).add(snare(.8), 0).add(crash(1.2, .7), 0).add(vibes(74, 1, .5), 0).add(vibes(81, 1, .4), .02).b, .7)
c = Mix(.75)
for i, m in enumerate([76, 79, 83, 88]): c.add(vibes(m, .4), i * .055, .8)
save("points", c.b, .6)
w = Mix(1.75)
for m, at, d in [(58, 0, .3), (57, .33, .3), (56, .66, .3), (55, .99, .72)]: w.add(brass(m, d) * (1 + .25*np.sin(2*np.pi*6*t(d))), at, .8)
save("sad", lowpass(w.b, 1900), .6)
f = Mix(3.6)
for m, at, d in [(67, 0, .14), (67, .16, .14), (67, .32, .14), (72, .48, .5), (67, 1.0, .2), (72, 1.22, 1.7)]:
    for o, v in [(0, .6), (4 if m == 72 else 5, .4), (7 if m == 72 else 9, .35), (-12, .4)]: f.add(brass(m + o, d), at, v)
for at in (0, .16, .32, .48, 1.0, 1.22): f.add(kick(), at).add(snare(.7), at)
f.add(crash(2.0), .48, .5).add(crash(2.4), 1.22, .9)
for i, m in enumerate([84, 88, 91, 96, 91, 96, 100]): f.add(vibes(m, .8), 1.3 + i * .09, .4)
save("fanfare", f.b, .85)
u = Mix(1.3)
for i, m in enumerate([72, 76, 79, 84, 88]): u.add(vibes(m, .8), i * .07, .7)
u.add(crash(1, .25), .28)
save("unlock", u.b, .65)

# --- Musiques en boucle -------------------------------------------------------
def loop(name, bpm, bars, build, peak):
    beat = 60 / bpm; m = Mix(beat * 4 * bars); build(m, beat); save(name, m.b, peak, 4)

def lounge(m, b):
    """Générique de jeu télé : ii-V-I-VI, contrebasse, vibraphone, orgue."""
    sw = lambda k: (k // 2) * b + (k % 2) * b * .62
    chords = [([62, 65, 69, 72], [38, 41, 45, 48]), ([59, 65, 67, 74], [43, 47, 50, 41]), ([60, 64, 67, 71], [36, 40, 43, 45]), ([61, 64, 67, 70], [45, 43, 40, 37])]
    tune = [(0, 81, 1.4), (2, 79, .6), (3, 77, .6), (5, 74, 1.2), (8, 77, .7), (9, 79, .7), (11, 81, .8), (12, 79, 1.2), (16, 76, 1.4), (18, 79, .6), (19, 83, .8), (21, 84, 1.4), (24, 82, .7), (25, 81, .7), (27, 79, .7), (28, 76, 1.2)]
    for bar in range(8):
        c, bs = chords[bar % 4]; o = bar * 4 * b
        for q in range(4):
            m.add(bass(bs[q], b * .9), o + q * b, .62, True); m.add(hat(.28), o + q * b, 1, True); m.add(hat(.16), o + sw(q * 2 + 1), 1, True)
        m.add(kick(.55), o, 1, True).add(kick(.4), o + sw(5), 1, True).add(rim(.3), o + b, 1, True).add(rim(.3), o + 3 * b, 1, True)
        for k, p in [(3, 57), (6, 62), (7, 57)]: m.add(bongo(p, .22), o + sw(k), 1, True)
        for at in (sw(1), sw(5)):
            for n in c: m.add(organ(n, b * .34), o + at, .06, True)
    for rep in range(2):
        for k, n, d in tune:
            if rep and k in (3, 9, 19): continue
            m.add(vibes(n + (0 if not rep else (12 if k in (21, 0) else 0)), d), rep * 16 * b + sw(k), .22, True)

def sneaky(m, b):
    """Réflexion : pizzicati sur la pointe des pieds, et une horloge."""
    walk = [45, 48, 51, 52, 45, 48, 44, 43, 41, 45, 48, 50, 40, 44, 47, 50]
    top = [(0, 69), (1.5, 72), (3, 75), (3.5, 76), (6, 68), (7, 69), (8, 65), (9.5, 69), (11, 72), (11.5, 74), (14, 71), (15, 68)]
    for rep in range(2):
        for q, n in enumerate(walk):
            o = (rep * 16 + q) * b
            m.add(pluck(n, .4), o, .55, True); m.add(rim(.16 if q % 2 else .26), o, 1, True); m.add(hat(.1), o + b * .5, 1, True)
        for at, n in top: m.add(pluck(n + 12 * (rep and at > 8), .3), (rep * 16 + at) * b, .3, True)
        for at in (2.5, 6.5, 10.5, 12.5): m.add(bongo(55, .2), (rep * 16 + at) * b, 1, True)

loop("lounge", 118, 8, lounge, .55)
loop("sneaky", 104, 8, sneaky, .45)
print(sum(p.stat().st_size for p in OUT.glob("*.ogg")) // 1024, "Ko")
