"""Synthesises every sound in the game.

Nothing here is sampled. Each sound is built in layers the way a sound editor
would cut one: a sub layer you feel, a body layer that carries the sound, a
transient that makes it arrive, and air on top. Loops are seamless, impacts
come in several takes so a repeat never machine-guns, and the fire is left as
four separate beds so the game can mix it live against what the fire is doing.

    python tools/make_audio.py           # everything
    python tools/make_audio.py fire      # only names containing "fire"
"""
import os
import sys
import numpy as np
from dsp import (R, rng, t, noise, pink, brown, sine, saw, band, peak, tilt,
                 env, fade, wobble, saturate, compress, verb, seamless,
                 scatter, stereo, widen, save, _unit)

only = sys.argv[1] if len(sys.argv) > 1 else ""
made = []
DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")


def out(name, x, p=0.85):
    if only and only not in name:
        return
    made.append(save(name, x, p, DIR))
    print("  " + made[-1])


def mix(buf, y, at, g=1.0):
    """Add `y` into `buf` at `at` seconds, clipped to the buffer."""
    i = int(at * R)
    if i >= len(buf):
        return buf
    n = min(len(y), len(buf) - i)
    buf[i:i + n] += y[:n] * g
    return buf


# ===================================================================== fire
# Four beds, mixed live. Apart they are unremarkable; together, and moving
# against each other, they are a fire in a room rather than a noise loop.

def fire_beds():
    s = 6.0
    # The pressure you feel in your chest before you hear anything.
    sub = brown(s) * wobble(s, 1.6, 0.55)
    sub = band(sub, 16, 62, 6)
    sub += sine(33, s) * 0.25 * _unit(band(noise(s), 0, 1.2))
    out("fire_sub", seamless(sub), 0.95)

    # The roar: pink noise through the room's own resonances, breathing.
    body = pink(s) * wobble(s, 2.4, 0.45) * wobble(s, 0.45, 0.35)
    body = band(body, 55, 420, 3)
    body = peak(body, 96, 3.0, 2.4)
    body = peak(body, 173, 4.0, 1.8)
    body = peak(body, 258, 5.0, 1.4)
    body = saturate(body * 1.4, 1.6)
    out("fire_body", seamless(body), 0.9)

    # Crackle: hundreds of small splits, each its own pitch and decay.
    def tick():
        d = rng.uniform(0.0015, 0.016)
        lo = rng.uniform(700, 2400)
        y = band(noise(0.06), lo, lo * rng.uniform(2.2, 4.5), 2)
        return y * env(0.06, 0.0003, d)

    cr = scatter(s, 420, tick, 1.0, 1.6)
    # ...and the slow tick-tick of wood giving up its moisture.
    for _ in range(14):
        at = rng.uniform(0, s)
        n = rng.integers(3, 7)
        for k in range(n):
            mix(cr, tick(), (at + k * rng.uniform(0.04, 0.11)) % s, rng.uniform(0.4, 1.0) * 0.8)
    out("fire_crackle", seamless(band(cr, 500, 11000)), 0.88)

    # Air being pulled into it.
    hiss = noise(s) * wobble(s, 3.2, 0.5) * wobble(s, 0.7, 0.4)
    hiss = band(hiss, 2800, 12000, 2)
    out("fire_hiss", seamless(hiss), 0.8)


def fire_events():
    # Pops: a single sharp split in a burning board.
    for i in range(4):
        d = rng.uniform(0.004, 0.02)
        f0 = rng.uniform(380, 900)
        x = band(noise(0.35), f0, f0 * 6, 2) * env(0.35, 0.0002, d)
        x += sine(f0 * rng.uniform(0.8, 1.3), 0.35) * env(0.35, 0.0004, d * 0.6) * 0.5
        x += band(noise(0.35), 90, 260, 2) * env(0.35, 0.001, d * 2.5) * 0.7
        out("pop%d" % i, fade(x, 0.0002, 0.05), 0.8)

    # Cracks: a joist or a stud letting go.
    for i in range(4):
        x = np.zeros(int(0.9 * R))
        f0 = rng.uniform(120, 230)
        x += sine(np.linspace(f0, f0 * 0.55, len(x)), 0.9) * env(0.9, 0.0006, 0.08) * 0.9
        x += band(noise(0.9), 300, 4200, 2) * env(0.9, 0.0003, rng.uniform(0.02, 0.07))
        for _ in range(rng.integers(4, 10)):
            mix(x, band(noise(0.12), rng.uniform(700, 2200), 7000, 2) * env(0.12, 0.0003, 0.012),
                rng.uniform(0.01, 0.4), rng.uniform(0.2, 0.8))
        out("crack%d" % i, fade(x, 0.0003, 0.1), 0.85)

    # Flashover: the room draws breath, then everything in it lights at once.
    s = 4.2
    x = np.zeros(int(s * R))
    q = t(s)
    draw = band(noise(s), 400, 5000, 2) * np.clip(q / 1.25, 0, 1) ** 2 * np.clip((1.3 - q) / 0.3, 0, 1)
    x += draw * 0.5
    i0 = int(1.25 * R)
    hit = np.concatenate([np.zeros(i0), np.ones(len(x) - i0)])
    sw = sine(np.concatenate([np.full(i0, 80.0), np.linspace(92, 31, len(x) - i0)]), s)
    x += sw * hit * env(s, 0.012, 1.5) * np.roll(np.ones_like(q), i0) * 1.2
    roar = band(pink(s), 50, 900, 2) * wobble(s, 5.0, 0.5)
    x += roar * hit * (np.clip((q - 1.25) / 0.08, 0, 1) * np.exp(-np.maximum(q - 1.35, 0) / 1.1)) * 1.5
    air = band(noise(s), 1500, 11000, 2)
    x += air * hit * (np.clip((q - 1.24) / 0.03, 0, 1) * np.exp(-np.maximum(q - 1.3, 0) / 0.55)) * 0.75
    x = saturate(x, 1.3)
    out("flashover", fade(verb(x, 1.1, 0.5, 0.26), 0.004, 0.4), 0.95)

    # Rollover: fire running across the ceiling over your head.
    s = 2.6
    q = t(s)
    x = band(pink(s), 120, 2600, 2) * wobble(s, 7.0, 0.6)
    x *= np.clip(q / 0.25, 0, 1) * np.exp(-np.maximum(q - 0.4, 0) / 0.8)
    x += band(noise(s), 2000, 9000, 2) * np.clip(q / 0.15, 0, 1) * np.exp(-q / 0.5) * 0.5
    x += sine(np.linspace(140, 62, len(q)), s) * env(s, 0.03, 0.5) * 0.45
    out("rollover", fade(x, 0.004, 0.3), 0.85)

    # A window goes and the fire inhales through it.
    s = 3.0
    q = t(s)
    x = band(noise(s), 180, 2400, 2) * (np.clip(q / 0.9, 0, 1) ** 1.6 * np.exp(-np.maximum(q - 1.1, 0) / 0.9))
    x += band(brown(s), 30, 150, 3) * np.clip(q / 1.2, 0, 1) * 0.8
    out("vent", fade(x, 0.02, 0.4), 0.8)


# ==================================================================== water

def water():
    s = 5.0
    # A straight stream: pressure, a hard core, and the shear around it.
    jet = band(noise(s), 260, 7000, 2) * wobble(s, 9.0, 0.22)
    jet = peak(jet, 620, 2.0, 2.2)
    jet += band(brown(s), 45, 220, 3) * 1.1
    jet = compress(jet * 1.3, 0.4, 3.0)
    out("water_jet", seamless(jet), 0.82)

    # Fog: less water, more air, and it moves.
    fog = band(noise(s), 900, 11000, 2) * wobble(s, 5.0, 0.4) * wobble(s, 1.1, 0.3)
    fog += band(noise(s), 300, 1400, 2) * 0.45
    out("water_fog", seamless(fog), 0.72)

    # Water arriving on things.
    def drip():
        d = rng.uniform(0.004, 0.03)
        return band(noise(0.07), rng.uniform(600, 2600), 9000, 2) * env(0.07, 0.0004, d)

    hit = scatter(s, 900, drip, 1.0, 1.1) + band(noise(s), 120, 700, 2) * 0.5
    out("water_hit", seamless(hit), 0.7)

    # Steam: the room answering back.
    st = band(noise(s), 2400, 10000, 2) * wobble(s, 2.0, 0.45) * wobble(s, 0.4, 0.35)
    st += band(noise(s), 700, 2400, 2) * 0.35
    out("steam", seamless(st), 0.72)

    # The crack of water flashing off a hot surface.
    for i in range(3):
        d = 1.1
        q = t(d)
        x = band(noise(d), 1800, 13000, 2) * (np.clip(q / 0.004, 0, 1) * np.exp(-q / rng.uniform(0.12, 0.3)))
        x += band(noise(d), 400, 1800, 2) * env(d, 0.002, 0.09) * 0.6
        x += sine(np.linspace(900, 320, len(q)), d) * env(d, 0.001, 0.03) * 0.3
        out("steam_burst%d" % i, fade(x, 0.0005, 0.2), 0.8)


# ===================================================================== body
# The sound of being the firefighter: the set, the mask, your own chest.

def breathing(name, cycle, effort, peak_at=0.8):
    s = cycle
    q = t(s)
    inhale_len = cycle * 0.42
    gap = cycle * 0.06
    ex_len = cycle * 0.46

    # Drawing through the regulator: noise shaped by the mask cavity.
    sh = np.clip(np.sin(np.pi * np.clip(q / inhale_len, 0, 1)), 0, 1) ** (0.8 - effort * 0.25)
    inh = band(noise(s), 380 + 160 * effort, 2200 + 1800 * effort, 2) * sh
    inh = peak(inh, 820 + 240 * effort, 3.5, 2.6)
    inh = peak(inh, 1950, 6.0, 1.5)
    inh += saw(58 + 22 * effort, s, 10) * sh * 0.06 * effort

    # And back out through the exhalation valve, which flutters.
    e0 = inhale_len + gap
    sh2 = np.clip(np.sin(np.pi * np.clip((q - e0) / ex_len, 0, 1)), 0, 1) ** 0.85
    exh = band(noise(s), 140, 820 + 500 * effort, 2) * sh2
    exh = peak(exh, 310, 3.0, 2.0)
    flut = 1 + 0.35 * effort * np.sin(2 * np.pi * (31 + 9 * effort) * q)
    exh *= flut

    x = _unit(inh) * (0.55 + 0.2 * effort) + _unit(exh) * 0.85

    # The regulator bites open at the start of the draw, and shuts at the end.
    def click(at, g, hi=6000):
        mix(x, band(noise(0.028), 1400, hi, 2) * env(0.028, 0.0002, 0.0035), at % s, g)

    click(0.015, 0.4 + 0.25 * effort)
    click(inhale_len * 0.97, 0.22)
    # A catch in the throat when you are spent.
    if effort > 0.75:
        mix(x, band(noise(0.1), 220, 900, 2) * env(0.1, 0.004, 0.03), e0 * 1.02, 0.5)
    out(name, seamless(x, 0.12), peak_at)


def body():
    breathing("breath_calm", 4.6, 0.0, 0.7)
    breathing("breath_work", 3.0, 0.55, 0.8)
    breathing("breath_hard", 2.0, 1.0, 0.85)

    # Your own heart, heard through the mask when things go wrong.
    # Four beats to the loop at about 118 a minute, no two quite alike. (It was
    # one beat every two seconds: thirty a minute, which is nobody's heart with
    # the room coming down round them.)
    beat = 60.0 / 118.0
    s = beat * 4
    n = int(s * R)
    x = np.zeros(n + int(0.4 * R))
    for k in range(4):
        for at, g, f in ((0.0, 1.0, 56), (0.17, 0.66, 47)):
            d = 0.2
            y = sine(np.linspace(f * 1.4, f * 0.7, int(d * R)), d) * env(d, 0.006, 0.045)
            y += band(noise(d), 60, 340, 2) * env(d, 0.004, 0.032) * 0.5
            mix(x, y, 0.06 + k * beat + at + rng.uniform(-0.006, 0.006), g * rng.uniform(0.9, 1.0))
    # The loop is exactly four beats long and whatever rings past the end is
    # folded back onto the start, so the tempo does not catch at the join.
    x = band(x, 0, 420, 3)
    x[:len(x) - n] += x[n:]
    out("heart", x[:n], 0.9)

    # The set warning you: first the pre-alarm tick, then the full PASS.
    s = 2.0
    q = t(s)
    pre = np.zeros(int(s * R))
    for at in (0.0, 0.5, 1.0, 1.5):
        mix(pre, (sine(2400, 0.07) + sine(3100, 0.07) * 0.7) * env(0.07, 0.002, 0.02), at)
    out("pass_pre", seamless(pre, 0.05), 0.45)

    full = np.zeros(int(s * R))
    for k in range(8):
        f = 2700 if k % 2 == 0 else 3250
        y = (sine(f, 0.12) + sine(f * 2, 0.12) * 0.3) * np.clip(np.minimum(t(0.12) * 120, (0.12 - t(0.12)) * 120), 0, 1)
        mix(full, y, k * 0.25)
    out("pass_full", seamless(band(full, 1800, 9000, 2), 0.05), 0.5)

    # Vibralert: a hard mechanical buzz in the regulator at a quarter bottle.
    s = 1.5
    q = t(s)
    buzz = saw(880, s, 8) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 17 * q)))
    buzz = band(buzz, 500, 5200, 2) * (0.8 + 0.2 * np.sin(2 * np.pi * 3 * q))
    out("low_air", seamless(buzz, 0.08), 0.42)

    # Gear: the buckles and the bottle, every time you move.
    for i in range(3):
        d = 0.5
        x = np.zeros(int(d * R))
        for _ in range(rng.integers(3, 7)):
            f = rng.uniform(2600, 7000)
            y = (sine(f, 0.09) + sine(f * 1.6, 0.09) * 0.5) * env(0.09, 0.0004, rng.uniform(0.006, 0.03))
            mix(x, y, rng.uniform(0, 0.16), rng.uniform(0.3, 1.0))
        x += band(noise(d), 200, 1400, 2) * env(d, 0.001, 0.02) * 0.3
        out("gear%d" % i, fade(x, 0.0004, 0.1), 0.5)

    # A charged line hauled across a floor: wet canvas scraping, two heaves of
    # it, and a brass coupling knocking as it comes round a door frame.
    d = 1.15
    q = t(d)
    heave = np.clip(np.sin(np.pi * q / 0.62), 0, None) ** 1.6 * (q < 0.62) + np.clip(np.sin(np.pi * (q - 0.5) / 0.6), 0, None) ** 1.8 * 0.8
    x = band(pink(d), 180, 2400, 2) * heave * (0.75 + 0.25 * wobble(d, 23.0, 1.0))
    x += band(noise(d), 2400, 7000, 2) * heave ** 2 * 0.22
    x += band(brown(d), 40, 160, 2) * heave * 0.5
    for at, f in ((0.31, 640.0), (0.86, 520.0)):
        k = (sine(f, 0.12) + sine(f * 2.76, 0.12) * 0.4) * env(0.12, 0.0005, 0.035) + thud(120, 0.025, 0.12) * 0.6
        mix(x, k, at, 0.5)
    out("hose_drag", fade(x, 0.02, 0.2), 0.5)

    out("reg_click", fade(band(noise(0.05), 1200, 6500, 2) * env(0.05, 0.0002, 0.004), 0.0002, 0.02), 0.5)


# ================================================================ structure

def thud(f, decay, secs=0.5, bend=0.03):
    q = t(secs)
    f_ = f * (1 + bend * np.exp(-q * 40))
    return sine(f_, secs) * np.exp(-q / decay)


def steps():
    for i in range(6):  # boot on board or tile
        f = rng.uniform(72, 104)
        x = thud(f, rng.uniform(0.045, 0.08), 0.4) * 1.0
        x += thud(f * 2.1, 0.022, 0.4) * 0.5
        x += band(noise(0.4), 280, 4200, 2) * env(0.4, 0.0012, rng.uniform(0.02, 0.05)) * 0.8
        x += band(noise(0.4), 5000, 12000, 2) * env(0.4, 0.0008, 0.012) * 0.3
        out("step%d" % i, fade(x, 0.0004, 0.08), 0.62)
    for i in range(4):  # the same boot on carpet
        f = rng.uniform(58, 80)
        x = thud(f, rng.uniform(0.05, 0.09), 0.4) * 0.9
        x += band(noise(0.4), 150, 1300, 2) * env(0.4, 0.004, 0.05) * 0.6
        out("step_soft%d" % i, fade(x, 0.001, 0.1), 0.5)


def doors():
    # A hinge: a stick-slip creak that wavers, then the door meeting its frame.
    def creak(secs, f0, rough):
        q = t(secs)
        f = f0 * (1 + 0.35 * _unit(band(noise(secs), 0, 7, 2)) + 0.18 * np.sin(2 * np.pi * 4.5 * q))
        x = np.sign(sine(f, secs)) * 0.25
        x = band(x, 190, 2900, 2)
        x = peak(x, 640, 4.0, 2.2)
        x *= np.sin(np.pi * np.clip(q / secs, 0, 1)) ** 0.7 * rough
        return x

    s = 1.25
    x = creak(s, 165, 1.0)
    mix(x, band(noise(0.1), 500, 4000, 2) * env(0.1, 0.001, 0.012), 0.0, 0.5)
    x += np.concatenate([np.zeros(int(0.95 * R)), thud(130, 0.05, s - 0.95) * 0.5])
    out("door_open", fade(x, 0.003, 0.12), 0.62)

    s = 1.0
    x = creak(s, 150, 0.8) * np.linspace(1.0, 0.4, int(s * R))
    shut = thud(96, 0.085, 0.45) * 1.3 + thud(180, 0.03, 0.45) * 0.6
    shut += band(noise(0.45), 300, 5000, 2) * env(0.45, 0.0006, 0.018) * 0.8
    mix(x, shut, 0.6)
    out("door_close", fade(x, 0.003, 0.1), 0.75)

    x = np.zeros(int(0.7 * R))
    for at in (0.0, 0.17, 0.33):
        y = band(noise(0.1), 450, 4200, 2) * env(0.1, 0.0006, 0.012) + thud(165, 0.02, 0.1) * 0.7
        mix(x, y, at)
    out("door_locked", fade(x, 0.0005, 0.08), 0.6)

    # Putting your shoulder through it.
    x = thud(64, 0.1, 1.0) * 1.2
    x += band(noise(1.0), 180, 2600, 2) * env(1.0, 0.0008, 0.05)
    for _ in range(12):
        y = band(noise(0.14), rng.uniform(600, 2600), 8000, 2) * env(0.14, 0.0004, rng.uniform(0.006, 0.03))
        mix(x, y, rng.uniform(0.0, 0.3), rng.uniform(0.3, 1.0))
    out("door_force", fade(x, 0.0004, 0.15), 0.9)

    # A roller door: rattling slats and a thump at the top.
    s = 2.6
    q = t(s)
    x = band(noise(s), 90, 1100, 2) * (0.45 + 0.55 * np.sign(np.sin(2 * np.pi * 12 * q)))
    x = peak(x, 310, 3.0, 2.0) * np.clip(np.minimum(q * 4, (s - q) * 3), 0, 1)
    x += np.concatenate([np.zeros(int((s - 0.5) * R)), thud(70, 0.1, 0.5) * 1.8])
    out("garage", fade(x, 0.01, 0.1), 0.72)


def breakage():
    for i in range(3):  # a window going
        s = 1.8
        x = band(noise(s), 1600, 12000, 2) * env(s, 0.0005, 0.06) * 1.2
        for _ in range(rng.integers(50, 90)):
            f = rng.uniform(2200, 9500)
            d = rng.uniform(0.008, 0.08)
            y = (sine(f, 0.3) + sine(f * 2.3, 0.3) * 0.4) * np.exp(-t(0.3) / d)
            mix(x, y, rng.uniform(0, 1.1) ** 1.35, rng.uniform(0.05, 0.45))
        x += band(noise(s), 200, 900, 2) * env(s, 0.001, 0.05) * 0.4
        out("glass%d" % i, fade(x, 0.0004, 0.2), 0.8)

    for i in range(4):  # an axe into a door
        x = thud(rng.uniform(100, 150), 0.06, 0.6) * 1.1
        x += thud(rng.uniform(190, 260), 0.03, 0.6) * 0.6
        x += band(noise(0.6), 320, 4500, 2) * env(0.6, 0.0006, rng.uniform(0.02, 0.05)) * 1.0
        out("wood_hit%d" % i, fade(x, 0.0004, 0.12), 0.8)

    x = thud(72, 0.14, 1.4) * 1.3
    x += band(noise(1.4), 200, 2200, 2) * env(1.4, 0.001, 0.09) * 0.8
    for _ in range(30):
        y = band(noise(0.16), rng.uniform(500, 2800), 8000, 2) * env(0.16, 0.0004, rng.uniform(0.008, 0.04))
        mix(x, y, rng.uniform(0, 0.65) ** 1.3, rng.uniform(0.2, 1.0))
    out("wood_break", fade(x, 0.0004, 0.2), 0.9)

    for i in range(4):  # debris coming down
        s = 1.2
        x = np.zeros(int(s * R))
        for _ in range(rng.integers(6, 16)):
            y = thud(rng.uniform(90, 200), rng.uniform(0.02, 0.06), 0.3) * 0.8
            y += band(noise(0.3), 400, 6000, 2) * env(0.3, 0.0005, 0.02)
            mix(x, y, rng.uniform(0, 0.7), rng.uniform(0.2, 1.0))
        out("debris%d" % i, fade(x, 0.0005, 0.15), 0.72)

    # The building coming down on top of you.
    s = 4.0
    q = t(s)
    x = band(brown(s), 18, 110, 4) * (np.clip(q / 0.35, 0, 1) * np.exp(-np.maximum(q - 0.5, 0) / 1.4)) * 1.6
    x += sine(np.linspace(58, 24, len(q)), s) * env(s, 0.05, 1.2) * 0.8
    x += band(pink(s), 120, 2600, 2) * (np.clip(q / 0.2, 0, 1) * np.exp(-q / 1.0)) * 0.7
    for _ in range(70):
        y = thud(rng.uniform(80, 240), rng.uniform(0.015, 0.05), 0.25) * 0.7
        y += band(noise(0.25), 500, 7000, 2) * env(0.25, 0.0005, 0.018)
        mix(x, y, rng.uniform(0.02, 2.6), rng.uniform(0.15, 1.0))
    out("collapse", fade(verb(saturate(x, 1.2), 1.6, 0.4, 0.3), 0.004, 0.5), 0.95)

    # A cylinder letting go.
    s = 3.2
    q = t(s)
    x = sine(np.concatenate([np.linspace(110, 28, int(0.5 * R)), np.full(len(q) - int(0.5 * R), 28.0)]), s)
    x *= env(s, 0.004, 1.0) * 1.4
    x += band(noise(s), 40, 400, 3) * env(s, 0.002, 0.7) * 1.2
    x += band(noise(s), 900, 9000, 2) * env(s, 0.0006, 0.09) * 0.9
    x += band(brown(s), 14, 70, 5) * env(s, 0.02, 1.6) * 1.3
    for _ in range(40):
        y = band(noise(0.2), rng.uniform(600, 4000), 9000, 2) * env(0.2, 0.0004, rng.uniform(0.01, 0.05))
        mix(x, y, rng.uniform(0.05, 1.8), rng.uniform(0.1, 0.7))
    out("boom", fade(verb(saturate(x, 1.1), 1.5, 0.45, 0.28), 0.0006, 0.4), 0.97)


# ==================================================================== scene

def scene():
    # Diesel idle: uneven firing, a little turbo, a lot of body.
    s = 4.0
    q = t(s)
    fire_rate = 11.5
    x = np.zeros(len(q))
    for k in range(1, 26):
        amp = 1.0 / k ** 0.75
        jitter = 1 + 0.02 * _unit(band(noise(s), 0, 3, 2))
        x += np.sin(2 * np.pi * np.cumsum(np.full(len(q), fire_rate * k) * jitter) / R + k * 0.7) * amp
    x = band(x, 22, 900, 2)
    x += band(noise(s), 60, 500, 2) * 0.5
    x += band(noise(s), 1800, 5200, 2) * (0.1 + 0.05 * np.sin(2 * np.pi * 1.3 * q)) * 0.3
    x = saturate(x * 0.8, 1.4)
    out("engine", seamless(x), 0.75)

    # The pump: water through a volute, and the whine of it working.
    s = 4.0
    q = t(s)
    x = band(noise(s), 300, 4000, 2) * 0.6
    for f, g in ((1180, 0.5), (2360, 0.3), (3540, 0.14)):
        x += sine(f * (1 + 0.004 * np.sin(2 * np.pi * 0.7 * q)), s) * g
    x += band(brown(s), 30, 180, 3) * 0.9
    out("pump", seamless(band(x, 60, 9000, 2)), 0.6)

    # Electronic siren, wailing.
    s = 8.0
    q = t(s)
    f = 760 + 430 * np.sin(2 * np.pi * q / 4 - np.pi / 2)
    x = sine(f, s)
    x = x + 0.4 * np.sign(x)
    x = band(x, 320, 3400, 2)
    x = peak(x, 1300, 2.0, 1.6)
    out("siren", seamless(x, 0.3), 0.6)

    # Air horn: the evacuation signal. Three blasts, and they mean leave.
    def blast(secs=0.95):
        q = t(secs)
        sw = np.clip(np.minimum(q / 0.045, (secs - q) / 0.085), 0, 1)
        a = sum(sine(306 * k, secs, k * 0.7) / k ** 0.72 for k in range(1, 13))
        b = sum(sine(409 * k, secs, k * 0.3) / k ** 0.72 for k in range(1, 11))
        growl = 1 + 0.07 * np.sin(2 * np.pi * 7.5 * q)
        return band((a + 0.85 * b) * growl, 110, 3800, 2) * sw

    x = np.zeros(int(4.2 * R))
    for at in (0.0, 1.3, 2.6):
        mix(x, blast(), at)
    out("evac", fade(verb(x, 0.9, 0.5, 0.18), 0.002, 0.2), 0.78)

    # Smoke alarm, three chirps on a cycle.
    s = 3.0
    x = np.zeros(int(s * R))
    for at in (0.0, 0.55, 1.1):
        q = t(0.42)
        y = np.sign(sine(3150, 0.42)) * 0.55 * np.clip(np.minimum(q * 180, (0.42 - q) * 180), 0, 1)
        y += sine(6300, 0.42) * 0.12 * np.clip(np.minimum(q * 180, (0.42 - q) * 180), 0, 1)
        mix(x, y, at)
    out("smoke_alarm", seamless(band(x, 1700, 9000, 2), 0.15), 0.38)

    # Weather, in stereo, because it is all around you.
    s = 6.0
    drops = scatter(s, 2600, lambda: band(noise(0.05), rng.uniform(1200, 6000), 13000, 2) * env(0.05, 0.0004, rng.uniform(0.002, 0.014)), 1.0, 1.2)
    bed = band(noise(s), 500, 7000, 2) * 0.8 + band(noise(s), 120, 450, 2) * 0.45
    rain = seamless(drops * 0.9 + bed)
    out("rain", widen(rain, 0.013), 0.6)
    out("rain_in", widen(band(rain, 0, 1400, 3) * 1.4 + band(rain, 0, 160, 3), 0.009), 0.55)

    w = band(noise(s), 60, 1800, 2) * wobble(s, 0.5, 0.6) * wobble(s, 0.15, 0.5)
    w = peak(w, 240, 2.0, 1.6)
    out("wind", widen(seamless(w), 0.02), 0.5)


# ============================================================== voice and ui

def voices():
    # A cough is not a buzz. The throat shuts, pressure builds, and it lets go:
    # a burst of air with no pitch at all, shaped by the mouth; then the cords
    # catch for a moment on the way out and there is a short, falling, rough
    # voice in it. People cough once, or twice close together, sometimes a third
    # smaller one, never evenly, and then drag a breath back in. Each take is a
    # different fit, so no two casualties sound like the same recording.
    def hack(pitch, size, voiced, mouth):
        d = rng.uniform(0.2, 0.3) * size
        q = t(d)
        air = noise(d)
        # the mouth: three resonances, falling a little as the jaw drops
        y = band(air, 380 * mouth, 1300 * mouth, 2) * 1.0
        y += band(air, 1300 * mouth, 2700 * mouth, 2) * 0.55
        y += band(air, 2700 * mouth, 5200 * mouth, 2) * 0.16
        y = peak(y, 760 * mouth, 2.2, 5.0)
        burst = env(d, 0.004, 0.028 * size) * 1.0 + env(d, 0.02, 0.085 * size) * 0.4
        y *= burst
        # the cords catching: rough, falling, late, and under the air not over it
        f = pitch * np.linspace(1.12, 0.7, len(q)) * (1.0 + 0.035 * np.interp(q, np.linspace(0, d, 24), rng.standard_normal(24)))
        v = saw(f, d, 14) * (0.55 + 0.45 * band(noise(d), 0, 90, 1) / 0.2)
        v = band(v, 120, 1900 * mouth, 2)
        v = peak(v, 620 * mouth, 2.5, 4.0)
        late = np.clip((q - 0.03 * size) / 0.03, 0, 1) * np.exp(-np.maximum(q - 0.05, 0) / (0.07 * size))
        y += v * late * 0.5 * voiced
        return fade(y, 0.001, 0.03)

    def cough_fit(pitch, mouth=1.0):
        n = int(rng.choice([1, 2, 2, 3]))
        x = np.zeros(int(2.4 * R))
        at = 0.02
        g = 1.0
        for i in range(n):
            mix(x, hack(pitch * rng.uniform(0.93, 1.07), rng.uniform(0.85, 1.15) * (1.0 if i == 0 else 0.86), rng.uniform(0.35, 1.0), mouth * rng.uniform(0.94, 1.06)), at, g)
            at += rng.uniform(0.24, 0.42) * (1.0 if i == 0 else 0.85)
            g *= rng.uniform(0.6, 0.85)
        if rng.random() < 0.6:  # the breath dragged back in afterwards
            d = rng.uniform(0.45, 0.7)
            q = t(d)
            w = band(noise(d), 500 * mouth, 2400 * mouth, 2) * np.sin(np.pi * q / d) ** 1.5
            w = peak(w, 1100 * mouth * np.float64(1.0), 3.0, 4.0)
            mix(x, w, at + rng.uniform(0.02, 0.1), 0.11)
            at += d + 0.1
        x = x[:int(min(at + 0.3, 2.4) * R)]
        x = band(x, 110, 6500, 2)
        return fade(verb(x, 0.25, 0.7, 0.06), 0.001, 0.12)

    for i in range(5): out("cough%d" % i, cough_fit(rng.uniform(105, 190)), 0.6)
    for i in range(3): out("cough_child%d" % i, cough_fit(rng.uniform(285, 340), 1.22), 0.52)

    # Someone not coping: a low, exhausted sound through smoke.
    s = 1.6
    q = t(s)
    x = saw(118, s, 12) * np.sin(np.pi * np.clip(q / s, 0, 1)) ** 1.4
    x = band(x, 90, 1100, 2)
    x = peak(x, 420, 3.0, 2.2)
    x += band(noise(s), 300, 2200, 2) * np.sin(np.pi * np.clip(q / s, 0, 1)) * 0.25
    out("moan", fade(x, 0.03, 0.3), 0.55)

    # Radio: squelch, then the band the set actually passes.
    def squelch(up):
        s = 0.22
        q = t(s)
        n = band(noise(s), 900, 4000, 2)
        sh = np.clip((q / 0.03) if up else ((s - q) / 0.05), 0, 1)
        x = n * sh * 0.5
        mix(x, (sine(1180, 0.05) if up else sine(840, 0.05)) * env(0.05, 0.002, 0.012), 0.0, 0.6)
        return fade(x, 0.001, 0.03)

    out("radio_on", squelch(True), 0.45)
    out("radio_off", squelch(False), 0.4)

    s = 0.4
    q = t(s)
    x = np.where(q < 0.1, sine(1180, s), np.where((q > 0.13) & (q < 0.22), sine(1560, s), 0.0)) * 0.5
    x += band(noise(s), 800, 3200, 2) * 0.55 * (q > 0.22)
    out("radio", band(fade(x, 0.002, 0.05), 280, 3400, 3), 0.42)

    # Interface. Small, dry, and never startling.
    out("click", fade(band(noise(0.05), 1500, 6500, 2) * env(0.05, 0.0003, 0.004), 0.0003, 0.02), 0.4)
    out("tick", fade(band(noise(0.03), 2600, 9000, 2) * env(0.03, 0.0002, 0.002), 0.0002, 0.012), 0.3)

    def ding(freqs, s=0.8, d=0.17):
        q = t(s)
        return sum(sine(f, s) * np.exp(-q / (d / (1 + i * 0.4))) for i, f in enumerate(freqs))

    # Handing a casualty over is not a point scored, so it gets no chime: it is
    # control acknowledging you. A mic click, one short dark blip, and done. It
    # goes out over the radio bus, which filters and squashes it the rest of the
    # way.
    s = 0.34
    q = t(s)
    x = band(noise(0.012), 900, 5200, 2) * np.exp(-t(0.012) / 0.004)
    x = np.concatenate([x, np.zeros(int(s * R) - len(x))])
    blip = (sine(540, s) + sine(810, s) * 0.3) * np.exp(-q / 0.055)
    x = x * 0.5 + band(blip, 320, 2700, 3)
    out("ack", fade(x, 0.002, 0.06), 0.45)

    # The old one was two sine dings reaching 1760 Hz: a game show, not a fire.
    # Two low notes that settle rather than rise, with the body of something
    # struck instead of a tone generator, and a tail on them.
    def note(f, s, d):
        q = t(s)
        y = sine(f, s) + sine(f * 2.0, s) * 0.22 + sine(f * 3.01, s) * 0.07
        y *= np.exp(-q / d) * (1.0 - np.exp(-q / 0.006))   # struck, not switched on
        return band(y, 90, 3200, 3)

    x = np.zeros(int(1.6 * R))
    mix(x, note(294, 1.5, 0.42), 0.0)          # D4
    mix(x, note(392, 1.5, 0.52), 0.18, 0.85)   # up a fourth, and let it ring
    x = verb(x, 1.6, 0.6, 0.16, 0.012, 0.4)
    out("good", fade(x, 0.003, 0.35), 0.4)

    x = np.zeros(int(1.2 * R))
    mix(x, ding([311, 415], 0.9, 0.22), 0.0)
    mix(x, ding([262, 349], 0.9, 0.3), 0.14, 0.9)
    out("bad", fade(x, 0.004, 0.3), 0.4)

    # A valve or a coupling being worked.
    s = 0.9
    q = t(s)
    x = band(noise(s), 600, 3400, 2) * (np.sin(2 * np.pi * 8 * q) ** 2) * np.sin(np.pi * q / s)
    x += thud(150, 0.03, s) * 0.35
    out("valve", fade(x, 0.004, 0.1), 0.5)

    # Air moving past you: the fan, or a door opening onto a fire.
    s = 2.0
    q = t(s)
    x = band(noise(s), 50, 900, 2) * np.sin(np.pi * np.clip(q / s, 0, 1)) ** 1.5
    x = peak(x, 200, 2.0, 1.5)
    out("whoosh", fade(x, 0.01, 0.2), 0.7)


if __name__ == "__main__":
    print("writing to audio/ at %d Hz" % R)
    for fn in (fire_beds, fire_events, water, body, steps, doors, breakage, scene, voices):
        fn()
    print("%d files" % len(made))
