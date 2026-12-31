"""A small synthesis toolkit for the sound effects.

Everything is float64 at `R` until it is written. Loops are made seamless by
synthesising a tail and folding it back over the head, so nothing clicks at the
wrap. Levels are left generous here; the mix sets the real loudness.
"""
import numpy as np
import wave
import os

R = 48000
rng = np.random.default_rng(20261231)


# ---------------------------------------------------------------- generators

def t(secs):
    return np.arange(int(secs * R)) / R


def noise(secs):
    return rng.normal(size=int(secs * R))


def pink(secs):
    """Noise falling at 3 dB an octave: the colour most natural sounds sit in."""
    x = noise(secs)
    f = np.fft.rfft(x)
    k = np.fft.rfftfreq(len(x), 1 / R)
    f[1:] /= np.sqrt(k[1:])
    f[0] = 0
    return _unit(np.fft.irfft(f, len(x)))


def brown(secs):
    """Noise falling at 6 dB an octave: weight, rumble, the bottom of a fire."""
    x = noise(secs)
    f = np.fft.rfft(x)
    k = np.fft.rfftfreq(len(x), 1 / R)
    f[1:] /= k[1:]
    f[0] = 0
    return _unit(np.fft.irfft(f, len(x)))


def sine(freq, secs, phase=0.0):
    q = t(secs)
    if np.isscalar(freq):
        return np.sin(2 * np.pi * freq * q + phase)
    return np.sin(2 * np.pi * np.cumsum(freq) / R + phase)


def saw(freq, secs, n=18):
    """A band-limited sawtooth, for anything with a motor in it."""
    q = t(secs)
    ph = 2 * np.pi * (np.cumsum(np.full(len(q), freq) if np.isscalar(freq) else freq) / R)
    return sum(np.sin(ph * k) / k for k in range(1, n + 1)) * (2 / np.pi)


# ---------------------------------------------------------------- shaping

def _unit(x):
    m = np.max(np.abs(x))
    return x / m if m > 1e-12 else x


def band(x, lo=0.0, hi=24000.0, order=4):
    """A zero-phase band pass, done in the frequency domain."""
    f = np.fft.rfft(x)
    k = np.fft.rfftfreq(len(x), 1 / R)
    g = np.ones_like(k)
    if hi < R / 2:
        g = g / (1 + (k / hi) ** (2 * order))
    if lo > 0:
        g = g * (1 - 1 / (1 + (k / lo) ** (2 * order)))
    return np.fft.irfft(f * g, len(x))


def peak(x, freq, q=4.0, gain=6.0):
    """Lift one resonance: a room mode, a mask cavity, a pipe."""
    f = np.fft.rfft(x)
    k = np.fft.rfftfreq(len(x), 1 / R)
    bw = freq / q
    g = 1 + (gain - 1) * np.exp(-0.5 * ((k - freq) / bw) ** 2)
    return np.fft.irfft(f * g, len(x))


def tilt(x, db_per_oct, pivot=1000.0):
    f = np.fft.rfft(x)
    k = np.fft.rfftfreq(len(x), 1 / R)
    k = np.maximum(k, 1.0)
    g = 10 ** (db_per_oct * np.log2(k / pivot) / 20)
    return np.fft.irfft(f * g, len(x))


def env(secs, attack=0.002, decay=0.2, hold=0.0, curve=1.0):
    q = t(secs)
    a = np.clip(q / max(attack, 1e-6), 0, 1)
    d = np.exp(-np.maximum(q - attack - hold, 0) / max(decay, 1e-6))
    return (a * d) ** curve


def fade(x, inn=0.01, out=0.01):
    n = len(x)
    y = x.copy()
    i = max(1, int(inn * R))
    o = max(1, int(out * R))
    y[:i] *= np.linspace(0, 1, i)
    y[-o:] *= np.linspace(1, 0, o)
    return y


def wobble(secs, rate, depth, seed_shift=0.0):
    """A slow, irregular modulator: nothing in the world moves on a clean sine."""
    n = int(secs * R)
    base = band(rng.normal(size=n), 0.0, rate, 2)
    return 1.0 + depth * _unit(base) * (1.0 + 0.0 * seed_shift)


def saturate(x, drive=2.0):
    """Soft clipping. Adds the harmonics that make a sound feel loud when it is not."""
    return np.tanh(x * drive) / np.tanh(drive)


def compress(x, thresh=0.35, ratio=4.0, attack=0.004, release=0.12):
    """A level follower with a simple gain law; keeps beds dense and steady."""
    a = np.exp(-1 / (attack * R))
    r = np.exp(-1 / (release * R))
    e = np.abs(x)
    env_ = np.empty_like(e)
    g = 0.0
    for i in range(len(e)):
        c = a if e[i] > g else r
        g = c * g + (1 - c) * e[i]
        env_[i] = g
    over = np.maximum(env_ / thresh, 1.0)
    return x / over ** (1 - 1 / ratio)


def duck(x, by, amount=0.7, smooth=0.02):
    """Pull one layer down where another is loud, so they do not fight."""
    k = int(smooth * R)
    e = np.convolve(np.abs(by), np.ones(k) / k, mode="same")
    return x * (1 - amount * _unit(e))


# ---------------------------------------------------------------- space

def verb(x, secs=1.2, damp=0.45, mix=0.3, pre=0.012, size=1.0):
    """A cheap feedback-delay reverb, for ambience baked into a sound.

    Live spaces are done with the engine's reverb bus; this is for sounds that
    should carry their own room wherever they are heard, like a collapse.
    """
    delays = [int(R * d * size) for d in (0.0297, 0.0371, 0.0411, 0.0437, 0.0532, 0.0619)]
    out = np.zeros(len(x) + int(secs * R))
    src = np.concatenate([np.zeros(int(pre * R)), x, np.zeros(int(secs * R) - int(pre * R))])
    for d in delays:
        buf = np.zeros(len(out))
        g = 10 ** (-3 * d / (secs * R))
        fb = 0.0
        prev = 0.0
        for i in range(len(out)):
            v = src[i] + (buf[i - d] if i >= d else 0.0) * g
            prev = prev * damp + v * (1 - damp)
            buf[i] = prev
        out += buf
    out = out[: len(x) + int(secs * R)] / len(delays)
    wet = band(out, 90, 9000)
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    return dry * (1 - mix) + wet * mix * 2.2


def seamless(x, cross=0.5):
    """Fold the tail back over the head so a loop wraps without a seam."""
    n = int(cross * R)
    if n * 2 >= len(x):
        n = len(x) // 4
    head = x[:n].copy()
    tail = x[-n:].copy()
    w = np.linspace(0, 1, n)
    x = x[:-n].copy()
    x[:n] = head * w + tail * (1 - w)
    return x


def scatter(secs, count, make, spread=1.0, weight=1.4):
    """Drop `count` short events across `secs`, wrapping at the ends."""
    buf = np.zeros(int(secs * R))
    for _ in range(count):
        y = make()
        at = int(rng.uniform(0, secs) * R)
        g = rng.uniform(0.08, 1.0) ** weight * spread
        for k in range(len(y)):
            buf[(at + k) % len(buf)] += y[k] * g
    return buf


# ---------------------------------------------------------------- output

def stereo(left, right):
    n = min(len(left), len(right))
    return np.stack([left[:n], right[:n]], axis=1)


def widen(x, spread=0.011):
    """Two slightly different views of one mono source: width without phasing."""
    d = int(spread * R)
    l = band(x, 0, 20000)
    r = np.roll(x, d) * 0.92 + np.roll(x, -d // 3) * 0.08
    return stereo(l, r)


def save(name, x, peak_at=0.85, out="audio"):
    os.makedirs(out, exist_ok=True)
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x))
    if m > 1e-12:
        x = x / m * peak_at
    x = np.clip(x, -1.0, 1.0)
    ch = 1 if x.ndim == 1 else x.shape[1]
    data = (x * 32767).astype("<i2")
    with wave.open(f"{out}/{name}.wav", "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(R)
        w.writeframes(data.tobytes())
    return f"{name}.wav"
