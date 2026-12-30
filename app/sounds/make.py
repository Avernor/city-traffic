"""Makes the sounds of the game from nothing, so that nobody else has rights to them: python3 app/sounds/make.py"""
import math, os, random, struct, wave

RATE = 22050


def save(name, seconds, sample, loud=0.8):
    values = [sample(i / RATE) for i in range(int(seconds * RATE))]
    peak = max(map(abs, values))
    with wave.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), name + ".wav"), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes(b"".join(struct.pack("<h", int(v / peak * loud * 32767)) for v in values))


def sine(f, t):
    return math.sin(math.tau * f * t)


def bell(f, t):  # a soft marimba
    return (sine(f, t) + 0.35 * sine(4 * f, t) * math.exp(-t * 30)) * math.exp(-t * 9) * min(1, t * 400) if t >= 0 else 0


random.seed(1)
low = [0.0]


def rumble():  # noise without its highest part
    low[0] += 0.18 * (random.uniform(-1, 1) - low[0])
    return low[0]


save("click", 0.06, lambda t: sine(900 - 5000 * t, t) * math.exp(-t * 90), 0.35)
save("tick", 0.05, lambda t: sine(1500, t) * math.exp(-t * 120), 0.4)
save("build", 0.55, lambda t: 1.6 * sine(150 - 160 * t, t) * math.exp(-t * 14) + 2 * rumble() * math.exp(-t * 16)
     + 0.5 * bell(523, t - 0.1) + 0.5 * bell(784, t - 0.18))
save("demolish", 0.7, lambda t: (rumble() * (1.5 if random.random() < 0.985 else 5)) * math.exp(-t * 6) + 0.5 * sine(90 - 60 * t, t) * math.exp(-t * 12))
save("undo", 0.22, lambda t: sine(420 + 900 * t, t) * math.sin(math.pi * t / 0.22), 0.35)
save("horn", 0.28, lambda t: (math.copysign(0.5, sine(415, t)) + math.copysign(0.5, sine(523, t)) + sine(415, t)) * min(1, t * 60, (0.28 - t) * 40), 0.25)
def chirp(t, at, low, high_, long):
    u = (t - at) / long
    return sine((low + (high_ - low) * u / 2), t - at) * math.sin(math.pi * u) if 0 < u < 1 else 0


save("bird1", 0.7, lambda t: sum(chirp(t, 0.13 * i, 3400, 4300 - 250 * i, 0.09) for i in range(4)), 0.5)
save("bird2", 0.8, lambda t: chirp(t, 0, 2600, 3500, 0.22) + chirp(t, 0.27, 3300, 2500, 0.3), 0.5)
save("star", 0.5, lambda t: bell(1319, t) + 0.6 * bell(1976, t - 0.05), 0.6)
save("relief", 0.35, lambda t: bell(1047, t) + 0.8 * bell(1397, t - 0.07), 0.4)
save("drum", 0.35, lambda t: sine(58 + 40 * math.exp(-t * 30), t) * math.exp(-t * 13) * min(1, t * 300), 0.7)
save("win", 1.8, lambda t: sum(bell(f, t - at) for f, at in [(523, 0), (659, 0.12), (784, 0.24), (1047, 0.4), (784, 0.62), (1047, 0.76), (1319, 0.76)]))
save("lose", 0.8, lambda t: bell(392, t) + bell(330, t - 0.18) + bell(262, t - 0.38), 0.6)
