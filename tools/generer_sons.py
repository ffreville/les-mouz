"""Génère les bruitages provisoires de Les Mouz (assets/sons/*.wav) par synthèse.

Sons doux et courts, pour rester dans le ton du jeu. Chacun peut être remplacé par
un vrai fichier portant le même nom : le jeu n'a rien à changer.
Usage : python3 tools/generer_sons.py
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sons")
random.seed(7)


def env(t, attack, decay):
    """Enveloppe : montée linéaire puis décroissance exponentielle."""
    if t < attack:
        return t / attack
    return math.exp(-(t - attack) / decay)


def bell(freq, t, decay=0.25):
    """Petite cloche : fondamentale + deux harmoniques plus courtes."""
    return (math.sin(2 * math.pi * freq * t)
            + 0.4 * math.sin(2 * math.pi * freq * 2.01 * t) * math.exp(-t / (decay / 2))
            + 0.15 * math.sin(2 * math.pi * freq * 3.02 * t) * math.exp(-t / (decay / 3))) * env(t, 0.004, decay)


class Noise:
    """Bruit filtré passe-bas (un pôle) : `smooth` proche de 1 = plus sourd."""

    def __init__(self, smooth):
        self.smooth = smooth
        self.value = 0.0

    def next(self):
        self.value = self.smooth * self.value + (1 - self.smooth) * random.uniform(-1, 1)
        return self.value


def render(name, duration, fn, gain=0.6):
    samples = [fn(i / RATE) for i in range(int(duration * RATE))]
    peak = max(1e-6, max(abs(s) for s in samples))
    fade = int(0.01 * RATE)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = bytearray()
        for i, s in enumerate(samples):
            if i > len(samples) - fade:
                s *= (len(samples) - i) / fade
            frames += struct.pack("<h", int(max(-1, min(1, s / peak * gain)) * 32767))
        w.writeframes(bytes(frames))


def render_loop(name, duration, fn, gain=0.5, blend=0.6):
    """Boucle sans à-coup : on calcule `duration + blend` secondes, et la fin se fond dans le début."""
    length = int(duration * RATE)
    mix = int(blend * RATE)
    raw = [fn(i / RATE) for i in range(length + mix)]
    samples = raw[:length]
    for i in range(mix):
        k = i / mix
        samples[i] = raw[i] * k + raw[length + i] * (1 - k)
    peak = max(1e-6, max(abs(x) for x in samples))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x / peak * gain)) * 32767)) for x in samples))


class Murmur:
    """Brouhaha de voix lointaines : bruit filtré dont le volume suit des « syllabes » au hasard."""

    def __init__(self, voices, smooth=0.85):
        self.noise = Noise(smooth)
        self.voices = [(random.uniform(2.5, 5.0), random.uniform(0, 6.28), random.uniform(0.2, 0.9)) for _ in range(voices)]

    def at(self, t):
        level = sum(max(0.0, math.sin(2 * math.pi * rate * t + phase)) * weight
                    for rate, phase, weight in self.voices) / len(self.voices)
        return self.noise.next() * (0.25 + level)


def notes(sequence, decay=0.25):
    """Suite de cloches : [(début en s, fréquence)]."""
    return lambda t: sum(bell(f, t - start, decay) for start, f in sequence if t >= start)


def main():
    os.makedirs(OUT, exist_ok=True)
    # Interface
    click = Noise(0.3)
    render("clic", 0.06, lambda t: (math.sin(2 * math.pi * 1800 * t) * 0.6 + click.next() * 0.4) * env(t, 0.001, 0.012), 0.35)
    render("achat", 0.5, notes([(0, 1318.5), (0.07, 1975.5)], 0.18), 0.45)
    render("vente", 0.5, notes([(0, 1975.5), (0.07, 1318.5)], 0.18), 0.4)
    render("sauvegarde", 0.7, notes([(0, 784), (0.09, 1046.5), (0.18, 1568)], 0.22), 0.4)
    render("alerte", 0.6, notes([(0, 880), (0.14, 659.3)], 0.2), 0.45)
    render("erreur", 0.25, lambda t: (math.sin(2 * math.pi * 196 * t) + 0.5 * math.sin(2 * math.pi * 233 * t)) * env(t, 0.005, 0.07), 0.4)
    # Construction : coup sourd (mur, sol) et pose d'objet (bois)
    thud = Noise(0.9)
    render("construire", 0.3, lambda t: (math.sin(2 * math.pi * (140 - 200 * t) * t) + thud.next() * 2.5) * env(t, 0.002, 0.06), 0.6)
    knock = Noise(0.6)
    render("poser", 0.2, lambda t: (math.sin(2 * math.pi * 420 * t) * 0.7 + math.sin(2 * math.pi * 690 * t) * 0.3 + knock.next() * 0.5) * env(t, 0.001, 0.035), 0.5)
    # Maison
    door = Noise(0.97)
    render("porte", 0.35, lambda t: (door.next() * 3 * env(t, 0.06, 0.08) + math.sin(2 * math.pi * 260 * t) * 0.5 * env(t - 0.02, 0.002, 0.03) * (t > 0.02)), 0.35)
    switch = Noise(0.2)
    render("interrupteur", 0.08, lambda t: (switch.next() * 0.6 + math.sin(2 * math.pi * 2600 * t) * 0.4) * env(t, 0.0005, 0.008), 0.35)
    water = Noise(0.55)
    render("eau", 1.6, lambda t: water.next() * (0.7 + 0.3 * math.sin(2 * math.pi * 7 * t)) * min(1, t / 0.15) * min(1, (1.6 - t) / 0.4), 0.3)
    flush = Noise(0.75)
    render("chasse", 1.4, lambda t: flush.next() * min(1, t / 0.05) * math.exp(-t / 0.6) * (0.8 + 0.2 * math.sin(2 * math.pi * 3 * t)), 0.4)
    sizzle = Noise(0.1)
    render("cuisson", 1.5, lambda t: sizzle.next() * (0.5 + 0.5 * (random.random() < 0.02)) * min(1, t / 0.2) * min(1, (1.5 - t) / 0.4), 0.22)
    render("micro_ondes", 0.5, lambda t: math.sin(2 * math.pi * 1568 * t) * (t < 0.12 or 0.2 < t < 0.32) * env(t % 0.2, 0.003, 0.2), 0.3)
    render("piano", 1.4, notes([(0, 523.3), (0.25, 659.3), (0.5, 784), (0.75, 1046.5)], 0.5), 0.4)
    render("niveau", 0.9, notes([(0, 659.3), (0.08, 784), (0.16, 987.8), (0.24, 1318.5)], 0.3), 0.4)
    render("promotion", 1.4, notes([(0, 523.3), (0.12, 659.3), (0.24, 784), (0.36, 1046.5), (0.36, 1318.5), (0.36, 1568)], 0.45), 0.45)
    crunch = Noise(0.4)
    render("manger", 0.6, lambda t: crunch.next() * sum(env(t - s, 0.003, 0.03) * (t >= s) for s in (0, 0.18, 0.36)), 0.35)

    # Ambiances en boucle (voir scripts/core/ambience.gd) et tonnerre.
    rain = Noise(0.55)
    hiss = Noise(0.15)
    drops = [random.uniform(0, 8.6) for _ in range(160)]
    render_loop("pluie", 8.0, lambda t: rain.next() * 0.8 + hiss.next() * 0.25
                + sum(math.sin(2 * math.pi * 2400 * (t - d)) * env(t - d, 0.0005, 0.006) for d in drops if 0 <= t - d < 0.04) * 0.3, 0.45)
    rumble = Noise(0.985)
    crack = Noise(0.3)
    render("tonnerre", 3.5, lambda t: rumble.next() * 6 * env(t, 0.08, 1.1) * (0.7 + 0.3 * math.sin(2 * math.pi * 3 * t))
           + crack.next() * env(t, 0.002, 0.08) * 0.8, 0.7)
    chatter = Murmur(7)
    clinks = [(random.uniform(0, 10.6), random.choice([2093, 2349, 2637])) for _ in range(9)]
    render_loop("cafe", 10.0, lambda t: chatter.at(t) + sum(bell(f, t - c, 0.12) * 0.15 for c, f in clinks if 0 <= t - c < 0.4), 0.35)
    crowd = Murmur(11, 0.8)
    calls = [(random.uniform(0, 10.6), random.uniform(260, 420)) for _ in range(4)]
    birds = [(random.uniform(0, 10.6), random.uniform(2600, 3600)) for _ in range(10)]
    render_loop("marche", 10.0, lambda t: crowd.at(t)
                + sum(math.sin(2 * math.pi * (f + 40 * math.sin(2 * math.pi * 3 * (t - c))) * (t - c)) * env(t - c, 0.05, 0.25) * 0.12
                      for c, f in calls if 0 <= t - c < 0.9)
                + sum(math.sin(2 * math.pi * (f + 600 * (t - b)) * (t - b)) * env(t - b, 0.005, 0.04) * 0.08
                      for b, f in birds if 0 <= t - b < 0.15), 0.35)
    flame = Noise(0.8)
    pops = [random.uniform(0, 4.6) for _ in range(40)]
    render_loop("feu", 4.0, lambda t: flame.next() * 0.6
                + sum(crack.next() * env(t - p, 0.0005, 0.01) * 2 for p in pops if 0 <= t - p < 0.05), 0.4)


if __name__ == "__main__":
    main()
