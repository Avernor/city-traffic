"""Composes and plays the music of the game, so that nobody else has rights to it: python3 app/sounds/music.py
Needs numpy and ffmpeg. Each tune has three layers of the same length, which the game mixes by how busy the roads are."""
import os, subprocess
import numpy as np

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(5)


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


class Layer:
    """A loop: what sounds past its end goes on at its beginning."""

    def __init__(self, seconds):
        self.sound = np.zeros((2, int(seconds * RATE)))

    def add(self, at, sample, loud=1.0, pan=0.0):
        where = (int(at * RATE) + np.arange(len(sample))) % self.sound.shape[1]
        for side, gain in enumerate([min(1, 1 - pan), min(1, 1 + pan)]):
            np.add.at(self.sound[side], where, sample * loud * gain)

    def room(self, wet, seconds=1.6):
        n = self.sound.shape[1]
        t = np.arange(int(seconds * RATE)) / RATE
        for side in range(2):
            echo = np.zeros(n)
            hiss = np.convolve(rng.standard_normal(len(t)), np.ones(9) / 9, "same")
            echo[: len(t)] = hiss * np.exp(-t * 5 / seconds) * np.minimum(1, t * 60)
            echo /= np.sqrt((echo**2).sum())
            self.sound[side] += wet * np.fft.irfft(np.fft.rfft(self.sound[side]) * np.fft.rfft(echo), n)


def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def fade(t, attack, release):
    return np.minimum(1, t / attack) * np.minimum(1, (t[-1] - t) / release)


def keys(note, length):  # electric piano
    t, f = time(length + 0.5), hz(note)
    ring = np.sin(2 * np.pi * f * t + 1.1 * np.exp(-t * 5) * np.sin(2 * np.pi * f * t) + 0.25 * np.exp(-t * 14) * np.sin(2 * np.pi * 14 * f * t))
    return ring * np.exp(-t * 1.6) * fade(t, 0.004, 0.4) * (1 + 0.12 * np.sin(2 * np.pi * 4.6 * t))


def marimba(note, length):
    t, f = time(1.1), hz(note)
    return (np.sin(2 * np.pi * f * t) + 0.3 * np.exp(-t * 25) * np.sin(2 * np.pi * 3.98 * f * t) + 0.08 * np.exp(-t * 60) * np.sin(2 * np.pi * 9.8 * f * t)) * np.exp(-t * 5.5) * fade(t, 0.002, 0.1)


def pad(note, length):
    t, f = time(length + 1.2), hz(note)
    sound = sum(np.sin(2 * np.pi * f * d * t + p) + 0.3 * np.sin(4 * np.pi * f * d * t + p) for d, p in [(0.997, 0), (1, 1), (1.003, 2)])
    return sound / 3 * fade(t, 0.6, 1.2)


def bass(note, length):
    t, f = time(length + 0.08), hz(note)
    return np.tanh(1.6 * np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) * np.exp(-t * 6)) * np.exp(-t * 0.9) * fade(t, 0.006, 0.07)


def pluck(note, length):
    t, f = time(0.45), hz(note)
    return sum(np.sin(2 * np.pi * f * k * t) / k * np.exp(-t * (5 + 5 * k)) for k in range(1, 7)) * fade(t, 0.003, 0.05)


def kick():
    t = time(0.32)
    return np.sin(2 * np.pi * (48 * t + 3.2 * (1 - np.exp(-t * 32)))) * np.exp(-t * 11) * fade(t, 0.002, 0.05)


def high(noise):  # only the hiss of it
    return np.diff(np.diff(noise, prepend=0), prepend=0) / 2.5


def snap():
    t = time(0.2)
    return 0.55 * high(rng.standard_normal(len(t))) * np.exp(-t * 26) + 0.4 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 32)


def hat(length=0.05):
    t = time(length * 3)
    return high(rng.standard_normal(len(t))) * np.exp(-t / length)


def play(tune):
    beat = 60 / tune["tempo"]
    bars = [chord for part in tune["form"] for chord in tune[part]["chords"]]
    seconds = len(bars) * 4 * beat
    calm, busy, rush = Layer(seconds), Layer(seconds), Layer(seconds)
    swing = tune["swing"] * beat

    def when(b):  # the second half of each beat comes a little late
        return b * beat + (swing if abs(b % 1 - 0.5) < 0.01 else 0) + rng.uniform(0, 0.006)

    for i, (root, notes) in enumerate(bars):
        at = i * 4
        for n in notes:
            calm.add(at * beat, pad(n - 12, 4 * beat), 0.055, rng.uniform(-0.5, 0.5))
        for b, picks in tune["comp"][i % len(tune["comp"])]:
            for p in picks:
                calm.add(when(at + b), keys(notes[p % len(notes)], 1.2 * beat), 0.10 * rng.uniform(0.8, 1), -0.25 + 0.16 * p)
        calm.add(when(at), bass(root, 1.7 * beat), 0.17)
        calm.add(when(at + 2.5), bass(root + (7 if i % 2 else 0), 1.1 * beat), 0.14)
        for b in [0, 2] if i % 4 != 3 else [0, 2, 3.5]:
            busy.add(when(at + b), kick(), 0.42)
        for b in [1, 3]:
            busy.add(when(at + b), snap(), 0.17, 0.1)
        for b in np.arange(0, 4, 0.5):
            busy.add(when(at + b), hat(0.09 if b == 3.5 else 0.035), 0.075 if b % 1 else 0.05, 0.3)
        for k in range(16):
            rush.add((at + k / 4) * beat, pluck(notes[(k * 3 + i) % len(notes)] + (12 if k % 8 > 4 else 0), 0.2), 0.075 * (1 if k % 4 == 0 else 0.7), 0.6 * np.sin(k * 0.8))
            rush.add((at + k / 4) * beat, hat(0.02), 0.05 * (1 if k % 4 == 2 else 0.6), -0.3)
        for b in range(4):
            rush.add((at + b) * beat, kick(), 0.22)
            rush.add((at + b + 0.5) * beat, bass(root + 12, 0.35 * beat), 0.13)
    bar = 0
    for part in tune["form"]:
        for i, melody in enumerate(tune[part]["melody"]):
            for b, note in melody:
                busy.add(when((bar + i) * 4 + b), marimba(note, 1), 0.23, -0.15)
        bar += len(tune[part]["chords"])
    for layer, name, wet in [(calm, "calm", 0.35), (busy, "busy", 0.18), (rush, "rush", 0.15)]:
        layer.room(wet)
        save("%s_%s" % (tune["name"], name), np.tanh(layer.sound * 1.25))


def save(name, sound):
    path = os.path.join(HERE, name + ".ogg")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "2", path],
                   input=sound.T.astype("<f4").tobytes(), check=True)
    print(name, "%.1f s, peak %.2f, loudness %.3f" % (sound.shape[1] / RATE, abs(sound).max(), np.sqrt((sound**2).mean())))


def hum():
    """Traffic far away: noise that is loudest around 200 Hz, and swells. Made as a spectrum, so that it is a perfect loop."""
    n = 12 * RATE
    f = np.fft.rfftfreq(n, 1 / RATE)
    shape = (f / 200) / (1 + (f / 200) ** 2.6)
    t = np.arange(n) / n
    sides = [np.fft.irfft(shape * np.exp(2j * np.pi * rng.random(len(f))), n) * (1 + 0.35 * np.sin(2 * np.pi * (2 * t + s)) + 0.2 * np.sin(2 * np.pi * 5 * t)) for s in [0, 0.4]]
    sound = np.array(sides)
    save("hum", sound / abs(sound).max() * 0.8)


# A chord: its bass note, and its notes from the bottom.
MORNING = {
    "name": "morning", "tempo": 96, "swing": 0.09, "form": "AABA",
    "comp": [[(0, [0, 1, 2]), (1.5, [2, 3]), (2.5, [1, 3])], [(0, [0, 2, 3]), (1, [1]), (2.5, [2, 3]), (3.5, [1])]],
    "A": {"chords": [(41, [65, 69, 72, 76]), (45, [64, 67, 69, 72]), (46, [65, 69, 70, 74]), (36, [65, 67, 70, 72]),
                     (38, [65, 69, 72, 76]), (45, [64, 67, 69, 72]), (46, [65, 69, 70, 74]), (36, [65, 67, 70, 72])],
          "melody": [[(0, 72), (1, 69), (1.5, 72), (2.5, 77)], [(0, 76), (1.5, 72), (2.5, 69)], [(0, 74), (1, 77), (2, 74), (2.5, 72)], [(0, 67), (0.5, 72)],
                     [(0, 81), (1, 77), (1.5, 76), (2.5, 74)], [(0, 76), (1.5, 79), (2.5, 76)], [(0, 74), (1, 72), (1.5, 70), (2.5, 74)], [(0, 72)]]},
    "B": {"chords": [(46, [65, 69, 70, 74]), (36, [64, 67, 70, 72]), (45, [64, 67, 69, 72]), (38, [65, 69, 72, 74]),
                     (43, [65, 69, 70, 74]), (36, [65, 67, 70, 72]), (41, [64, 67, 69, 72]), (41, [65, 67, 69, 72])],
          "melody": [[(0, 77), (0.5, 74), (1.5, 77), (2, 81)], [(0, 79), (1, 76), (2, 72)], [(0, 76), (0.5, 72), (1.5, 76), (2, 79)], [(0, 77), (1, 74), (2, 69)],
                     [(0, 70), (1, 74), (1.5, 77), (2.5, 81)], [(0, 79), (1.5, 77), (2.5, 74)], [(0, 72), (3, 69)], [(0, 65), (0.5, 69), (1, 72)]]},
}
HARBOUR = {
    "name": "harbour", "tempo": 84, "swing": 0.13, "form": "AABA",
    "comp": [[(0, [0, 1, 2, 3]), (2.5, [1, 2, 3])], [(0.5, [1, 2, 3]), (1.5, [0, 2]), (3, [1, 3])]],
    "A": {"chords": [(40, [62, 66, 67, 71]), (45, [61, 64, 67, 71]), (38, [61, 64, 66, 69]), (47, [62, 66, 69, 71]),
                     (40, [62, 66, 67, 71]), (45, [61, 64, 67, 71]), (38, [61, 64, 66, 69]), (38, [62, 64, 66, 69])],
          "melody": [[(0, 71), (0.5, 74), (1.5, 78), (3, 76)], [(0, 73), (1.5, 71), (2.5, 69)], [(0, 66), (0.5, 69), (1.5, 73), (2.5, 76)], [(0, 74), (1, 71)],
                     [(0, 79), (1, 78), (1.5, 74), (2.5, 71)], [(0, 73), (0.5, 76), (1.5, 79), (3, 78)], [(0, 76), (1.5, 73), (2.5, 69)], [(0, 74)]]},
    "B": {"chords": [(43, [62, 66, 67, 71]), (45, [61, 64, 67, 69]), (42, [61, 64, 66, 69]), (47, [62, 66, 69, 71]),
                     (43, [62, 66, 67, 71]), (45, [61, 64, 67, 69]), (38, [62, 64, 66, 69]), (45, [62, 64, 67, 69])],
          "melody": [[(0, 74), (1, 78), (2, 79)], [(0, 76), (1, 73), (2, 69)], [(0, 73), (0.5, 76), (1.5, 78)], [(0, 74), (1.5, 71), (2.5, 66)],
                     [(0, 67), (0.5, 71), (1, 74), (2, 78)], [(0, 76), (1.5, 73), (3, 71)], [(0, 74), (1, 69), (2, 66)], []]},
}
LANTERNS = {  # for the night and the snow
    "name": "lanterns", "tempo": 76, "swing": 0.1, "form": "AABA",
    "comp": [[(0, [0, 2, 3]), (2, [1, 3])], [(0.5, [1, 2]), (2.5, [0, 3])]],
    "A": {"chords": [(36, [62, 63, 67, 70]), (41, [60, 63, 67, 68]), (46, [60, 62, 65, 68]), (39, [62, 65, 67, 70]),
                     (44, [60, 63, 67, 70]), (41, [60, 63, 67, 68]), (43, [62, 65, 67, 70]), (43, [60, 62, 65, 67])],
          "melody": [[(0, 79), (1.5, 75), (3, 74)], [(0, 72), (2, 75)], [(0, 77), (1.5, 74), (3, 72)], [(0, 70)],
                     [(0, 72), (1, 75), (2, 79)], [(0, 80), (1.5, 79), (3, 75)], [(0, 77), (2, 74)], [(0, 72), (1.5, 74)]]},
    "B": {"chords": [(44, [60, 63, 67, 70]), (46, [62, 65, 68, 70]), (43, [62, 65, 67, 70]), (36, [62, 63, 67, 70]),
                     (44, [60, 63, 67, 70]), (46, [62, 65, 68, 70]), (39, [62, 65, 67, 70]), (43, [60, 62, 65, 67])],
          "melody": [[(0, 84), (1.5, 82), (3, 79)], [(0, 80), (2, 77)], [(0, 79), (1.5, 77), (3, 74)], [(0, 75), (2, 72)],
                     [(0, 75), (1, 79), (2, 82)], [(0, 80), (1.5, 77), (3, 74)], [(0, 79)], []]},
}
DOWNTOWN = {  # for big cities, works and the desert
    "name": "downtown", "tempo": 110, "swing": 0.06, "form": "AABA",
    "comp": [[(0, [0, 2, 3]), (0.5, [1]), (2.5, [1, 2, 3])], [(1, [0, 2, 3]), (1.5, [3]), (3, [1, 2]), (3.5, [3])]],
    "A": {"chords": [(45, [64, 67, 71, 72]), (45, [64, 67, 69, 72]), (38, [64, 66, 69, 72]), (38, [66, 69, 71, 72]),
                     (41, [64, 67, 69, 72]), (43, [62, 65, 69, 71]), (45, [64, 67, 71, 72]), (40, [62, 67, 69, 71])],
          "melody": [[(0, 76), (0.5, 79), (1.5, 81), (3, 79)], [(0.5, 76), (1.5, 74), (2, 72)], [(0, 74), (0.5, 76), (1.5, 78), (3, 81)], [(1, 78), (2, 76)],
                     [(0, 84), (0.5, 81), (1.5, 79), (2.5, 76)], [(0, 74), (1.5, 77), (2.5, 79)], [(0, 81), (3, 79)], [(0.5, 76), (1.5, 74)]]},
    "B": {"chords": [(41, [64, 67, 69, 72]), (43, [62, 65, 67, 71]), (40, [62, 64, 67, 71]), (45, [64, 67, 69, 72]),
                     (41, [64, 67, 69, 72]), (43, [62, 65, 67, 71]), (38, [64, 66, 69, 72]), (40, [62, 67, 69, 71])],
          "melody": [[(0, 81), (1, 84), (2.5, 83)], [(0, 79), (1.5, 74)], [(0, 79), (1, 83), (2.5, 81)], [(0, 76), (1.5, 72)],
                     [(0, 77), (0.5, 79), (1, 81), (2.5, 84)], [(0, 83), (1.5, 79), (2.5, 74)], [(0, 78), (1, 81), (2, 84)], [(0, 83)]]},
}
for tune in [MORNING, HARBOUR]:
    play(tune)
hum()
for tune in [LANTERNS, DOWNTOWN]:
    play(tune)
