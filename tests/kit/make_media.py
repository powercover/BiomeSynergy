"""Draws all of the addon's art into Media/, from code: nothing here comes from the game's files or
from anyone else's pictures.

The land is real land: height maps made from noise, seen from the ground and lit by one sun, so
ridges, slopes and the snow on them agree with each other. Trees and props are built stroke by
stroke. Every picture is drawn larger than it's kept and scaled down.

They're made for a 4K screen, where the card is 2500 pixels wide and more, and kept as BLP: the
game's own compressed format, with every smaller size inside it, so they're sharp on a large screen
and calm on a small one.

python make_media.py                 everything
python make_media.py mountains trees only those groups
python make_media.py --preview DIR   also PNG copies, on a mid-grey, to look at
"""
import functools
import io
import math
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get("BS_ROOT", os.path.abspath(os.path.join(HERE, "..", "..")))
OUT = os.path.join(ROOT, "Media")
PREVIEW = None
S = 4  # how many times larger than its size in the notes below a picture is kept


# --- helpers -----------------------------------------------------------------------------------

def save(name, image):
    """A BLP. Colour under see-through pixels is spread from their neighbours, so edges don't pick up
    a dark fringe when the game scales the picture."""
    if isinstance(image, np.ndarray):
        image = Image.fromarray((np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    image = bleed(image)
    if name in SMOOTH:
        image.save(os.path.join(OUT, name + ".tga"))
    else:
        write_blp(image, os.path.join(OUT, name + ".blp"))
    if PREVIEW:
        back = Image.new("RGBA", image.size, (96, 104, 116, 255))
        back.alpha_composite(image)
        back.convert("RGB").save(os.path.join(PREVIEW, name + ".png"))


# Nothing but a slow fade: compressed, they'd show stripes on a large screen. Small, and kept whole.
SMOOTH = {"Veil", "Hush", "Horizon", "Glow", "Halo", "RingGlow", "Plate", "Gleam", "Mist", "Aurora"}


def write_blp(image, path):
    """BLP2 with DXT5 blocks and all its mip levels."""
    levels, plane = [], np.asarray(image, np.float32) / 255
    while True:
        h, w = plane.shape[:2]
        # (a block is 4 by 4: a smaller level is drawn into one)
        level = Image.fromarray((np.clip(plane, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
        if w % 4 or h % 4:
            level = Image.fromarray(np.pad(np.asarray(level), ((0, -h % 4), (0, -w % 4), (0, 0)), mode="edge"))
        dds = io.BytesIO()
        level.save(dds, "DDS", pixel_format="DXT5")
        levels.append(dds.getvalue()[128:])
        if w == 1 and h == 1:
            break
        fy, fx = 2 if h > 1 else 1, 2 if w > 1 else 1
        cells = plane.reshape(h // fy, fy, w // fx, fx, 4)
        weight = cells[..., 3:4] + 1e-3
        colour = (cells[..., :3] * weight).sum(axis=(1, 3)) / weight.sum(axis=(1, 3))
        plane = np.dstack([colour, cells[..., 3].mean(axis=(1, 3))])
    pack_blp(image.size, levels, path)


def pack_blp(size, levels, path):
    offsets, at = [], 148 + 1024
    for level in levels:
        offsets.append(at)
        at += len(level)
    assert len(levels) <= 16 and all(v & (v - 1) == 0 for v in size), path
    spare = [0] * (16 - len(levels))
    with open(path, "wb") as f:
        f.write(b"BLP2" + struct.pack("<IBBBB", 1, 2, 8, 7, 1) + struct.pack("<II", *size))
        f.write(struct.pack("<16I", *offsets, *spare) + struct.pack("<16I", *(len(level) for level in levels), *spare))
        f.write(bytes(1024) + b"".join(levels))


def blur(plane, radius):
    """A Gaussian blur of one plane of floats."""
    reach = int(radius * 3)
    kernel = np.exp(-(np.arange(-reach, reach + 1, dtype=np.float32) / radius) ** 2 / 2)
    kernel /= kernel.sum()
    for axis in (0, 1):
        plane = np.apply_along_axis(lambda line: np.convolve(np.pad(line, reach, mode="edge"), kernel, "valid"), axis, plane)
    return plane.astype(np.float32)


def bleed(image):
    whole = np.asarray(image, dtype=np.float32) / 255
    alpha = whole[..., 3:4]
    if alpha.min() >= 1 or alpha.max() <= 0:
        return image
    # what's spread is soft: it's worked out on a small copy
    by = max(1, min(min(image.size) // 32, 8))
    small = down(whole, by)
    total, weight = small[..., :3] * small[..., 3:4], small[..., 3:4]
    filled, known = total.copy(), weight.copy()
    for radius in (2, 5, 14):
        soft = blur(weight[..., 0], radius)[..., None]
        need = known < 0.02
        filled = np.where(need, np.dstack([blur(total[..., c], radius) for c in range(3)]), filled)
        known = np.where(need, soft, known)
    spread = np.where(known > 1e-4, filled / np.maximum(known, 1e-4), small[..., :3])
    spread = Image.fromarray((np.clip(spread, 0, 1) * 255).astype(np.uint8)).resize(image.size, Image.BILINEAR)
    out = np.where(alpha > 0.35, whole[..., :3], np.asarray(spread, np.float32) / 255)
    return Image.fromarray((np.dstack([np.clip(out, 0, 1), alpha]) * 255 + 0.5).astype(np.uint8), "RGBA")


def down(array, factor):
    """Scales a picture (premultiplied, so edges stay clean) down by a whole factor."""
    h, w = array.shape[0] // factor, array.shape[1] // factor
    rgb = array[..., :3] * array[..., 3:4]
    whole = np.dstack([rgb, array[..., 3]])[:h * factor, :w * factor]
    small = whole.reshape(h, factor, w, factor, 4).mean(axis=(1, 3))
    alpha = small[..., 3:4]
    return np.dstack([np.where(alpha > 1e-5, small[..., :3] / np.maximum(alpha, 1e-5), 0), alpha])


def value_noise(rng, h, w, cells_y, cells_x, wrap=False):
    grid = rng.random((cells_y + 1, cells_x + 1)).astype(np.float32)
    if wrap:
        grid[:, -1] = grid[:, 0]
    ys, xs = np.linspace(0, cells_y, h, endpoint=False), np.linspace(0, cells_x, w, endpoint=False)
    y0, x0 = ys.astype(int), xs.astype(int)
    fy, fx = (ys - y0)[:, None], (xs - x0)[None, :]
    fy, fx = fy * fy * fy * (fy * (fy * 6 - 15) + 10), fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    a, b = grid[y0][:, x0], grid[y0][:, x0 + 1]
    c, d = grid[y0 + 1][:, x0], grid[y0 + 1][:, x0 + 1]
    return ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy).astype(np.float32)


def fbm(rng, h, w, cy, cx, octaves=5, gain=0.5, ridged=False, wrap=False, finer=0):
    total, amp, norm = np.zeros((h, w), np.float32), 1.0, 0.0
    weight = np.ones((h, w), np.float32)
    for step in range(octaves + finer):
        if step == octaves:
            # (finer grain comes from dice of its own: the shapes stay as they are)
            rng = np.random.default_rng(int(cx) + octaves)
        n = value_noise(rng, h, w, max(1, int(cy)), max(1, int(cx)), wrap)
        if ridged:
            n = (1 - np.abs(2 * n - 1)) ** 2 * weight
            weight = np.clip(n * 1.6, 0, 1)
        total += n * amp
        norm += amp
        amp *= gain
        cy, cx = cy * 2, cx * 2
    return total / norm


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    t = np.asarray(t, np.float32)
    if t.ndim:
        t = t[..., None]
    return a + (b - a) * t


def rgb(text):
    return np.array([int(text[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


SUN = np.array([-0.62, 0.62, -0.48], np.float32)  # from the upper left, a little toward the viewer
SUN /= np.linalg.norm(SUN)


def light(height, sx, sz, size):
    """How much sun each spot of a height map takes: 0 in shade, 1 facing it. `size`: the rows and
    columns the two steepnesses were tuned at."""
    gz, gx = np.gradient(height)
    sx, sz = sx * height.shape[1] / size[1], sz * height.shape[0] / size[0]
    nx, nz, ny = -gx * sx, -gz * sz, np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.clip((nx * SUN[0] + ny * SUN[1] + nz * SUN[2]) / length, 0, 1), ny / length


def view(height, colours, h, base, lift, rise):
    """Looks across a height map (row 0 nearest) from low on the ground. `colours`: pictures over
    the same map, each (rows, columns, 3 or 4). Row z stands at base + lift * z / rows, and a
    height of 1 is `rise` pixels. Returns each picture as seen, with its alpha."""
    rows, w = height.shape
    top = np.full(w, h, np.int32)
    out = [np.zeros((h, w, 4), np.float32) for _ in colours]
    lines = np.arange(h)[:, None]
    for z in range(rows):
        y = (h - (base + lift * z / rows) - height[z] * rise).astype(np.int32)
        first, last = max(0, int(y.min())), int(top.max())
        seen = (lines[first:last] >= np.maximum(y, 0)) & (lines[first:last] < top)
        if seen.any():
            ys, xs = np.nonzero(seen)
            ys = ys + first
            for picture, colour in zip(out, colours):
                row = colour[z, xs]
                picture[ys, xs, :3] = row[:, :3]
                picture[ys, xs, 3] = row[:, 3] if row.shape[1] == 4 else 1
        top = np.minimum(top, np.maximum(y, 0))
    return out


# --- mountains ---------------------------------------------------------------------------------

def mountain(seed, side, depth):
    """One half of a range: the left (side -1) or the right (1), at one of three depths (0 far).
    Three pictures of the same rock: bare, snow on the peaks, snow all over."""
    keep = S // 2 if depth == 0 else S  # (the farthest stand in haze)
    k = keep * 2
    w, h = 512 * k, 128 * k
    rng = np.random.default_rng(seed)
    rows = 640
    # the noise is bent by other noise, so ridges wander as weathered ones do
    crest = fbm(rng, rows, w, 2, [6, 5, 3][depth], 7, 0.52, ridged=True, finer=2)
    bend = fbm(rng, rows, w, 3, 9, 3, 0.5)
    shift = ((bend - 0.5) * 90 * k / 3).astype(int)
    crest = np.take_along_axis(crest, (np.arange(w)[None, :] + shift) % w, 1)
    body = fbm(rng, rows, w, 2, 4, 4, 0.5)
    fine = fbm(rng, rows, w, 24, 60, 4, 0.6, finer=1)
    height = 0.86 * crest ** 0.92 + 0.30 * body + 0.05 * fine
    x = np.linspace(0, 1, w, dtype=np.float32)
    # high on the outside, a pass in the middle; the two halves overlap there
    inner = x if side < 0 else 1 - x
    slope = 1 - smooth([0.66, 0.52, 0.34][depth], [1.0, 0.94, 0.80][depth], inner)
    swell = 0.74 + 0.26 * np.cos((inner - [0.42, 0.30, 0.12][depth]) * 4.2)
    z = np.linspace(0, 1, rows, dtype=np.float32)[:, None]
    hump = smooth(0, 0.62, z) * (0.82 + 0.18 * z)
    height = height * hump * (slope * swell)[None, :]
    sun, flat = light(height, 330.0, 95.0, (300, 1536))
    grain = fbm(rng, rows, w, 40, 120, 3, 0.6, finer=2)
    strata = 0.5 + 0.5 * np.sin(height * 95 + grain * 7)

    lit, shade = [(rgb("a9b4c2"), rgb("5f7189")), (rgb("9c9d9a"), rgb("414e60")), (rgb("8b8578"), rgb("2b333d"))][depth]
    tone = np.clip(sun * 1.25 - 0.06 + (grain - 0.5) * 0.24 + (strata - 0.5) * 0.06, 0, 1)
    rock = mix(shade, lit, smooth(0.05, 0.95, tone))
    # grass creeps up the gentle low slopes
    green = smooth(0.42, 0.12, height) * smooth(0.25, 0.6, flat) * [0.18, 0.4, 0.62][depth]
    rock = rock * (1 - green[..., None]) + mix(rgb("26352c"), rgb("7d8a5a"), tone) * green[..., None]
    # the air between: farther and lower is paler
    haze = np.clip([0.34, 0.13, 0.02][depth] + smooth(0.34, 0.0, height) * [0.40, 0.26, 0.10][depth], 0, 1)
    rock = rock * (1 - haze[..., None]) + rgb("a3b2c4") * haze[..., None]

    snow_tone = np.clip(sun * 1.15 + 0.10 + (grain - 0.5) * 0.12, 0, 1)
    snow = mix([rgb("9fb4d2"), rgb("7f98bd"), rgb("6d86ad")][depth], rgb("f8fbff"), smooth(0.08, 0.82, snow_tone))
    snow = snow * (1 - haze[..., None] * 0.55) + rgb("c3d0e2") * haze[..., None] * 0.55
    ragged = (fine - 0.5) * 0.34 + (grain - 0.5) * 0.24
    hold = smooth(0.16, 0.44, flat + ragged * 0.5)
    caps = smooth(0.40, 0.56, height + ragged) * hold
    full = np.clip(smooth(0.04, 0.20, height + ragged * 0.6) * (0.35 + 0.65 * hold) + caps
                   + smooth(0.18, 0.05, height), 0, 1)

    base, lift, rise = [(0, 46, 84), (0, 34, 88), (0, 22, 92)][depth]
    pictures = view(height, [rock, np.dstack([snow, caps]), np.dstack([snow, full])], h, base * k, lift * k, rise * k)
    # no hard foot: the lowest part melts away behind the ground
    foot = smooth(0, 0.10, np.linspace(1, 0, h, dtype=np.float32))[:, None]
    # and the inner end thins out, where the other half takes over
    end = 1 - smooth(0.90, 1.0, inner)[None, :]
    done = []
    for picture in pictures:
        picture[..., 3] *= foot * end
        done.append(down(picture, k // keep))
    return done


def mountains(only=None):
    for depth, name in enumerate(("Far", "Mid", "Near")):
        if only is not None and depth != only:
            continue
        for side, letter, seed in ((-1, "L", 11 + depth * 7), (1, "R", 42 + depth * 5)):
            rock, caps, full = mountain(seed, side, depth)
            save(f"Peak{name}{letter}", rock)
            save(f"Peak{name}{letter}Caps", caps)
            save(f"Peak{name}{letter}Snow", full)


# --- the ground --------------------------------------------------------------------------------

def ground(name, seed, colours, hills=0.55, rough=0.10, cells=5, dunes=False, extra=None, base=0, lift=36, rise=30):
    k = S * 2
    w, h = 1024 * k, 64 * k
    rng = np.random.default_rng(seed)
    rows = 440
    roll = fbm(rng, rows, w, 2, cells, 3, 0.45)
    if dunes:
        # wind-shaped: long soft backs, sharp crests
        wave = fbm(rng, rows, w, 3, cells * 2, 2, 0.5)
        roll = 0.45 * roll + 0.55 * (1 - np.abs(2 * wave - 1)) ** 1.25
    fine = fbm(rng, rows, w, 26, 300, 3, 0.6, finer=1)
    height = roll * hills + fine * rough * 0.22
    z = np.linspace(0, 1, rows, dtype=np.float32)[:, None]
    height = height * smooth(0, 0.4, z) * (0.5 + 0.5 * z)
    sun, _ = light(height, 150.0, 60.0, (220, 3072))
    grain = fbm(rng, rows, w, 60, 420, 3, 0.65, finer=1)
    tone = np.clip(sun * 1.2 - 0.12 + (grain - 0.5) * rough * 4, 0, 1)
    dark, mid, bright, far = (rgb(c) for c in colours)
    colour = np.where(tone[..., None] < 0.5, mix(dark, mid, smooth(0, 0.5, tone)), mix(mid, bright, smooth(0.5, 1, tone)))
    colour = colour * (1 - (z ** 1.6 * 0.55)[..., None]) + far * (z ** 1.6 * 0.55)[..., None]
    if extra:
        colour = extra(rng, colour, height, z, w, rows)
    picture = view(height, [colour.astype(np.float32)], h, base * k, lift * k, rise * k)[0]
    save(name, down(picture, k // S))


def cracks(rng, colour, height, z, w, rows):
    lines = np.minimum(np.abs(fbm(rng, rows, w, 7, 70, 2, 0.4) - 0.5), np.abs(fbm(rng, rows, w, 9, 90, 2, 0.4) - 0.5))
    return colour * (1 - 0.45 * smooth(0.022, 0.004, lines))[..., None]


def lava(rng, colour, height, z, w, rows):
    lines = np.abs(fbm(rng, rows, w, 6, 40, 3, 0.5) - 0.5)
    hot, warm = smooth(0.012, 0.002, lines), smooth(0.05, 0.004, lines)
    colour = colour + rgb("7a2408") * (warm * 0.55)[..., None]
    return colour * (1 - hot[..., None]) + rgb("f0a24a") * hot[..., None]


def pools(rng, colour, height, z, w, rows):
    wet = smooth(0.46, 0.38, fbm(rng, rows, w, 5, 16, 3, 0.45))
    shine = mix(rgb("31443f"), rgb("93a79a"), np.broadcast_to(z, wet.shape) ** 0.8)
    return colour * (1 - wet[..., None]) + shine * wet[..., None]


def cobbles(rng, colour, height, z, w, rows):
    stones = value_noise(rng, rows, w, 46, 330)
    return colour * (0.84 + 0.3 * stones)[..., None]


def grounds():
    ground("GroundGrass", 3, ("22342a", "506744", "98a468", "93a596"))
    ground("GroundSnow", 5, ("7d95bb", "bccbe2", "f7fbff", "c2d0e4"), rough=0.05)
    ground("GroundSand", 7, ("8a6440", "c79c64", "f0d49b", "d9c3a0"), hills=0.75, rough=0.04, cells=4, dunes=True)
    ground("GroundMarsh", 9, ("1c2b23", "3f5138", "7c8655", "7f9185"), hills=0.22, rough=0.12, extra=pools)
    ground("GroundWaste", 13, ("35291f", "6e5740", "a98d68", "9b8a78"), hills=0.4, rough=0.12, extra=cracks)
    ground("GroundStone", 17, ("2a2c31", "5a5c61", "94928c", "8b8e95"), hills=0.12, rough=0.08, extra=cobbles)
    ground("GroundAsh", 19, ("15110f", "332824", "5e4c42", "5a4a46"), hills=0.5, rough=0.13, extra=lava)
    ground("GroundGloom", 23, ("161d1f", "333f38", "66705a", "6d7a7a"), hills=0.42, rough=0.13)


# --- trees and props: strokes on a canvas ------------------------------------------------------

class Canvas:
    """A picture drawn twice too large, in points from the bottom left: S pixels each when kept."""

    def __init__(self, w, h):
        self.w, self.h, self.k = w, h, S * 2
        self.image = Image.new("RGBA", (w * self.k, h * self.k), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.image)

    def at(self, x, y):
        return x * self.k, (self.h - y) * self.k

    def line(self, x0, y0, x1, y1, width, colour):
        a, b, r = self.at(x0, y0), self.at(x1, y1), width * self.k / 2
        fill = tint(colour)
        self.draw.line([a, b], fill=fill, width=max(1, round(r * 2)))
        if r > 1:
            for px, py in (a, b):
                self.draw.ellipse((px - r, py - r, px + r, py + r), fill=fill)

    def blob(self, x, y, rx, ry, colour, angle=0.0):
        points = []
        for i in range(14):
            t = i / 14 * 2 * math.pi
            px, py = rx * math.cos(t), ry * math.sin(t)
            points.append(self.at(x + px * math.cos(angle) - py * math.sin(angle),
                                  y + px * math.sin(angle) + py * math.cos(angle)))
        self.draw.polygon(points, fill=tint(colour))

    def shape(self, points, colour):
        self.draw.polygon([self.at(*p) for p in points], fill=tint(colour))

    def done(self):
        return down(np.asarray(self.image, np.float32) / 255, self.k // S)


def tint(colour):
    colour = [float(c) for c in colour]
    if len(colour) == 3:
        colour.append(1.0)
    return tuple(int(max(0, min(1, c)) * 255) for c in colour)


def branch(canvas, rng, x, y, angle, length, width, depth, dark, lit, bend=0.35, spread=0.6, tips=None):
    steps = 4
    for i in range(steps):
        angle += rng.normal(0, bend / steps)
        nx, ny = x + math.cos(angle) * length / steps, y + math.sin(angle) * length / steps
        now = width * (1 - i / steps * 0.35)
        canvas.line(x, y, nx, ny, now, dark)
        canvas.line(x - now * 0.22, y, nx - now * 0.22, ny, now * 0.36, lit)
        x, y = nx, ny
    if depth <= 0:
        if tips is not None:
            tips.append((x, y))
        return
    if tips is not None and depth <= 2:
        tips.append((x, y))
    for turn in ((-1, 1) if rng.random() < 0.75 else (-1, 0.2, 1)):
        branch(canvas, rng, x, y, angle + turn * spread * rng.uniform(0.6, 1.25), length * rng.uniform(0.62, 0.8),
               width * 0.62, depth - 1, dark, lit, bend, spread, tips)


def leafy(name, seed, dark, mid, bright, trunk_h=62, crown=(34, 26), leaves=2600):
    rng = np.random.default_rng(seed)
    c = Canvas(128, 128)
    tips = []
    branch(c, rng, 64, -2, math.pi / 2, trunk_h * 0.55, 8, 3, rgb("2c231c"), rgb("6d5843"), 0.22, 0.55, tips)
    centres = [(x, min(y, 112 - crown[1] * 0.45)) for x, y in tips]
    dark, mid, bright = rgb(dark), rgb(mid), rgb(bright)
    spots = []
    for _ in range(leaves):
        cx, cy = centres[rng.integers(len(centres))]
        r, t = math.sqrt(rng.random()), rng.random() * 2 * math.pi
        x, y = cx + math.cos(t) * r * crown[0] * 0.44, cy + math.sin(t) * r * crown[1] * 0.5 + 2
        # sun from the upper left: each clump is light there, dark below
        glow = 0.5 + 0.34 * (-math.cos(t) * r * 0.75 + math.sin(t) * r) + (y - 70) / 170 - (x - 64) / 330
        spots.append((glow + rng.normal(0, 0.10), x, y))
    spots.sort(key=lambda s: s[0] + rng.normal(0, 0.16))
    for glow, x, y in spots:
        glow = max(0.0, min(1.0, glow))
        colour = mix(dark, mid, glow * 2) if glow < 0.5 else mix(mid, bright, glow * 2 - 1)
        c.blob(x, y, rng.uniform(1.3, 2.5), rng.uniform(0.9, 1.6), colour, rng.uniform(0, math.pi))
    save(name, c.done())


def pine(name, seed, height=118, width=30, snow=False):
    """Tier on tier of drooping needles. `snow`: only the snow that lies on the same tree."""
    rng = np.random.default_rng(seed)
    c = Canvas(64, 128)
    if not snow:
        c.line(32, -2, 32, height * 0.9, 3.4, rgb("30271f"))
    dark, mid, bright = rgb("13251f"), rgb("2f4f3b"), rgb("7f9a62")
    tiers = 15
    for tier in range(tiers):
        t = tier / (tiers - 1)
        y = 13 + (height - 17) * t
        reach = width * (1 - t) ** 0.86 * rng.uniform(0.84, 1.08) + 1.8
        for _ in range(int(20 + 74 * (1 - t))):
            side = rng.uniform(-1, 1)
            x = 32 + side * reach
            droop = y - abs(side) ** 1.5 * reach * 0.42 + rng.normal(0, 1.0)
            size = 2.2 + 3.0 * (1 - t) * rng.uniform(0.6, 1.1)
            glow = max(0, min(1, 0.42 - side * 0.38 + rng.normal(0, 0.16)))
            pick = rng.random()
            angle = -0.62 * side + (math.pi if side < 0 else 0)
            tip = (x + math.cos(angle) * size, droop + math.sin(angle) * size * 0.8 * (1 if side >= 0 else -1) - 1.0)
            if not snow:
                colour = mix(dark, mid, glow * 2) if glow < 0.5 else mix(mid, bright, glow * 2 - 1)
                c.line(x, droop, tip[0], tip[1], 1.5, colour)
            elif pick < 0.62:
                c.line(x, droop + 0.9, tip[0], tip[1] + 0.9, 1.5, mix(rgb("93abcf"), rgb("fbfdff"), glow * 1.3))
    save(name, c.done())


def dead(name, seed):
    rng = np.random.default_rng(seed)
    c = Canvas(128, 128)
    branch(c, rng, 64, -3, math.pi / 2 + rng.normal(0, 0.12), 40, 9, 5, rgb("191a1e"), rgb("565a5e"), 0.75, 0.62)
    for side in (-1, 1):
        c.line(64, 2, 64 + side * 11, -3, 5, rgb("191a1e"))
    save(name, c.done())


def willow(name, seed):
    """A swamp tree: a swollen foot, a flat crown, moss hanging from it."""
    rng = np.random.default_rng(seed)
    c = Canvas(128, 128)
    c.shape([(50, -2), (59, 26), (60, 60), (68, 60), (69, 26), (80, -2)], rgb("221f1a"))
    c.shape([(52, -2), (60, 26), (61, 60), (63.5, 60), (62.5, 26), (60, -2)], rgb("5c5544"))
    tips = []
    for angle in (0.35, 0.9, 1.5, 2.2, 2.8):
        branch(c, rng, 64, 58, angle, 21, 4.2, 2, rgb("221f1a"), rgb("5c5544"), 0.3, 0.6, tips)
    spots = []
    for _ in range(1900):
        cx, cy = tips[rng.integers(len(tips))]
        r, t = math.sqrt(rng.random()), rng.random() * 2 * math.pi
        x, y = cx + math.cos(t) * r * 17, cy + math.sin(t) * r * 8 + 3
        spots.append((0.45 + 0.4 * math.sin(t) * r - (x - 64) / 260 + rng.normal(0, 0.1), x, y))
    for x, y in tips:
        for _ in range(7):
            sx, length = x + rng.uniform(-13, 13), rng.uniform(9, 30)
            c.line(sx, y, sx + rng.uniform(-1.5, 1.5), y - length, 1.0, mix(rgb("47553c"), rgb("85926a"), rng.random()))
    for glow, x, y in sorted(spots, key=lambda s: s[0]):
        glow = max(0.0, min(1.0, glow))
        colour = mix(rgb("1d2a20"), rgb("46583a"), glow * 2) if glow < 0.5 else mix(rgb("46583a"), rgb("8d9a62"), glow * 2 - 1)
        c.blob(x, y, rng.uniform(1.3, 2.4), rng.uniform(0.8, 1.4), colour, rng.uniform(-0.5, 0.5))
    save(name, c.done())


def cactus(name, seed):
    rng = np.random.default_rng(seed)
    c = Canvas(64, 128)

    def limb(points, width):
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            c.line(x0, y0, x1, y1, width, rgb("2b4433"))
        for off, colour in ((-0.28, "8fa36a"), (-0.06, "55734a"), (0.2, "3c5a3f")):
            for (x0, y0), (x1, y1) in zip(points, points[1:]):
                c.line(x0 + off * width, y0, x1 + off * width, y1, width * 0.16, rgb(colour))
    limb([(32, -3), (32, 88 + rng.uniform(-6, 6))], 13)
    limb([(32, 38), (16, 42), (14, 62)], 8)
    limb([(32, 50), (47, 54), (49, 78)], 8)
    save(name, c.done())


def graves():
    rng = np.random.default_rng(4)
    c = Canvas(256, 64)
    # a crooked iron fence behind
    for x in range(6, 254, 9):
        lean, top = rng.normal(0, 0.9), rng.uniform(25, 30)
        c.line(x, -2, x + lean, top, 1.3, rgb("22262b"))
        c.shape([(x + lean - 1.7, top), (x + lean, top + 5), (x + lean + 1.7, top)], rgb("22262b"))
    for y in (9, 22):
        c.line(2, y, 254, y + rng.normal(0, 1), 1.1, rgb("22262b"))
    for x, w, h, lean, kind in ((30, 15, 27, -2.5, 0), (66, 13, 21, 1.8, 1), (104, 17, 32, 1.0, 0), (150, 12, 19, -2.2, 0),
                                (188, 15, 29, 2.8, 1), (226, 14, 23, -1.2, 0)):
        dark, lit = rgb("2f353b"), rgb("7f8789")
        if kind == 0:
            arch = [(x - w / 2, -2)] + [(x + lean + math.cos(math.pi - t * math.pi / 10) * w / 2,
                                        h - w / 2 + math.sin(t * math.pi / 10) * w / 2) for t in range(11)] + [(x + w / 2, -2)]
            c.shape([(px + 1.8, py) for px, py in arch], dark)
            c.shape(arch, mix(dark, lit, 0.62))
            c.line(x - w * 0.26 + lean, h - w * 0.5, x + w * 0.24 + lean, h - w * 0.5, 1.1, dark)
            c.line(x - w * 0.2 + lean, h - w * 0.8, x + w * 0.2 + lean, h - w * 0.8, 1.1, dark)
        else:
            for off, colour in ((1.6, dark), (0, mix(dark, lit, 0.62))):
                c.line(x + off, -2, x + lean + off, h, 4.4, colour)
                c.line(x + lean * 0.7 - w * 0.46 + off, h * 0.68, x + lean * 0.7 + w * 0.46 + off, h * 0.68, 4.2, colour)
    save("Graves", c.done())


def reeds():
    rng = np.random.default_rng(8)
    c = Canvas(256, 64)
    for _ in range(170):
        x, h = rng.uniform(4, 252), rng.uniform(12, 40) * (0.55 + 0.45 * abs(math.sin(rng.uniform(0, 3))))
        lean = rng.normal(0, 5)
        colour = mix(rgb("26352a"), rgb("93995d"), rng.random() ** 1.3)
        c.line(x, -2, x + lean * 0.4, h * 0.6, 1.4, colour)
        c.line(x + lean * 0.4, h * 0.6, x + lean, h, 0.9, colour)
        if rng.random() < 0.16:
            c.line(x + lean * 0.8, h * 0.84, x + lean, h + 2, 2.9, rgb("5b4027"))
    save("Reeds", c.done())


def tufts():
    rng = np.random.default_rng(12)
    c = Canvas(256, 32)
    for _ in range(620):
        x, h = rng.uniform(2, 254), rng.uniform(4, 15)
        lean = rng.normal(0, 3.4)
        c.line(x, -2, x + lean, h, 1.0, mix(rgb("2c4526"), rgb("a9b768"), rng.random() ** 1.4))
    for _ in range(26):
        c.blob(rng.uniform(6, 250), rng.uniform(7, 14), 1.1, 1.1, rgb(["f2e9c8", "e6c66a", "c9b6df"][rng.integers(3)]))
    picture = c.done()
    if not isinstance(picture, Image.Image):
        picture = Image.fromarray((np.clip(picture, 0, 1) * 255).astype(np.uint8), "RGBA")
    # the blades' feet melt into the ground
    pixels = np.asarray(picture, np.float32) / 255
    rows = np.linspace(1, 0, pixels.shape[0])[:, None]
    pixels = pixels.copy()
    pixels[..., 3] *= smooth(0.0, 0.22, rows)
    save("Tufts", pixels)


def trees():
    leafy("Oak", 3, "1b2f22", "476a34", "aebc62")
    leafy("OakTwo", 15, "20331f", "577537", "c3c56a", trunk_h=70, crown=(30, 24), leaves=2300)
    pine("Pine", 5)
    pine("PineSnow", 5, snow=True)
    pine("PineTwo", 9, height=104, width=26)
    pine("PineTwoSnow", 9, height=104, width=26, snow=True)
    dead("Dead", 21)
    dead("DeadTwo", 34)
    willow("Willow", 2)
    cactus("Cactus", 6)
    graves()
    reeds()
    tufts()


# --- mesas, city, volcano, cave ----------------------------------------------------------------

def mesa(name, seed, side):
    k = S * 2
    w, h = 512 * k, 128 * k
    rng = np.random.default_rng(seed)
    rows = 480
    x = np.linspace(0, 1, w, dtype=np.float32)
    inner = x if side < 0 else 1 - x
    body = fbm(rng, rows, w, 2, 5, 3, 0.5)
    steps = smooth(0.44, 0.50, body) * 0.55 + smooth(0.58, 0.63, body) * 0.30 + body * 0.14
    fine = fbm(rng, rows, w, 20, 120, 3, 0.6, finer=2)
    z = np.linspace(0, 1, rows, dtype=np.float32)[:, None]
    height = (steps + fine * 0.035) * smooth(0, 0.42, z) * (1 - smooth(0.5, 0.86, inner))[None, :]
    sun, _ = light(height, 130.0, 80.0, (200, 1536))
    bands = 0.5 + 0.5 * np.sin(height * 60 + fine * 5)
    tone = np.clip(sun * 1.1 + (fine - 0.5) * 0.25, 0, 1)
    colour = mix(rgb("6b3f35"), rgb("dba273"), smooth(0.05, 0.9, tone)) * (0.9 + 0.16 * bands[..., None])
    haze = (0.22 + 0.42 * smooth(0.35, 0.0, height))[..., None]
    colour = colour * (1 - haze) + rgb("dcc3a4") * haze
    picture = view(height, [colour], h, 0, 34 * k, 88 * k)[0]
    picture[..., 3] *= smooth(0, 0.08, np.linspace(1, 0, h, dtype=np.float32))[:, None] * (1 - smooth(0.9, 1, inner))[None, :]
    save(name, down(picture, k // S))


def city(name, lights_name, seed, side):
    rng = np.random.default_rng(seed)
    c, lamps = Canvas(256, 128), Canvas(256, 128)

    def tower(x, w, h, roof, far):
        dark, lit = (rgb("4b5666"), rgb("8d95a0")) if far else (rgb("2f3743"), rgb("807d7b"))
        c.shape([(x - w / 2, -2), (x - w / 2, h), (x + w / 2, h), (x + w / 2, -2)], dark)
        for i in range(8):
            t = i / 8
            c.shape([(x - w / 2 + w * 0.62 * t, -2), (x - w / 2 + w * 0.62 * t, h),
                     (x - w / 2 + w * 0.62 * (t + 0.14), h), (x - w / 2 + w * 0.62 * (t + 0.14), -2)],
                    mix(lit, dark, t))
        for _ in range(int(w * h / 46)):
            bx, by = x + rng.uniform(-w / 2, w / 2 - 3), rng.uniform(0, h - 2)
            c.line(bx, by, bx + rng.uniform(1.5, 3.4), by, 0.6, (0, 0, 0, 0.13))
        if roof > 0:
            c.shape([(x - w * 0.66, h - 1), (x, h + roof), (x + w * 0.66, h - 1)], rgb("2b4259") if not far else rgb("51677f"))
            c.shape([(x - w * 0.66, h - 1), (x, h + roof), (x - w * 0.06, h - 1)], rgb("5f7f9a") if not far else rgb("86a0b5"))
        else:
            for i in range(int(w // 5)):
                px = x - w / 2 + 1 + i * 5
                c.shape([(px, h - 1), (px, h + 3.4), (px + 3, h + 3.4), (px + 3, h - 1)], mix(dark, lit, 0.6 - i * 5 / w * 0.5))
        for _ in range(int(h / 17)):
            wx, wy = x + rng.uniform(-w * 0.3, w * 0.3), rng.uniform(10, h - 6)
            c.shape([(wx - 0.9, wy), (wx - 0.9, wy + 3.4), (wx + 0.9, wy + 3.4), (wx + 0.9, wy)], rgb("1c212a"))
            if rng.random() < 0.8:
                lamps.blob(wx, wy + 1.7, 3.4, 4.2, (1.0, 0.66, 0.28, 0.16))
                lamps.shape([(wx - 0.9, wy), (wx - 0.9, wy + 3.4), (wx + 0.9, wy + 3.4), (wx + 0.9, wy)], rgb("ffd890"))
    order = [(20, 26, 66, 0), (62, 16, 88, 26), (96, 22, 52, 0), (124, 13, 70, 21), (150, 24, 42, 0), (182, 12, 54, 17), (212, 24, 30, 0)]
    for x, w, h, roof in order:
        tower((x if side < 0 else 256 - x) + rng.uniform(-6, 6), w * 0.8, h * 0.9 + rng.uniform(4, 16), roof * 0.9, True)
    for x, w, h, roof in order:
        tower(x if side < 0 else 256 - x, w, h * 0.78, roof, False)
    wall = [(-2, -2), (-2, 26), (258, 26), (258, -2)]
    c.shape(wall, rgb("4a4f58"))
    for x in range(0, 256, 8):
        c.shape([(x, 25), (x, 29.5), (x + 4.6, 29.5), (x + 4.6, 25)], rgb("5a5f68"))
    across = np.linspace(0, 1, 256 * S, dtype=np.float32)
    fade = 1 - smooth(0.80, 1.0, across if side < 0 else across[::-1])
    for canvas, title in ((c, name), (lamps, lights_name)):
        picture = canvas.done()
        picture[..., 3] *= fade[None, :]
        save(title, picture)


def volcano():
    k = S * 2
    w, h = 512 * k, 128 * k
    rng = np.random.default_rng(5)
    rows = 560
    x, z = np.linspace(-1, 1, w, dtype=np.float32)[None, :], np.linspace(-1, 1, rows, dtype=np.float32)[:, None]
    r = np.sqrt(x * x + (z * 0.62) ** 2)
    gullies = fbm(rng, rows, w, 3, 20, 4, 0.42, ridged=True, finer=2)
    cone = np.clip(1.06 - r * 1.28, 0, 1) ** 1.35
    height = np.minimum(cone, 0.80 - 0.4 * np.clip(0.18 - r, 0, 1)) + (gullies - 0.3) * 0.085 * smooth(0, 0.3, cone)
    height = np.clip(height, 0, 1) * smooth(-1, -0.86, z)
    sun, _ = light(height, 230.0, 100.0, (240, 1536))
    grain = fbm(rng, rows, w, 40, 140, 3, 0.6, finer=2)
    colour = mix(rgb("1c1a1f"), rgb("77625a"), smooth(0.05, 0.9, np.clip(sun * 1.1 + (grain - 0.5) * 0.3, 0, 1)))
    haze = (0.08 + 0.34 * smooth(0.3, 0.0, height))[..., None]
    colour = colour * (1 - haze) + rgb("6b5350") * haze
    flow = np.abs(x + 0.10 * np.sin(z * 5 + 1) + (fbm(rng, rows, w, 6, 14, 3, 0.5) - 0.5) * 0.36)
    streams = np.maximum(smooth(0.030, 0.006, flow), smooth(0.020, 0.004, np.abs(flow - 0.17)) * 0.8)
    hot = streams * smooth(0.10, 0.42, height) + smooth(0.115, 0.075, r)
    glow = mix(rgb("c4401a"), rgb("ffd07a"), np.clip(hot, 0, 1) ** 2)
    rock, molten = view(height, [colour, np.dstack([glow, np.clip(hot, 0, 1)])], h, 0, 26 * k, 112 * k)
    foot = smooth(0, 0.08, np.linspace(1, 0, h, dtype=np.float32))[:, None]
    ends = (smooth(0, 0.10, np.linspace(0, 1, w, dtype=np.float32)) * smooth(1, 0.90, np.linspace(0, 1, w, dtype=np.float32)))[None, :]
    rock[..., 3] *= foot * ends
    molten[..., 3] *= foot * ends
    rock, molten = down(rock, k // S), down(molten, k // S)
    save("Volcano", rock)
    # the lava glows into the rock around it
    soft = blur(molten[..., 3], 4 * S)
    molten[..., :3] = np.where(molten[..., 3:4] > 0.25, molten[..., :3], rgb("e0561f"))
    molten[..., 3] = np.clip(molten[..., 3] + soft * 0.8, 0, 1)
    save("VolcanoLava", molten)


def cave():
    """The roof with its stalactites, and the floor's stalagmites: shaded stone, wet edges."""
    for name, seed, flip, big in (("CaveRoof", 6, True, 1.0), ("CaveFloor", 16, False, 0.62)):
        k = S * 2
        w, h = 1024 * k, 64 * k
        rng = np.random.default_rng(seed)
        x = np.arange(w, dtype=np.float32) / k
        edge = 10 * big + fbm(rng, 1, w, 1, 22, 4, 0.5)[0] * 16 * big
        shade = np.zeros(w, np.float32)
        for _ in range(int(92 * (0.7 if big < 1 else 1))):
            cx, half = rng.uniform(0, 1024), rng.uniform(4, 15)
            length = rng.uniform(8, 47) * big * (0.5 + 0.5 * min(1, abs(cx - 512) / 300))
            t = np.clip(1 - np.abs(x - cx) / half, 0, 1)
            spike = t ** 1.9 * length + 9 * big * (t > 0)
            shade = np.where(spike > edge, (x - cx) / half, shade)
            edge = np.maximum(edge, spike)
        y = (np.arange(h, dtype=np.float32) / k)[:, None]
        inside = np.clip((edge[None, :] - y) * k, 0, 1)
        near = np.clip((edge[None, :] - y) / 26, 0, 1)
        grain = fbm(rng, h, w, 14, 210, 4, 0.6, finer=1)
        tone = np.clip(0.46 - shade[None, :] * 0.40 + (grain - 0.5) * 0.7, 0, 1) * (1 - near * 0.72)
        colour = mix(rgb("12141b"), rgb("8b8a94"), tone)
        rim = smooth(0.09, 0.0, near) * (shade[None, :] < 0.2)
        colour = colour + rgb("93b7c6") * (rim * 0.30)[..., None]
        picture = np.dstack([colour, inside]).astype(np.float32)
        if not flip:
            picture = picture[::-1]
        save(name, down(picture.copy(), k // S))
    rng = np.random.default_rng(3)
    c = Canvas(128, 64)
    for x, h, r in ((22, 20, 13), (43, 31, 17), (66, 14, 9), (90, 26, 15), (109, 15, 10)):
        c.line(x, -2, x + rng.normal(0, 1.5), h, 3.2, rgb("9fb7b6"))
        cap = [(x + math.cos(math.pi - t * math.pi / 12) * r, h - 1 + math.sin(t * math.pi / 12) * r * 0.72) for t in range(13)]
        c.shape(cap, rgb("2f7f8c"))
        c.shape([(px * 0.72 + x * 0.28 - r * 0.12, py * 0.86 + h * 0.14 + 0.6) for px, py in cap], rgb("5cc4c4"))
        for _ in range(5):
            c.blob(x + rng.uniform(-r * 0.6, r * 0.6), h + rng.uniform(1.5, r * 0.45), 1.0, 0.8, rgb("d9fff4"))
    save("Mushrooms", c.done())


def lands():
    mesa("MesaL", 8, -1)
    mesa("MesaR", 21, 1)
    city("CityL", "CityLightsL", 4, -1)
    city("CityR", "CityLightsR", 9, 1)
    volcano()
    cave()


# --- sky, water, weather -----------------------------------------------------------------------

def radial(size, func):
    axis = (np.arange(size, dtype=np.float32) + 0.5) / size * 2 - 1
    r = np.sqrt(axis[None, :] ** 2 + axis[:, None] ** 2)
    return func(r)


def white(alpha):
    alpha = np.clip(alpha, 0, 1).astype(np.float32)
    return np.dstack([np.ones(alpha.shape + (3,), np.float32), alpha])


def sky():
    line = np.linspace(1, 0, 128, dtype=np.float32)[:, None]
    save("Horizon", white(np.broadcast_to((1 - line) ** 1.7, (128, 8))[::1]))
    save("Glow", white(radial(256, lambda r: np.clip(1 - r, 0, 1) ** 2.3)))
    save("Sun", white(radial(512, lambda r: smooth(0.455, 0.435, r) + np.clip(1 - r, 0, 1) ** 2.6 * 0.55)))
    # the moon: seas on it, and a soft dark side
    rng = np.random.default_rng(9)
    seas = fbm(rng, 1024, 1024, 5, 5, 4, 0.5, finer=2)
    axis = (np.arange(1024, dtype=np.float32) + 0.5) / 512 - 1
    xx, yy = np.meshgrid(axis, axis)
    r = np.sqrt(xx ** 2 + yy ** 2)
    face = 0.98 - smooth(0.40, 0.70, seas) * 0.26
    face *= 1 - 0.40 * smooth(-0.1, 0.62, xx * 0.75 + yy * 0.65)
    disc = smooth(0.612, 0.602, r)
    moon = np.dstack([face * 0.97, face * 0.985, np.clip(face * 1.05, 0, 1),
                      np.clip(disc + np.clip(1 - r, 0, 1) ** 2.4 * 0.34 * (1 - disc), 0, 1)])
    save("Moon", down(moon.astype(np.float32), 2))
    # stars: a few bright, most faint
    k = S * 2
    field = np.zeros((128 * k, 512 * k), np.float32)
    ys, xs = np.mgrid[-20:21, -20:21].astype(np.float32) / 3.2
    for _ in range(230):
        x, y = rng.integers(24, 512 * k - 24), int(rng.random() ** 1.3 * (112 * k - 48)) + 24
        power, size = rng.random() ** 3 * 0.9 + 0.14, rng.uniform(0.6, 1.35)
        field[y - 20:y + 21, x - 20:x + 21] += power * np.exp(-(xs ** 2 + ys ** 2) / size ** 2)
    save("Stars", down(white(field), k // S))
    # light falling in slanted shafts, for sun and for water
    for name, seed, slant in (("Rays", 2, 0.9), ("Shafts", 7, 0.42)):
        rng = np.random.default_rng(seed)
        w, h = 512, 128
        row = fbm(rng, 1, w * 2, 1, 34, 3, 0.55)[0]
        yy, xx = np.mgrid[0:h, 0:w]
        sample = np.clip((xx + yy * slant + 60).astype(int), 0, w * 2 - 1)
        beams = smooth(0.50, 0.84, row[sample])
        edge = smooth(0, 0.18, xx / w) * smooth(1, 0.82, xx / w)
        save(name, white(beams * (1 - yy / h) ** 1.1 * edge))
    # clouds: billows, lit from above
    for name, seed in (("Cloud", 3), ("CloudTwo", 14)):
        rng = np.random.default_rng(seed)
        h, w = 512, 2048
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        puffs = fbm(rng, h, w, 3, 8, 5, 0.42, finer=2)
        form = 1 - ((xx / w - 0.5) / 0.47) ** 2 - ((yy / h - 0.60) / np.where(yy / h < 0.60, 0.52, 0.30)) ** 2
        body = smooth(0.05, 0.75, form * 0.7 + (puffs - 0.45) * 1.25)
        lit = np.clip(1.08 - (yy / h) * 0.46 + (puffs - np.roll(puffs, 36, 0)) * 0.9, 0.62, 1)
        save(name, down(np.dstack([lit, lit, np.clip(lit * 1.02, 0, 1), body * 0.9]).astype(np.float32), 2))
    # mist, joining end to end
    rng = np.random.default_rng(6)
    mist = fbm(rng, 64, 512, 2, 5, 5, 0.5, wrap=True)
    yy = np.linspace(0, 1, 64, dtype=np.float32)[:, None]
    save("Mist", white(smooth(0.30, 0.78, mist) * np.clip(np.sin(yy * math.pi), 0, 1) ** 0.9))
    # northern lights
    rng = np.random.default_rng(31)
    w, h = 512, 128
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    path = 78 + 20 * np.sin(xx / w * 6.0) + 9 * np.sin(xx / w * 15 + 1)
    curtain = np.where(yy < path, np.exp(-(path - yy) / 34), np.exp(-(yy - path) / 3.4))
    folds = 0.45 + 0.75 * fbm(rng, 1, w, 1, 60, 3, 0.55)[0][None, :]
    save("Aurora", white(curtain * folds * smooth(0, 0.16, xx / w) * smooth(1, 0.84, xx / w)))


def water():
    # the surface seen from the side, joining end to end: a bright lip over see-through water
    w, h, k = 512 * S, 32 * S, 2
    x = np.arange(w * k, dtype=np.float32) / (w * k) * 2 * math.pi
    y = (np.arange(h * k, dtype=np.float32) / k / S)[:, None]
    crest = 11 + 3.2 * np.sin(x * 3) + 1.9 * np.sin(x * 7 + 1.3) + 1.0 * np.sin(x * 15 + 0.4)
    depth = y - crest[None, :]
    inside = smooth(-0.2, 0.2, depth)
    lip = np.exp(-np.clip(depth, 0, None) / 1.5) * inside
    under = np.exp(-np.clip(depth, 0, None) / 7.0) * inside
    colour = mix(rgb("2f6f86"), rgb("bfe6ea"), np.clip(under * 0.45 + lip, 0, 1))
    alpha = np.clip(inside * 0.62 + lip * 0.5, 0, 1)
    # the crest and all the water under it in one picture: a join would show
    top = down(np.dstack([colour, alpha]).astype(np.float32), k)
    deep = np.zeros((h * 8, w, 4), np.float32)
    deep[:h] = top
    deep[h:] = top[-1].mean(axis=0)
    fall = smooth(h, h * 8, np.arange(h * 8, dtype=np.float32))[:, None]
    deep[..., :3] *= (1 - 0.28 * fall)[..., None]
    save("Wave", deep)
    save("WaveBack", down(np.dstack([colour, alpha * (1 - np.broadcast_to(smooth(13, 25, y), inside.shape))]).astype(np.float32), k))
    c = Canvas(32, 32)
    c.blob(16, 16, 12, 12, (0.82, 0.95, 1, 0.20))
    d = ImageDraw.Draw(c.image)
    k = c.k
    d.ellipse((4 * k, 4 * k, 28 * k, 28 * k), outline=(225, 246, 255, 190), width=round(1.4 * k))
    d.ellipse((10 * k, 8 * k, 15 * k, 13 * k), fill=(255, 255, 255, 230))
    save("Bubble", c.done())
    c = Canvas(64, 32)
    for off, colour in ((-1.4, "31505a"), (0.4, "86a9a8")):
        body = [(8 + t / 20 * 40, 16 + off + math.sin(t / 20 * math.pi) ** 0.8 * 7.4) for t in range(21)]
        body += [(8 + t / 20 * 40, 16 + off - math.sin(t / 20 * math.pi) ** 0.8 * 6.4) for t in range(20, -1, -1)]
        c.shape(body, rgb(colour))
        c.shape([(45, 16 + off), (58, 24 + off), (54, 16 + off), (58, 8 + off)], rgb(colour))
    c.blob(15, 18, 1.4, 1.4, rgb("10191d"))
    save("Fish", c.done())
    rng = np.random.default_rng(2)
    c = Canvas(64, 128)
    for blade in range(9):
        x, h = 8 + blade * 6 + rng.uniform(-2, 2), rng.uniform(58, 118)
        colour = mix(rgb("16382f"), rgb("5f8f5a"), rng.random())
        for i in range(24):
            y0, y1 = h * i / 24, h * (i + 1) / 24
            c.line(x + math.sin(y0 / 13 + blade) * 3.4, y0 - 2, x + math.sin(y1 / 13 + blade) * 3.4, y1 - 2, 4.2 * (1 - i / 27), colour)
    save("Kelp", c.done())


def weather():
    save("Flake", white(radial(32, lambda r: smooth(0.92, 0.12, r) * 0.95)))
    c = Canvas(32, 32)
    c.shape([(5, 9), (9, 19), (17, 25), (27, 27), (25, 17), (19, 9), (11, 6)], rgb("c9b061"))
    c.shape([(5, 9), (9, 19), (17, 25), (27, 27)], rgb("e8d38c"))
    c.line(3, 6, 26, 26, 1.0, rgb("84682f"))
    save("Leaf", c.done())
    x = np.linspace(0, 1, 128, dtype=np.float32)[None, :]
    y = np.linspace(-1, 1, 16, dtype=np.float32)[:, None]
    save("Streak", white(np.clip(np.sin(x * math.pi), 0, 1) ** 2 * np.exp(-(y * 2.4) ** 2) * 0.9))
    # a bat, wings up and wings down
    for name, lift in (("Bat", 7), ("BatTwo", -5)):
        c = Canvas(64, 32)
        for side in (-1, 1):
            wing = [(32, 17), (32 + side * 10, 17 + lift * 0.9), (32 + side * 27, 16 + lift), (32 + side * 23, 11 + lift * 0.5),
                    (32 + side * 17, 13 + lift * 0.4), (32 + side * 12, 9 + lift * 0.2), (32 + side * 7, 12), (32, 11)]
            c.shape(wing, rgb("17161d"))
            c.shape([(32 + side * 1, 19), (32 + side * 3.2, 23), (32 + side * 4, 18)], rgb("17161d"))
        c.blob(32, 15, 3.6, 5.2, rgb("17161d"))
        save(name, c.done())
    c = Canvas(64, 32)
    for side in (-1, 1):
        for i in range(12):
            t0, t1 = i / 12, (i + 1) / 12
            c.line(32 + side * t0 * 22, 13 + math.sin(t0 * 2.5) * 8, 32 + side * t1 * 22, 13 + math.sin(t1 * 2.5) * 8,
                   2.8 * (1 - t0 * 0.75), rgb("2a3038"))
    save("Bird", c.done())


# --- the card's and the button's own parts -----------------------------------------------------

def frame():
    # what the scene shows through: full in the middle, melting into the world all around it
    w, h = 1024, 128
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = (xx + 0.5) / w, (yy + 0.5) / h
    rng = np.random.default_rng(77)
    wisps = (fbm(rng, h, w, 3, 14, 4, 0.5) - 0.5)
    sides = smooth(0.0, 0.27, np.minimum(x, 1 - x) + wisps * 0.09)
    roof = smooth(0.0, 0.42, y + wisps * 0.20)
    floor = smooth(0.0, 0.17, 1 - y + wisps * 0.07)
    alpha = sides * roof * floor
    alpha[0, :] = alpha[-1, :] = 0
    alpha[:, 0] = alpha[:, -1] = 0
    save("Veil", white(alpha))
    # a quiet dark behind the words
    r = np.sqrt(((x - 0.5) / 0.5) ** 2 + ((y - 0.5) / 0.5) ** 2)
    save("Hush", np.dstack([np.zeros((h, w, 3), np.float32), np.clip(1 - r, 0, 1) ** 1.35]))
    # a hairline that thins out to both ends, with a small bead in the middle
    w, h = 2048, 64
    x = np.abs(np.linspace(-1, 1, w, dtype=np.float32))[None, :]
    y = np.linspace(-8, 8, h, dtype=np.float32)[:, None]
    line = np.exp(-(y / 0.75) ** 2) * (1 - x) ** 1.2 * smooth(0.018, 0.045, x)
    bead = smooth(3.4, 2.4, np.abs(y) + np.abs(np.linspace(-1, 1, w, dtype=np.float32))[None, :] * 256)
    save("Rule", white(np.maximum(line, bead)))
    # a passing gleam
    x = np.linspace(-1, 1, 128, dtype=np.float32)[None, :]
    y = np.linspace(-1, 1, 64, dtype=np.float32)[:, None]
    save("Gleam", white(np.exp(-((x + y * 0.28) / 0.22) ** 2) * (1 - y * y) ** 0.8))
    # a plate that fades out at both ends, for an item's line
    w, h = 256, 64
    x = np.linspace(0, 1, w, dtype=np.float32)[None, :]
    y = np.linspace(-1, 1, h, dtype=np.float32)[:, None]
    save("Plate", white(np.broadcast_to(smooth(0, 0.10, x) * smooth(1, 0.42, x), (h, w)) * smooth(1.0, 0.72, np.abs(y))))
    # the thin edge around an item's icon, and its soft halo
    size = 256 * 4
    axis = np.abs((np.arange(size, dtype=np.float32) + 0.5) / size * 2 - 1)
    box = np.maximum(axis[None, :], axis[:, None])
    corner = np.hypot(np.clip(axis[None, :] - 0.80, 0, None), np.clip(axis[:, None] - 0.80, 0, None))
    edge = np.where(corner > 0, 0.80 + corner, box)
    save("IconEdge", down(white(smooth(1.0, 0.985, edge) * smooth(0.865, 0.88, edge)), 4))
    save("IconShape", down(white(smooth(0.93, 0.915, edge)), 4))
    save("Halo", white(radial(128, lambda r: np.clip(1 - np.abs(r - 0.50) / 0.50, 0, 1) ** 2.2)))


def button():
    """The minimap button: a slim, dark bronze ring around a round window."""
    size, k = 512, 2
    n = size * k
    axis = (np.arange(n, dtype=np.float32) + 0.5) / n * 2 - 1
    xx, yy = np.meshgrid(axis, axis)
    r = np.hypot(xx, yy)
    save("Round", down(white(smooth(0.80, 0.792, r)), k))
    # the ring is a torus: light from the upper left
    outer, inner = 0.955, 0.775
    across = np.clip((r - (outer + inner) / 2) / ((outer - inner) / 2), -1, 1)
    nx, ny = xx / np.maximum(r, 1e-4) * across, yy / np.maximum(r, 1e-4) * across
    up = np.sqrt(np.clip(1 - across ** 2, 0, 1))
    tone = np.clip(-nx * 0.52 - ny * 0.62 + up * 0.52, 0, 1)
    rng = np.random.default_rng(1)
    tone = np.clip(tone + (fbm(rng, n, n, 30, 30, 3, 0.6, finer=1) - 0.5) * 0.16, 0, 1)
    metal = np.where(tone[..., None] < 0.55, mix(rgb("241a12"), rgb("8a6a3e"), smooth(0, 0.55, tone)),
                     mix(rgb("8a6a3e"), rgb("f3dda3"), smooth(0.55, 1.0, tone)))
    ring = smooth(outer, outer - 0.012, r) * smooth(inner, inner + 0.012, r)
    well = smooth(0.62, 0.79, r) * smooth(inner + 0.02, inner, r) * 0.62
    shadow = np.clip(1 - np.abs(r - outer) / 0.045, 0, 1) * 0.55 * (r > outer)
    alpha = np.maximum(np.maximum(ring, well), shadow)
    colour = metal * ring[..., None]
    save("Ring", down(np.dstack([colour / np.maximum(alpha, 1e-4)[..., None] * (ring > 0)[..., None], alpha]).astype(np.float32), k))
    save("RingGlow", white(radial(256, lambda q: np.clip(1 - np.abs(q - 0.62) / 0.36, 0, 1) ** 2)))


def layer(canvas, name, x, y, w, h, shade=(1, 1, 1), alpha=1.0, flip=False, mask=None):
    """Puts one of Media/'s pictures on a canvas, centred on x, standing on y (from the bottom)."""
    image = Image.open(os.path.join(OUT, name + ".blp")).convert("RGBA").resize((round(w), round(h)), Image.LANCZOS)
    if flip:
        image = image.transpose(Image.FLIP_LEFT_RIGHT)
    a = np.asarray(image, np.float32) / 255
    a = np.dstack([a[..., :3] * np.array(shade, np.float32), a[..., 3] * alpha])
    x0, y0 = round(x - w / 2), round(canvas.shape[0] - y - h)
    ih, iw = canvas.shape[:2]
    cx0, cy0, cx1, cy1 = max(0, x0), max(0, y0), min(iw, x0 + a.shape[1]), min(ih, y0 + a.shape[0])
    if cx0 >= cx1 or cy0 >= cy1:
        return
    part = a[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0]
    pa = part[..., 3:4] * (mask[cy0:cy1, cx0:cx1, None] if mask is not None else 1)
    spot = canvas[cy0:cy1, cx0:cx1]
    out_a = pa + spot[..., 3:4] * (1 - pa)
    spot[..., :3] = np.where(out_a > 0, (part[..., :3] * pa + spot[..., :3] * spot[..., 3:4] * (1 - pa)) / np.maximum(out_a, 1e-5), 0)
    spot[..., 3:4] = out_a


def pane():
    """A plain window with slightly round corners, for the popup and the settings."""
    h, w = 256, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r = 10.0
    dx = np.maximum(np.abs(xx - (w - 1) / 2) - ((w - 1) / 2 - r), 0)
    dy = np.maximum(np.abs(yy - (h - 1) / 2) - ((h - 1) / 2 - r), 0)
    save("Pane", white(np.clip(r + 0.5 - np.hypot(dx, dy), 0, 1)))


def icon():
    """The addon's icon: half of it winter, half of it summer, one mountain between them."""
    n = 512
    r = radial(n, lambda q: q)
    inside = smooth(0.80, 0.795, r)
    c = np.zeros((n, n, 4), np.float32)
    yy = np.linspace(0, 1, n, dtype=np.float32)[:, None]
    xx = np.linspace(0, 1, n, dtype=np.float32)[None, :]
    day = mix(rgb("5f93b8"), rgb("f2d9a4"), np.broadcast_to(smooth(0.1, 0.72, yy), (n, n)))
    cold = mix(rgb("1f3158"), rgb("9db9dc"), np.broadcast_to(smooth(0.1, 0.78, yy), (n, n)))
    side = np.broadcast_to(smooth(0.40, 0.62, xx), (n, n))
    c[..., :3] = cold * (1 - side[..., None]) + day * side[..., None]
    c[..., 3] = inside
    layer(c, "Sun", 372, 300, 190, 190, (1, 0.9, 0.66), 0.95, mask=inside)
    layer(c, "Stars", 150, 270, 520, 220, (1, 1, 1), 0.9, mask=inside * (1 - side))
    layer(c, "PeakFarL", 170, 150, 720, 250, mask=inside)
    layer(c, "PeakFarR", 350, 150, 720, 250, mask=inside)
    layer(c, "PeakFarLSnow", 170, 150, 720, 250, mask=inside * (1 - side))
    layer(c, "PeakFarRSnow", 350, 150, 720, 250, mask=inside * (1 - side))
    layer(c, "PeakMidL", 150, 92, 760, 300, mask=inside)
    layer(c, "PeakMidLSnow", 150, 92, 760, 300, mask=inside * (1 - side))
    layer(c, "GroundGrass", 330, 40, 1500, 130, mask=inside * side)
    layer(c, "GroundSnow", 330, 40, 1500, 130, mask=inside * (1 - side))
    for x, y, w in ((116, 78, 92), (176, 60, 116)):
        layer(c, "Pine", x, y, w, w * 2, (0.86, 0.94, 1.05), mask=inside)
        layer(c, "PineSnow", x, y, w, w * 2, mask=inside)
    layer(c, "Oak", 344, 66, 196, 196, mask=inside)
    layer(c, "OakTwo", 420, 74, 150, 150, mask=inside)
    layer(c, "Ring", 256, 0, 512, 512)
    big = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8), "RGBA")
    big.save(os.path.join(ROOT, "Listing", "logo.png"))
    save("Icon", big.resize((256, 256), Image.LANCZOS))


# The minimap button and the emblem are 34 to 56 points wide, and the button is always there. For them each picture has
# a copy without its largest sizes (how many: those that are never drawn that small, on a 4K screen too), so they
# keep half a megabyte of pictures instead of seven. SceneParts.lua has the same list.
SMALL = {"CaveRoof": 1, "PeakFarL": 1, "PeakFarLSnow": 1, "Round": 1, "Ring": 1}
SMALL.update({name: 2 for name in (
    "PeakMidR", "PeakMidRSnow", "MesaL", "Volcano", "VolcanoLava", "CityL", "CityLightsL", "GroundGrass", "GroundSnow", "GroundSand",
    "GroundMarsh", "GroundWaste", "GroundStone", "GroundAsh", "GroundGloom", "Stars", "Sun", "Moon", "Oak", "Pine", "PineSnow", "Dead",
    "Willow", "Cactus", "Mushrooms", "Wave", "WaveBack")})
SMALL_SMOOTH = {"RingGlow": 128, "Glow": 64}


def small():
    """Cut from the finished files: the very same pixels."""
    os.makedirs(os.path.join(OUT, "Small"), exist_ok=True)
    for name, spare in SMALL.items():
        with open(os.path.join(OUT, name + ".blp"), "rb") as f:
            data = f.read()
        width, height = struct.unpack("<II", data[12:20])
        offsets, sizes = struct.unpack("<16I", data[20:84]), struct.unpack("<16I", data[84:148])
        levels = [data[at:at + size] for at, size in zip(offsets, sizes) if size][spare:]
        pack_blp((width >> spare, height >> spare), levels, os.path.join(OUT, "Small", name + ".blp"))
    for name, size in SMALL_SMOOTH.items():
        image = Image.open(os.path.join(OUT, name + ".tga")).convert("RGBA")
        image.resize((size, size), Image.BOX).save(os.path.join(OUT, "Small", name + ".tga"))


def play():
    """The sounds' play button: a soft triangle and two waves going out from it."""
    n = 256
    axis = (np.arange(n, dtype=np.float32) + 0.5) / n * 2 - 1
    xx, yy = np.meshgrid(axis, axis)
    # a triangle pointing right: its left side, and two slanted sides meeting at the tip
    left, tip, half = -0.62, 0.08, 0.46
    slope = half / (tip - left)
    inside = np.maximum(left - xx, (np.abs(yy) - slope * (tip - xx)) / np.sqrt(1 + slope * slope))
    tri = smooth(0.025, -0.025, inside)
    r = np.hypot(xx + 0.12, yy)
    side = smooth(0.12, 0.22, xx)
    wave = np.zeros_like(xx)
    for at, width in ((0.42, 0.05), (0.66, 0.05)):
        wave = np.maximum(wave, smooth(width + 0.02, width - 0.02, np.abs(r - at)) * side * smooth(0.62, 0.5, np.abs(yy) / np.maximum(r, 1e-3)))
    save("Play", down(white(np.maximum(tri, wave * 0.85)), 4))


GROUPS = {"far": functools.partial(mountains, 0), "mid": functools.partial(mountains, 1), "near": functools.partial(mountains, 2), "grounds": grounds, "trees": trees, "lands": lands, "sky": sky, "water": water,
          "weather": weather, "frame": frame, "button": button, "pane": pane, "icon": icon, "play": play, "small": small}
LAST = ("icon", "small")  # made from the others


def main():
    global PREVIEW
    args = sys.argv[1:]
    if "--preview" in args:
        at = args.index("--preview")
        PREVIEW = os.path.abspath(args[at + 1])
        os.makedirs(PREVIEW, exist_ok=True)
        del args[at:at + 2]
    os.makedirs(OUT, exist_ok=True)
    names = args or [name for name in GROUPS if name not in LAST]
    if len(names) > 1 and not PREVIEW:
        # each group in a process of its own; then those made from the others
        from concurrent.futures import ProcessPoolExecutor
        with ProcessPoolExecutor(min(6, os.cpu_count() or 1)) as pool:
            for name, done in [(name, pool.submit(GROUPS[name])) for name in names if name not in LAST]:
                done.result()
                print("drew", name)
        names = [name for name in LAST if not args or name in args]
    for name in names:
        GROUPS[name]()
        print("drew", name)


if __name__ == "__main__":
    main()
