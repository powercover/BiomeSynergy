"""Draws the addon's frames as pictures and films, from its own code running on mock_wow.lua.

python screens.py film            the card's changes, as GIFs and frame sheets
python screens.py still           the popup, the button, the settings
python screens.py tips ruRU 5     an item's tooltip and the panel by it: in a language, with bigger letters

Pictures go to tests/kit/screens/ (not committed). The game packs its fonts and item icons: Georgia
and plain tiles stand in for them.
"""
import math
import os
import re
import sys

import numpy as np
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

sys.stdout.reconfigure(encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(HERE, "screens")
WINFONTS = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts")
FONT = os.path.join(WINFONTS, "georgia.ttf")
FONT_KOREAN, FONT_CHINESE = os.path.join(WINFONTS, "malgun.ttf"), os.path.join(WINFONTS, "msyh.ttc")
WIDE = 1.19  # the game spaces its small letters: this much wider than Georgia, measured on a player's screen
STRATA = {"BACKGROUND": 0, "LOW": 1, "MEDIUM": 2, "HIGH": 3, "DIALOG": 4, "FULLSCREEN": 5, "TOOLTIP": 7}
LAYERS = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3, "HIGHLIGHT": 4}
RESAMPLE = Image.BILINEAR


ICON = "\u25a0"  # an icon in a text: as wide as WIDE_ICON letters are high, drawn as its picture where it's one of ours
WIDE_ICON = 1.17


def tokens(text):
    """The text in pieces: (words, color or None); a new line is ("\\n", None)."""
    out, tint, i, buffer = [], None, 0, ""
    text = re.sub(r"\|T.*?\|t", ICON, text)
    while i < len(text):
        if text[i] == "|" and text[i + 1:i + 2] == "c":
            out.append((buffer, tint))
            buffer, tint = "", tuple(int(text[i + 4 + k:i + 6 + k], 16) / 255 for k in (0, 2, 4))
            i += 10
        elif text[i] == "|" and text[i + 1:i + 2] == "r":
            out.append((buffer, tint))
            buffer, tint = "", None
            i += 2
        elif text[i] == "\n":
            out += [(buffer, tint), ("\n", None)]
            buffer = ""
            i += 1
        else:
            buffer += text[i]
            i += 1
    out.append((buffer, tint))
    return [piece for piece in out if piece[0]]


class Painter:
    def __init__(self, scale=1.0, wide=1.0):
        self.scale, self.wide = scale, wide
        self.fonts, self.mips = {}, {}
        os.chdir(ROOT)
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute(open(os.path.join(HERE, "mock_wow.lua"), encoding="utf-8").read())
        self.G = self.lua.globals()
        self.G.PyTextWidth = lambda text: max([w for w, _ in self.rows(text, None)] or [0])
        self.G.PyTextHeight = lambda text, width: self.pitch(text) * len(self.rows(text, width)) - self.spacing(text)
        self.rect = self.lua.eval("function(r) return { Mock.Rect(r) } end")
        self.room = self.lua.eval("Mock.Room")

    # --- text ------------------------------------------------------------------------------------

    def height(self, text):
        return text["font"]["height"] * (text["textScale"] or 1)

    def spacing(self, text):
        return (text["spacing"] or 0) * (text["textScale"] or 1)

    def pitch(self, text):
        """From one line to the next."""
        return self.height(text) * 1.18 + self.spacing(text)

    def font(self, size, words=""):
        size = max(4, round(size * 2) / 2)
        file = next((FONT_KOREAN if "\uac00" <= c <= "\ud7a3" else FONT_CHINESE for c in words or "" if c >= "\u2e80"), FONT)
        if (size, file) not in self.fonts:
            self.fonts[size, file] = ImageFont.truetype(file, size)
        return self.fonts[size, file]

    def length(self, font, words):
        icons = words.count(ICON)
        return font.getlength(words.replace(ICON, "")) * (self.wide if font.path == FONT else 1) + icons * WIDE_ICON * font.size

    def write(self, pen, x, y, words, font, length, **how):
        """Words, spaced as wide as `length` says. (An icon leaves its room free.)"""
        if (self.wide == 1 or font.path != FONT) and ICON not in words:
            pen.text((x, y), words, font=font, **how)
            return
        for index, letter in enumerate(words):
            if letter != ICON:
                pen.text((x + length(words[:index]), y), letter, font=font, **how)

    def icon(self, layer, file, x, y, size):
        """An icon in a text: ours as it is, the game's as a tile of its own colors."""
        ours = "BiomeSynergy" in file
        picture = self.mip(file if ours else sum(file.encode()), 1, 1)[0].resize((max(1, round(size)),) * 2, Image.LANCZOS)
        layer.alpha_composite(picture, (max(0, round(x)), max(0, round(y))))

    def rows(self, text, width):
        """[(width, [(words, color)])] at `width` points."""
        font = self.font(self.height(text) * 4, text["text"])
        measure = lambda words: self.length(font, words) / 4 * (self.height(text) * 4 / font.size)
        rows = [[0, []]]
        for words, tint in tokens(text["text"] or ""):
            if words == "\n":
                rows.append([0, []])
                continue
            wraps = width is not None and text["wrap"] is not False
            parts = [p for p in words.replace(" ", "\0 \0").split("\0") if p] if wraps else [words]
            for part in parts:
                size = measure(part)
                if wraps and rows[-1][0] + size > width + 0.5 and part not in " .,;:!?" and rows[-1][1]:
                    if rows[-1][1][-1][0] == " ":  # (the gap at the end of a line takes no room)
                        rows[-1][0] -= measure(" ")
                        rows[-1][1].pop()
                    rows.append([0, []])
                if part == " " and not rows[-1][1]:
                    continue
                rows[-1][0] += size
                rows[-1][1].append((part, tint))
        return rows

    def draw_text(self, text, box, alpha, scale, clip):
        if not text["text"] or text["font"] is None:
            return
        width = (box[2] - box[0]) / scale
        fixed = self.room(text) is not None
        rows = self.rows(text, width if fixed else None)
        size = self.height(text) * scale * self.scale
        font, large = self.font(size, text["text"]), self.font(self.height(text) * 4, text["text"])
        # (spaced wide, a letter stands where the layout measured it, not where this size's own rounding puts it)
        length = lambda words: self.length(font if self.wide == 1 else large, words) * (1 if self.wide == 1 else size / large.size)
        icons = iter(re.findall(r"\|T(.*?)[:|]", text["text"]))
        x0, y0, x1, y1 = self.pixels(box)
        pad = 6
        w, h = int(x1 - x0) + 2 * pad + 8, int(y1 - y0) + 2 * pad + 8
        layer = Image.new("RGBA", (max(1, w), max(1, h)), (0, 0, 0, 0))
        shade = Image.new("L", layer.size, 0)
        pen, ink = ImageDraw.Draw(layer), ImageDraw.Draw(shade)
        base = tuple(text[k] if text[k] is not None else text["font"][k] if text["font"][k] is not None else 1 for k in ("cr", "cg", "cb"))
        sx, sy = (text["font"]["sx"] or 0) * scale * self.scale, -(text["font"]["sy"] or 0) * scale * self.scale
        y = pad + (y1 % 1 if False else 0)
        for row_width, parts in rows:
            row_px = sum(length(words) for words, _ in parts)
            x = pad
            if fixed and row_px > (x1 - x0) + 1:
                # cut, as the game does
                kept, used, dots = [], 0, length("...")
                for words, tint in parts:
                    while words and used + length(words) + dots > x1 - x0:
                        words = words[:-1]
                    kept.append((words, tint))
                    used += length(words)
                parts = kept + [("...", parts[0][1])]
                row_px = used + dots
                self.cuts.add(text["text"])
            if text["justifyH"] != "LEFT":
                x += ((x1 - x0) - row_px) / 2
            for words, tint in parts:
                colour = tuple(int(max(0, min(1, c)) * 255) for c in (tint or base))
                self.write(ink, x + sx, y + sy, words, font, length, fill=int(255 * (text["font"]["shade"] or 0)))
                rim = max(1, round(0.7 * scale * self.scale)) if text["font"]["flags"] == "OUTLINE" else 0
                self.write(pen, x, y, words, font, length, fill=colour + (255,), stroke_width=rim, stroke_fill=(8, 9, 12, 255))
                for index, letter in enumerate(words):
                    if letter == ICON:
                        self.icon(layer, next(icons), x + length(words[:index]), y, size * WIDE_ICON)
                x += length(words)
            y += self.pitch(text) * scale * self.scale
        rgba = np.asarray(layer, np.float32) / 255
        dark = np.zeros_like(rgba)
        dark[..., 3] = np.asarray(shade, np.float32) / 255
        at = (int(round(x0)) - pad, int(round(y0)) - pad)
        self.blend(dark, at, alpha, clip, False)
        self.blend(rgba, at, alpha, clip, False)

    # --- textures --------------------------------------------------------------------------------

    def mip(self, file, down_x, down_y):
        """The picture, halved until it's near the size it's drawn at (as the game's own mips)."""
        if file not in self.mips:
            if isinstance(file, (int, float)):
                rng = np.random.default_rng(int(file))
                tile = Image.new("RGBA", (64, 64), (30, 34, 40, 255))
                pen = ImageDraw.Draw(tile)
                hue = tuple(int(v) for v in rng.integers(70, 200, 3))
                pen.ellipse((10, 10, 54, 54), fill=hue + (255,))
                pen.polygon([(32, 12), (50, 46), (14, 46)], fill=tuple(int(v * 0.55) for v in hue) + (255,))
                self.mips[file] = {(0, 0): tile}
            elif "WHITE8X8" in file:
                self.mips[file] = {(0, 0): Image.new("RGBA", (8, 8), (255, 255, 255, 255))}
            else:
                path = os.path.join(ROOT, *file.split("\\")[3:])
                path += ".blp" if os.path.isfile(path + ".blp") else ".tga"
                self.mips[file] = {(0, 0): Image.open(path).convert("RGBA")}
        levels = self.mips[file]
        full = levels[(0, 0)]
        key = (max(0, int(math.log2(max(1, down_x)) + 0.3)), max(0, int(math.log2(max(1, down_y)) + 0.3)))
        if key not in levels:
            size = (max(1, full.width >> key[0]), max(1, full.height >> key[1]))
            levels[key] = full.resize(size, Image.BOX)
        return full, levels[key]

    def sample(self, file, box, window, coords=(0, 1, 0, 1), wrap=False, angle=0, bend=0):
        """The picture `file` in `box`, seen through the pixel `window`: floats, straight alpha."""
        x0, y0, x1, y1 = box
        l, r, t, b = coords
        w, h = x1 - x0, y1 - y0
        if isinstance(file, str) and "WHITE8X8" in file and not angle and not bend:
            return np.ones((window[3] - window[1], window[2] - window[0], 4), np.float32)  # (plain to its very edge)
        full = self.mip(file, 1, 1)[0]
        _, image = self.mip(file, abs(r - l) * full.width / w, abs(b - t) * full.height / h)
        iw, ih = image.size
        if wrap:
            first = math.floor(min(l, r))
            count = math.ceil(max(l, r)) - first + 1
            image = Image.fromarray(np.tile(np.asarray(image), (1, count, 1)))
            l, r = l - first, r - first
        # out pixel -> picture pixel
        ax, ay = (r - l) * iw / w, (b - t) * ih / h
        ox, oy = window[0], window[1]
        size = (window[2] - window[0], window[3] - window[1])
        if angle:
            cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
            c, s = math.cos(angle), math.sin(angle)
            # turned about its middle
            m = (ax * c, -ax * s, l * iw + ax * (w / 2 + (ox - cx) * c - (oy - cy) * s),
                 ay * s, ay * c, t * ih + ay * (h / 2 + (ox - cx) * s + (oy - cy) * c))
        else:
            shear = bend / h  # the top edge moved by `bend`, the foot not at all
            m = (ax, ax * shear, l * iw + ax * (ox - x0) + ax * shear * (oy - y1),
                 0, ay, t * ih + ay * (oy - y0))
        # (one clear pixel around the picture, so its edge is drawn too)
        framed = Image.new("RGBA", (image.width + 2, image.height + 2), (0, 0, 0, 0))
        framed.paste(image, (1, 1))
        edge = np.asarray(framed).copy()
        edge[0, :, :3], edge[-1, :, :3], edge[:, 0, :3], edge[:, -1, :3] = edge[1, :, :3], edge[-2, :, :3], edge[:, 1, :3], edge[:, -2, :3]
        framed = Image.fromarray(edge)
        m = (m[0], m[1], m[2] + 1, m[3], m[4], m[5] + 1)
        out = framed.transform(size, Image.AFFINE, m, resample=RESAMPLE)
        return np.asarray(out, np.float32) / 255

    def pixels(self, box):
        s, (vx, vy, _, vh) = self.scale, self.view
        return ((box[0] - vx) * s, (vy + vh - box[3]) * s, (box[2] - vx) * s, (vy + vh - box[1]) * s)

    def blend(self, layer, at, alpha, clip, add):
        h, w = layer.shape[:2]
        x0, y0 = max(at[0], clip[0]), max(at[1], clip[1])
        x1, y1 = min(at[0] + w, clip[2]), min(at[1] + h, clip[3])
        if x0 >= x1 or y0 >= y1:
            return
        src = layer[y0 - at[1]:y1 - at[1], x0 - at[0]:x1 - at[0]]
        a = src[..., 3:4] * alpha
        dst = self.canvas[y0:y1, x0:x1]
        if add:
            np.minimum(dst + src[..., :3] * a, 1, out=dst)
        else:
            dst[...] = src[..., :3] * a + dst * (1 - a)

    def draw_texture(self, tex, box, alpha, scale, clip):
        if tex["file"] is None or box[2] - box[0] <= 0 or box[3] - box[1] <= 0:
            return
        px = self.pixels(box)
        bend, angle = (tex["bend"] or 0) * scale * self.scale, tex["angle"] or 0
        grow = abs(bend) + (0.42 * max(px[2] - px[0], px[3] - px[1]) if angle else 0) + 1
        window = (max(clip[0], math.floor(px[0] - grow)), max(clip[1], math.floor(px[1] - (grow if angle else 1))),
                  min(clip[2], math.ceil(px[2] + grow)), min(clip[3], math.ceil(px[3] + (grow if angle else 1))))
        if window[0] >= window[2] or window[1] >= window[3]:
            return
        coords = (0, 1, 0, 1) if tex["l"] is None else (tex["l"], tex["r"], tex["t"], tex["b"])
        layer = self.sample(tex["file"], px, window, coords, tex["wrapH"] == "REPEAT", angle, bend)
        if tex["gray"]:
            layer[..., :3] = (layer[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
        if tex["cr"] is not None:
            layer[..., :3] = np.minimum(layer[..., :3] * np.array([tex["cr"], tex["cg"], tex["cb"]], np.float32), 1)
            if tex["ca"] is not None:
                alpha *= tex["ca"]
        mask = tex["mask"]
        if mask is not None:
            around = list(self.rect(mask).values())
            layer[..., 3] *= self.sample(mask["file"], self.pixels(around), window)[..., 3]
        self.blend(layer, window[:2], alpha, clip, tex["blend"] == "ADD")

    # --- a picture -------------------------------------------------------------------------------

    def shoot(self, view, back=None):
        """The screen's part `view` (x, y from the bottom left, w, h) as an image."""
        self.view, self.cuts = view, getattr(self, "cuts", set())
        w, h = round(view[2] * self.scale), round(view[3] * self.scale)
        self.canvas = np.empty((h, w, 3), np.float32)
        self.canvas[...] = backdrop(w, h) if back is None else back
        todo = []

        def walk(frame, strata, alpha, scale, clip):
            if not frame["shown"]:
                return
            strata = STRATA.get(frame["strata"], strata)
            alpha, scale = (1 if frame["ignoreAlpha"] else alpha) * frame["alpha"], scale * frame["scale"]
            if frame["kind"] == "ScrollFrame":
                x0, y0, x1, y1 = self.pixels(list(self.rect(frame).values()))
                clip = (max(clip[0], round(x0)), max(clip[1], round(y0)), min(clip[2], round(x1)), min(clip[3], round(y1)))
            level = frame.GetFrameLevel(frame)
            for region in (frame["regions"].values() if frame["regions"] else ()):
                if region["shown"] and region["alpha"] > 0.002 and region["layer"] != "HIGHLIGHT":
                    todo.append(((strata, level, LAYERS[region["layer"]], region["sublevel"], region["kind"] == "FontString",
                                  region["serial"]), region, alpha * region["alpha"], scale, clip))
            if frame["kind"] == "EditBox" and frame["text"]:
                todo.append(((strata, level, 9, 0, True, 0), frame, alpha, scale, clip))
            for child in (frame["children"].values() if frame["children"] else ()):
                walk(child, strata, alpha, scale, clip)
        walk(self.G.UIParent, 2, 1.0, 1.0, (0, 0, w, h))
        for _, region, alpha, scale, clip in sorted(todo, key=lambda item: item[0]):
            box = list(self.rect(region).values())
            if len(box) == 4 and region["kind"] == "EditBox":
                high, middle = self.height(region) * 0.59 * scale, (box[1] + box[3]) / 2
                region["justifyH"] = "LEFT"
                self.draw_text(region, [box[0] + 8 * scale, middle - high, box[2] - 8 * scale, middle + high], alpha, scale, clip)
            elif len(box) == 4 and alpha > 0.002:
                (self.draw_text if region["kind"] == "FontString" else self.draw_texture)(region, box, alpha, scale, clip)
        return Image.fromarray((np.clip(self.canvas, 0, 1) * 255 + 0.5).astype(np.uint8))


def backdrop(w, h):
    """Something like the game behind it: soft, green and gray, neither dark nor bright."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    wave = 0.5 + 0.5 * np.sin(xx / w * 5.1 + 1.2 * np.sin(yy / h * 3)) * np.cos(yy / h * 4 + xx / w * 2)
    a, b = np.array([0.30, 0.36, 0.33], np.float32), np.array([0.44, 0.47, 0.42], np.float32)
    return a + (b - a) * wave[..., None]


GEAR = """
Mock.items = { [19120] = { "Rune of the Guard Captain", 3 }, [278656] = { "Frostweave Loop", 3 }, [278611] = { "Icefang Pendant", 4 },
    [278915] = { "Craghide Bracers", 2 }, [279488] = { "Moonless Treads", 3 }, [7052] = { "Azure Silk Belt", 2 },
    [278433] = { "Gravewalker Signet", 3 }, [9452] = { "Hydrocane", 3 }, [279892] = { "Wildbloom Mantle", 2 }, [277844] = { "Dunestrider Charm", 3 },
    [18469] = { "Deepdelver's Prayer", 3 }, [249470] = { "Emberheart Totem", 4 }, [19287] = { "Watchman's Deck", 4 }, [12930] = { "Briarwood Reed", 3 } }
"""

# name: (gear, from, to, hour, extra lua at the change, change by travel)
FILMS = {
    "snow": ("{ [2] = 278611, [9] = 278915, [11] = 278656 }", "Mulgore", "Winterspring", 14),
    "forest": ("{ [13] = 19120, [3] = 279892 }", "Alterac Mountains", "Elwynn Forest", 14),
    "haunted": ("{ [11] = 278433 }", "Elwynn Forest", "Duskwood", 14),
    "desert": ("{ [13] = 277844 }", "Winterspring", "Tanaris", 14),
    "burning": ("{ [13] = 249470 }", "Tanaris", "Burning Steppes", 14),
    "night": ("{ [8] = 279488 }", "Mulgore", None, 20),
    "swim": ("{ [6] = 7052, [16] = 9452 }", "Elwynn Forest", None, 14),
}


def film(name, painter_scale=1.0, rate=20, seconds=8.6):
    gear, start, to, hour = FILMS[name]
    p = Painter(painter_scale)
    lua = p.lua
    lua.execute("BS = Mock.Boot(nil, function() " + GEAR.replace("\n", " ") + f" Mock.gear = {gear}; Mock.zone, Mock.subzone = '{start}', ''; Mock.hour = {hour} end)")
    lua.execute("Mock.Play(12, 10)")
    if to:
        lua.execute(f"Mock.Travel('{to}')")
    elif name == "night":
        lua.execute("Mock.hour, Mock.minute = 21, 0")
        lua.execute("for _ = 1, 400 do Mock.Frame(0.05) if BS.Card.IsUp() then break end end")
    else:
        lua.execute("Mock.swim = true for _ = 1, 60 do Mock.Frame(0.05) if BS.Card.IsUp() then break end end")
    view = (1366 / 2 - 470, 768 / 2 + 232 - 60 - 92, 940, 230)
    shots = []
    for index in range(int(seconds * rate)):
        lua.execute(f"Mock.Frame({1 / rate})")
        shots.append(p.shoot(view))
    errors = lua.eval("#BS.errors")
    if errors:
        print(name, "ERRORS", lua.eval("BS.errors[1].label .. ': ' .. BS.errors[1].message"))
    for text in p.cuts:
        print(name, "cut:", text)
    os.makedirs(OUT, exist_ok=True)
    picks = [0.35, 0.9, 1.4, 1.9, 2.5, 3.2, 5.0, 8.2]
    sheet = Image.new("RGB", (shots[0].width * 2 + 8, (shots[0].height + 8) * 4 - 8), (20, 20, 22))
    for index, at in enumerate(picks):
        sheet.paste(shots[min(len(shots) - 1, int(at * rate))], (index % 2 * (shots[0].width + 8), index // 2 * (shots[0].height + 8)))
    sheet.save(os.path.join(OUT, f"film_{name}.png"))
    np.save(os.path.join(OUT, f"_{name}.npy"), np.stack([np.asarray(s) for s in shots]))
    print("filmed", name)
    return shots


def gif(names, path, rate=20, width=760):
    """The films one after another, as one GIF, through ffmpeg."""
    import subprocess
    frames = [np.load(os.path.join(OUT, f"_{name}.npy")) for name in names]
    h, w = frames[0].shape[1:3]
    run = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", str(rate),
                            "-i", "-", "-vf", f"scale={width}:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle",
                            path], stdin=subprocess.PIPE)
    for part in frames:
        run.stdin.write(part.tobytes())
    run.stdin.close()
    run.wait()
    print("wrote", path)


def screens_4k():
    """The card at a 4K screen's size, and on a 32:9 one."""
    os.makedirs(OUT, exist_ok=True)
    for name, scale, width in (("4k", 2160 / 768, 1366), ("wide", 1.0, 2730)):
        p = Painter(scale)
        lua = p.lua
        lua.execute(f"Mock.width = {width} BS = Mock.Boot({{ atLogin = true }}, function() " + GEAR.replace("\n", " ") + " Mock.gear = { [2] = 278611, [9] = 278915, [11] = 278656 }; Mock.zone, Mock.subzone = 'Winterspring', '' end)")
        lua.execute("Mock.Play(5, 20)")
        half = 700 if width > 2000 else 460
        p.shoot((width / 2 - half, 384 + 232 - 60 - 92, half * 2, 230)).save(os.path.join(OUT, name + ".png"))


def still():
    p = Painter(1.5)
    lua = p.lua
    lua.execute("BS = Mock.Boot(nil, function() " + GEAR.replace("\n", " ") + " Mock.gear = { [2] = 278611, [9] = 278915, [11] = 278656, [8] = 279488, [6] = 7052 }; Mock.auras[1308511] = true; Mock.zone, Mock.subzone = 'Winterspring', ''; end)")
    lua.execute("Mock.Play(12, 20)")
    lua.execute("Mock.Run(BiomeSynergyMinimapButton, 'OnEnter') Mock.Play(1, 20)")
    os.makedirs(OUT, exist_ok=True)
    p.shoot((1366 - 620, 768 - 420, 620, 420)).save(os.path.join(OUT, "popup.png"))
    lua.execute("Mock.Run(BiomeSynergyMinimapButton, 'OnLeave')")
    lua.execute("Mock.Run(BiomeSynergyMinimapButton, 'OnClick', 'RightButton') Mock.Play(1, 20)")
    top = (1366 / 2 - 460, 22, 920, 724)
    p.shoot(top, np.array([0.09, 0.09, 0.10], np.float32)).save(os.path.join(OUT, "settings1.png"))
    for page in range(2, 8):
        lua.execute("local s = BiomeSynergySettings.children[2] Mock.Run(s, 'OnMouseWheel', -%d) Mock.Play(0.5, 20)" % 11)
        p.shoot(top, np.array([0.09, 0.09, 0.10], np.float32)).save(os.path.join(OUT, f"settings{page}.png"))
    if lua.eval("#BS.errors"):
        print("ERRORS", lua.eval("BS.errors[1].label .. ': ' .. BS.errors[1].message"))
    for text in p.cuts:
        print("cut:", text)


def popups():
    """The button's popup where it has the most to say: many biomes, long names, big letters, other languages."""
    os.makedirs(OUT, exist_ok=True)
    p, shots = Painter(1.2, WIDE), []
    for language, size, map_id, name, more in (
            ("enUS", 0, 230, "Blackrock Depths", ""), ("enUS", 0, 2974, "Uldaman", "Mock.hour = 23"), ("enUS", 5, 230, "Blackrock Depths", ""),
            ("enUS", 0, None, "Winterspring", "Mock.swim = true"), ("deDE", 0, 230, "Schwarzfelstiefen", ""), ("ruRU", 0, 2974, "Ульдаман", "Mock.hour = 23"),
            ("frFR", 0, 2974, "Les profondeurs de Rochenoire", ""), ("koKR", 0, 2974, "검은바위 나락", ""), ("ptBR", 5, 230, "Abismo Rocha Negra", "Mock.hour = 23")):
        where = f"Mock.Enter({map_id}, 'party', '{name}')" if map_id else f"Mock.Travel('{name}')"
        p.lua.execute(f"BS = Mock.Boot({{ language = '{language}', fontSize = {size} }}, function() {GEAR.replace(chr(10), ' ')}"
                      " Mock.gear = { [2] = 278611, [9] = 278915 }; Mock.zone, Mock.subzone = 'Tanaris', '' end)"
                      f" Mock.Play(4, 20) {more} {where} Mock.Play(12, 20) Mock.Run(BiomeSynergyMinimapButton, 'OnEnter') Mock.Play(2, 20)")
        left, bottom, right, top = p.rect(p.G.BiomeSynergyMinimapPopup).values()
        shots.append(p.shoot((left - 8, bottom - 8, right - left + 16, top - bottom + 16)))
        for line in p.lua.eval("Mock.Crowded(BiomeSynergyMinimapPopup)").values():
            print(language, size, name, "|", line)
        if p.lua.eval("#BS.errors"):
            print("ERRORS", p.lua.eval("BS.errors[1].label .. ': ' .. BS.errors[1].message"))
    w, h = max(s.width for s in shots) + 6, max(s.height for s in shots) + 6
    sheet = Image.new("RGB", (3 * w, -(-len(shots) // 3) * h), (20, 20, 22))
    for index, shot in enumerate(shots):
        sheet.paste(shot, (index % 3 * w, index // 3 * h))
    sheet.save(os.path.join(OUT, "popups.png"))


def lands():
    """Every kind of place at rest, bare."""
    p = Painter(1.0)
    lua = p.lua
    lua.execute("BS = Mock.Boot({ showMinimap = false, card = false }) Mock.Play(1)")
    lua.execute("S = BS.Scene.New(UIParent, { width = 900, height = 120, mask = 'Veil' }) S.canvas:SetPoint('CENTER')")
    lua.execute("M = BS.Scene.New(UIParent, { width = 40, height = 40, mask = 'Round', parts = 'mini', density = 0.22, grain = 0.42, sweep = 1.4 })"
                " M.canvas:SetScale(2.6) M.canvas:SetPoint('CENTER', UIParent, 'CENTER', 0, 40)")
    looks = [("forest", 0, 0), ("mountain", 0, 0), ("mountain,snow", 1, 0), ("marsh", 0, 0), ("haunted", 0, 0), ("cave", 0, 0), ("volcanic", 1, 0),
             ("city", 0, 0), ("city,mountain,snow", 1, 0), ("waste", 0, 0), ("forest", 0, 2), ("marsh,forest", 1, 0), ("cave,marsh", 0, 0), ("desert", 1, 0)]
    sheet = Image.new("RGB", (2 * 1070, 7 * 146), (20, 20, 22))
    for index, (names, night, water) in enumerate(looks):
        table = "{" + ",".join(f"{n}=true" for n in names.split(",")) + "}"
        lua.execute(f"for _, s in ipairs({{S, M}}) do s:SetLook({table}, {'true' if night else 'false'}, {water}, true) for _ = 1, 60 do s:Step(0.05) end end")
        lua.execute("M.canvas:Hide() S.canvas:Show()")
        a = p.shoot((683 - 460, 384 - 70, 920, 140))
        lua.execute("M.canvas:Show() S.canvas:Hide()")
        b = p.shoot((683 - 70, 384 + 104 - 70, 140, 140))
        x, y = index % 2 * 1070, index // 2 * 146
        sheet.paste(a, (x, y))
        sheet.paste(b, (x + 922, y))
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "lands.png"))


def logo(small=False):
    """The store's logo, moving: the button's own window, going from place to place. `small`: for Wago, which takes
    1,024 KB at most; every frame lasts as long as the others there (thumbnails may give all of them the first one's time)."""
    import subprocess
    name, size, rate, colors = ("logo-small.gif", 200, 12.5, 160) if small else ("logo.gif", 400, 15, 200)
    p = Painter(1.0)
    lua = p.lua
    lua.execute("BS = Mock.Boot({ showMinimap = false, card = false }) Mock.Play(1) math.randomseed(3)")
    lua.execute("M = BS.Scene.New(UIParent, { width = 40, height = 40, mask = 'Round', parts = 'mini', density = 0.3, grain = 0.42, sweep = 1.4 })"
                " M.canvas:SetScale(10) M.canvas:SetPoint('CENTER') F = CreateFrame('Frame', nil, UIParent) F:SetFrameLevel(30) F:SetSize(400, 400)"
                " F:SetPoint('CENTER') R = F:CreateTexture(nil, 'ARTWORK') R:SetTexture('Interface\\\\AddOns\\\\BiomeSynergy\\\\Media\\\\Ring') R:SetAllPoints()")
    stops = [("mountain=true", "false"), ("mountain=true,snow=true", "false"), ("mountain=true,snow=true", "true"), ("forest=true", "false"),
             ("desert=true", "false"), ("mountain=true", "false")]
    lua.execute("M:SetLook({ mountain = true }, false, 0, true) M.time = 0")
    shots = []
    for index, (look, night) in enumerate(stops):
        if index:
            lua.execute(f"M:SetLook({{ {look} }}, {night}, 0)")
        for _ in range(int((3.0 if index else 0.6) * rate)):
            lua.execute(f"M:Step({1 / rate})")
            shots.append(np.asarray(p.shoot((683 - 200, 184, 400, 400), np.array([0.075, 0.08, 0.095], np.float32))))
    path = os.path.join(ROOT, "Listing", name)
    run = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "400x400", "-r", str(rate), "-i", "-",
                            "-vf", f"scale={size}:{size}:flags=lanczos,split[a][b];[a]palettegen=max_colors={colors}:stats_mode=diff[p];"
                                   "[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle", path],
                           stdin=subprocess.PIPE)
    run.stdin.write(np.stack(shots).tobytes())
    run.stdin.close()
    run.wait()
    sheet = Image.new("RGB", (1600, 400))
    for index, at in enumerate((4, 45, 95, 145)):
        sheet.paste(Image.fromarray(shots[at]), (index * 400, 0))
    sheet.save(os.path.join(OUT, "logo_sheet.png"))
    print(name, os.path.getsize(path) // 1024, "KB")


def windows():
    """The world map's text, with another addon's line above it, and the popup that asks."""
    os.makedirs(OUT, exist_ok=True)
    p = Painter(1.5)
    lua = p.lua
    lua.execute("""Mock.addons = { { "Zonewise", "Zonewise", "Herbs and ores" } }
        BS = Mock.Boot(nil, function() Mock.gear = {}; Mock.zone, Mock.subzone = 'Burning Steppes', '' end)
        Mock.Play(20, 20) BiomeSynergyMinimapButton:Hide()""")
    p.shoot((1366 / 2 - 240, 768 / 2 - 90, 480, 380)).save(os.path.join(OUT, "choice.png"))
    lua.execute("BiomeSynergyChoice:Hide()")
    shots = []
    for name, more in (("Winterspring |cffff8040(53-60)|r", ""), ("Duskwood |cff40ff40(18-30)|r", "Fishing 150"), ("Burning Steppes |cffffd100(50-58)|r", "")):
        lua.globals().Mock.under_cursor, lua.globals().Mock.under_words = name, more
        lua.execute("Mock.OpenMap(1415) Mock.Play(0.3, 20)")
        shots.append(p.shoot((1366 / 2 - 230, 768 / 2 + 130, 460, 110)))
    sheet = Image.new("RGB", (shots[0].width, (shots[0].height + 6) * 3))
    for index, shot in enumerate(shots):
        sheet.paste(shot, (0, index * (shot.height + 6)))
    sheet.save(os.path.join(OUT, "map.png"))
    if lua.eval("#BS.errors"):
        print("ERRORS", lua.eval("BS.errors[1].label .. ': ' .. BS.errors[1].message"))


# The game's tooltips and windows, as well as they can be drawn here: the addon draws in none of them.
WINDOWS = """
function Dress(frame, r, g, b, a)
    local function Box(layer, inset, r, g, b, a)
        local box = frame:CreateTexture(nil, "BACKGROUND", nil, layer)
        box:SetTexture("Interface\\\\Buttons\\\\WHITE8X8") box:SetVertexColor(r, g, b, a)
        box:SetPoint("TOPLEFT", -inset, inset) box:SetPoint("BOTTOMRIGHT", inset, -inset)
    end
    Box(-8, 1, 0.40, 0.40, 0.45, 1) Box(-7, 0, r or 0.05, g or 0.05, b or 0.09, a or 1)
end
for _, tip in ipairs({ GameTooltip, ShoppingTooltip1, ItemRefTooltip }) do Dress(tip) end
-- a window of slots: `across` by `down`, some with an item in them; the slot at (`x`, `y`) of it, counted from its top left
function Slots(left, bottom, across, down, name)
    local window = CreateFrame("Frame", nil, UIParent)
    window:SetFrameStrata("HIGH")
    window:SetSize(across * 41 + 20, down * 41 + 46)
    window:SetPoint("BOTTOMLEFT", left, bottom)
    Dress(window, 0.10, 0.09, 0.08, 1)
    local title = window:CreateFontString(nil, "OVERLAY") title:SetFontObject(GameFontNormal) title:SetText(name) title:SetPoint("TOP", 0, -10)
    for index = 0, across * down - 1 do
        local x, y = index % across, math.floor(index / across)
        local slot = window:CreateTexture(nil, "ARTWORK")
        slot:SetTexture((index * 7) % 5 > 1 and 1000 + index or "Interface\\\\Buttons\\\\WHITE8X8")
        if (index * 7) % 5 <= 1 then slot:SetVertexColor(0.17, 0.16, 0.15, 1) end
        slot:SetSize(37, 37) slot:SetPoint("TOPLEFT", 12 + x * 41, -34 - y * 41)
    end
    return function(x, y) return left + 12 + x * 41, bottom + window.h - 34 - y * 41 - 37 end
end
Mock.tips = {
    [19120] = { "Binds when picked up", "Trinket", "Equip: +14 Attack Power. This effect is tripled in Forest and Grassland areas." },
    [278656] = { "Finger", "Equip: Increases damage and healing done by magical spells and effects by up to 21. This effect is doubled in Snowy areas." },
    [19287] = { "Binds when equipped", "Trinket", "Equip: Sometimes heals bearer of 120 to 180 damage when damaging an enemy in melee. This effect occurs twice as often in Strongholds and Cities.", "Requires Level 60" },
    [278203] = { "Feet", "Equip: Increases healing done by up to 22 and damage done by up to 7 for all magical spells and effects. This effect is doubled at Night." },
    [19141] = { "Trinket", "Use: Removes 1 Bleed effect. While in or on Water, removes all Bleed, Disease, and Poison effects." },
    [18706] = { "Finger", "Equip: Reduces the damage you take by 5% in an arena." },
}
"""
NAMES = """ Mock.items[278656] = { "Frostweave Loop", 3 } Mock.items[19287] = { "Darkmoon Card: Heroism", 4 } Mock.items[278203] = { "Moonlit Slippers", 3 }
    Mock.items[19141] = { "Luffa", 2 } Mock.items[18706] = { "Arena Master", 2 } """


def tips(language="enUS", size=0):
    """An item's tooltip with nothing held, the panel over a bag and by a character's window, and the list in the tooltip."""
    os.makedirs(OUT, exist_ok=True)
    p, shots = Painter(1.35, 1.06), []

    def world(how, zone, more=""):
        client = "ruRU" if language == "ukUA" else language
        p.lua.execute(f"Mock.locale = '{client}' BS = Mock.Boot({{ itemPlaces = '{how}', card = false, showMinimap = false, miniText = false, fontSize = {size}"
                      + (f", language = '{language}'" if language != client else "") + f" }}, function() {GEAR.replace(chr(10), ' ')} {NAMES}"
                      f" Mock.gear = {{ [11] = 278656 }} Mock.named = true Mock.zone, Mock.subzone = Mock.NAMES['{client}'][{zone}], '' end) Mock.Play(3, 20)")
        p.lua.execute(WINDOWS + more)

    def shot(name, *frames):
        boxes = [list(p.rect(p.G[frame] if isinstance(frame, str) else frame).values()) for frame in frames]
        x0, y0, x1, y1 = (f(box[i] for box in boxes) for i, f in enumerate((min, min, max, max)))
        shots.append((name, p.shoot((x0 - 16, y0 - 14, x1 - x0 + 32, y1 - y0 + 28))))
        if p.lua.eval("#BS.errors"):
            print("ERRORS", p.lua.eval("BS.errors[1].label .. ': ' .. BS.errors[1].message"))
        for line in p.lua.eval("BiomeSynergyItemPlaces and BiomeSynergyItemPlaces.shown and Mock.Crowded(BiomeSynergyItemPlaces) or {}").values():
            print(language, size, name, "|", line)
    for item, name in ((19120, "No key held: it would wake here"), (278656, "At rest here"), (278203, "Night, day and water need no key"), (19141, "")):
        world("panel", 10)
        p.lua.execute(f"Mock.Over({item}, 300, 200) Mock.Play(0.3, 20)")
        shot(name, "GameTooltip")
    world("panel", 618, " SLOT = Slots(860, 60, 10, 6, 'Bags')")
    p.lua.execute("local x, y = SLOT(6, 2) Mock.Over(19120, x, y) Mock.Hold('LCTRL') Mock.Play(1.5, 20)")
    shot("Shift, Ctrl or Alt held: our panel, over the bags", "GameTooltip", "BiomeSynergyItemPlaces", p.lua.eval("UIParent.children[#UIParent.children - 2]"))
    world("panel", 1519, " SLOT = Slots(860, 60, 10, 6, 'Bags')")
    p.lua.execute("local x, y = SLOT(7, 1) Mock.worn = 278656 Mock.Over(19287, x, y) Mock.Hold('LSHIFT') Mock.Play(1.5, 20)")
    shot("With Shift the game compares: the panel keeps clear of both", "GameTooltip", "ShoppingTooltip1", "BiomeSynergyItemPlaces")
    world("panel", 618, " SLOT = Slots(40, 200, 6, 9, 'Character')")
    p.lua.execute("local x, y = SLOT(0, 5) Mock.Over(278656, x, y) Mock.Hold('LALT') Mock.Play(1.5, 20)")
    shot("By the character's window: worn, and awake", "GameTooltip", "BiomeSynergyItemPlaces")
    world("tooltip", 618)
    p.lua.execute("Mock.Over(19120, 300, 200, true) Mock.Hold('LCTRL') Mock.Play(0.5, 20)")
    shot("The other setting: inside the tooltip", "GameTooltip")
    p.lua.execute("Mock.Release('LCTRL') Mock.Play(0.1, 20)")
    shot("... and the key let go", "GameTooltip")
    p.lua.execute("Mock.Away() Mock.Link(278656) Mock.Hold('LSHIFT') Mock.Play(0.5, 20)")
    shot("A link's window, a key held", "ItemRefTooltip")
    rows, x, y, high, wide, line = [], 0, 0, 0, 0, 40
    for name, picture in shots:
        if x and x + picture.width > 2100:
            x, y, high = 0, y + line + high + 14, 0
        rows.append((name, picture, x, y))
        x, high = x + picture.width + 14, max(high, picture.height)
        wide = max(wide, x)
    sheet = Image.new("RGB", (wide, y + line + high), (20, 20, 22))
    pen, font = ImageDraw.Draw(sheet), ImageFont.truetype(FONT, 23)
    for name, picture, x, y in rows:
        pen.text((x + 4, y + 8), name, font=font, fill=(226, 190, 112))
        sheet.paste(picture, (x, y + line))
    path = os.path.join(OUT, "tips.png" if (language, size) == ("enUS", 0) else f"tips_{language}_{size}.png")
    sheet.save(path)
    print(path, sheet.size)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "film"
    if what == "4k":
        screens_4k()
    elif what == "lands":
        lands()
    elif what == "popups":
        popups()
    elif what == "logo":
        logo("small" in sys.argv)
    elif what == "windows":
        windows()
    elif what == "tips":
        tips(*(sys.argv[2:3] or ["enUS"]), int((sys.argv[3:4] or [0])[0]))
    elif what == "still":
        still()
    elif what == "gif":
        gif(sys.argv[3:], sys.argv[2])
    else:
        for name in sys.argv[2:] or FILMS:
            film(name)
