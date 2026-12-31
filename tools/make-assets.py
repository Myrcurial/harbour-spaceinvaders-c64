#!/usr/bin/env python3
"""Generate the C64-style sound effects and app icons for harbour-spaceinvaders-c64.

Pure standard library: square-wave/noise synthesis into 16-bit PCM WAVs, and a
hand-rolled PNG writer for the pixel-art invader icons. Re-run after tuning:

    python3 tools/make-assets.py
"""
import math
import os
import random
import struct
import wave
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOUND_DIR = os.path.join(ROOT, "qml", "sounds")
ICON_DIR = os.path.join(ROOT, "icons")
RATE = 22050

# --- C64 palette (from the series' phosphor/blue themes) ---
BLUE = (0x40, 0x31, 0x8D)
LIGHT = (0xA5, 0xA5, 0xFF)
GREEN = (0x33, 0xFF, 0x66)


def write_wav(name, samples):
    path = os.path.join(SOUND_DIR, name)
    with wave.open(path, "w") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        frames = b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32000)) for s in samples
        )
        wav.writeframes(frames)
    print("wrote", path)


def square(freq, t, duty=0.5):
    return 1.0 if (t * freq) % 1.0 < duty else -1.0


def envelope(i, n, attack=0.01, release=0.25):
    a = max(1, int(n * attack))
    r = max(1, int(n * release))
    if i < a:
        return i / a
    if i > n - r:
        return max(0.0, (n - i) / r)
    return 1.0


def tone(duration, notes, duty=0.5, volume=0.8):
    """notes: list of (freq, seconds); concatenated square-wave melody."""
    out = []
    for freq, secs in notes:
        n = int(RATE * secs)
        for i in range(n):
            t = i / RATE
            out.append(square(freq, t, duty) * volume * envelope(i, n))
    return out


def noise(duration, volume=0.7, decay=3.0):
    n = int(RATE * duration)
    rnd = random.Random(42)
    return [rnd.uniform(-1, 1) * volume * math.exp(-decay * i / n) for i in range(n)]


def make_sounds():
    # Classic four-note march loop, one note per file so Sounds.qml can cycle.
    march_freqs = [98.0, 87.0, 78.0, 65.0]
    for idx, freq in enumerate(march_freqs, start=1):
        write_wav("march%d.wav" % idx, tone(0.16, [(freq, 0.16)], duty=0.5, volume=0.75))

    # Player shot: fast descending zap.
    write_wav("shoot.wav", tone(0.14, [(880, 0.05), (660, 0.05), (440, 0.04)], duty=0.25, volume=0.6))

    # Invader killed: short noise burst with a descending blip.
    kill = noise(0.12, volume=0.6, decay=6.0)
    write_wav("kill.wav", kill)

    # Bunker hit: low thud.
    write_wav("bunker.wav", tone(0.09, [(110, 0.09)], duty=0.5, volume=0.7))

    # UFO: warbling siren while it crosses.
    n = int(RATE * 0.5)
    ufo = []
    for i in range(n):
        t = i / RATE
        freq = 500 + 220 * math.sin(2 * math.pi * 6 * t)
        ufo.append(square(freq, t, 0.5) * 0.45 * envelope(i, n, release=0.1))
    write_wav("ufo.wav", ufo)

    # UFO killed: rising arpeggio.
    write_wav("ufohit.wav", tone(0.3, [(440, 0.08), (660, 0.08), (880, 0.14)], duty=0.25, volume=0.7))

    # Player hit: descending noise + tone.
    hit = noise(0.35, volume=0.75, decay=2.5)
    write_wav("hit.wav", hit)

    # Game over: slow descending minor phrase.
    write_wav("over.wav", tone(0.7, [(330, 0.2), (262, 0.2), (196, 0.3)], duty=0.5, volume=0.7))

    # Wave cleared: rising fanfare.
    write_wav("wave.wav", tone(0.45, [(392, 0.12), (523, 0.12), (659, 0.21)], duty=0.25, volume=0.7))

    # Extra life / continue coin.
    write_wav("coin.wav", tone(0.18, [(988, 0.06), (1319, 0.12)], duty=0.25, volume=0.6))


# --- icons ---
# Classic 11x8 "crab" invader sprite, two animation frames.
SPRITE_A = [
    "..X.....X..",
    "...X...X...",
    "..XXXXXXX..",
    ".XX.XXX.XX.",
    "XXXXXXXXXXX",
    "X.XXXXXXX.X",
    "X.X.....X.X",
    "...XX.XX...",
]
SPRITE_B = [
    "..X.....X..",
    "X..X...X..X",
    "X.XXXXXXX.X",
    "XXX.XXX.XXX",
    "XXXXXXXXXXX",
    ".XXXXXXXXX.",
    "..X.....X..",
    ".X.......X.",
]


def write_png(path, size, pixels):
    """pixels: list of rows of (r, g, b) tuples, len(pixels) == size."""
    raw = b""
    for row in pixels:
        raw += b"\x00" + b"".join(struct.pack("BBB", *px) for px in row)

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as fh:
        fh.write(png)
    print("wrote", path)


def make_icons():
    for size in (86, 108, 128, 172):
        # Scale the 11x8 sprite to fill the icon with a margin; frame alternates
        # by size so the four icons read as a set.
        sprite = SPRITE_A if size in (86, 128) else SPRITE_B
        cols, rows = len(sprite[0]), len(sprite)
        margin = max(2, size // 10)
        cell = (size - 2 * margin) // max(cols, rows)
        ox = (size - cols * cell) // 2
        oy = (size - rows * cell) // 2
        pixels = []
        for y in range(size):
            row = []
            for x in range(size):
                sx, sy = (x - ox) // cell, (y - oy) // cell
                on = (0 <= sx < cols and 0 <= sy < rows and sprite[sy][sx] == "X")
                if on:
                    row.append(GREEN if y > size // 2 else LIGHT)
                elif 2 <= x < size - 2 and 2 <= y < size - 2:
                    row.append(BLUE)
                else:
                    row.append((0x2A, 0x1F, 0x5C))
            pixels.append(row)
        write_png(os.path.join(ICON_DIR, "%d.png" % size), size, pixels)


if __name__ == "__main__":
    os.makedirs(SOUND_DIR, exist_ok=True)
    os.makedirs(ICON_DIR, exist_ok=True)
    make_sounds()
    make_icons()