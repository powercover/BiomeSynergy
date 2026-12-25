"""The store page's pictures, 2560 x 1440: drawn by the addon's own code in the test kit (tests/kit/screens.py's
Painter), so the card, its art and its words are the addon's own. The world behind is the kit's soft backdrop, not
the game's: real screenshots from the game can take their place later (listing.md says how).

python Listing/make_shots.py
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
sys.path.insert(0, os.path.join(ROOT, "tests", "kit"))
os.chdir(ROOT)

import screens as S  # noqa: E402

W, H = 2560, 1440
INK = (19, 20, 24)
TITLE_FONT = r"C:\Windows\Fonts\georgia.ttf"
BODY_FONT = r"C:\Windows\Fonts\segoeui.ttf"
LIGHT = (236, 232, 222)
SOFT = (160, 158, 152)
GOLD = (217, 166, 51)


def background():
    """Dark, with a faint warm light from above."""
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    glow = np.exp(-(((xx - W / 2) / (W * 0.55)) ** 2 + ((yy + H * 0.15) / (H * 0.9)) ** 2))
    base = np.array(INK, np.float32) / 255
    warm = np.array([0.16, 0.15, 0.13], np.float32)
    image = base + (warm - base) * glow[..., None] * 0.9
    return Image.fromarray((np.clip(image, 0, 1) * 255).astype(np.uint8))


def heading(image, title, words, top=96):
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype(TITLE_FONT, 92)
    width = draw.textlength(title, font=font)
    draw.text(((W - width) / 2, top), title, font=font, fill=LIGHT)
    draw.rectangle(((W - 160) / 2, top + 132, (W + 160) / 2, top + 135), fill=GOLD)
    body = ImageFont.truetype(BODY_FONT, 44)
    width = draw.textlength(words, font=body)
    draw.text(((W - width) / 2, top + 166), words, font=body, fill=SOFT)


def framed(picture, width):
    """A picture at `width`, with a soft shadow under it and a thin edge."""
    height = round(picture.height * width / picture.width)
    picture = picture.resize((width, height), Image.LANCZOS)
    pad = 60
    shadow = Image.new("L", (width + pad * 2, height + pad * 2), 0)
    ImageDraw.Draw(shadow).rectangle((pad, pad + 12, pad + width, pad + height + 12), fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))
    out = Image.new("RGBA", shadow.size, (0, 0, 0, 0))
    out.paste((0, 0, 0, 255), (0, 0), shadow)
    out.paste(picture, (pad, pad))
    ImageDraw.Draw(out).rectangle((pad, pad, pad + width - 1, pad + height - 1), outline=(70, 70, 74))
    return out, pad


def place(image, picture, width, center_y, tallest=1040):
    width = min(width, round(tallest * picture.width / picture.height))
    out, pad = framed(picture, width)
    image.paste(out, ((W - out.width) // 2, round(center_y - out.height / 2)), out)


def label(image, text, x, y, size=40, fill=LIGHT):
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype(BODY_FONT, size)
    draw.text((x - draw.textlength(text, font=font) / 2, y), text, font=font, fill=fill)


def card(gear, start, to, hour, scale, seconds=3.4, change=None):
    """The card a few seconds after a change, drawn at `scale`."""
    p = S.Painter(scale)
    lua = p.lua
    lua.execute("BS = Mock.Boot(nil, function() " + S.GEAR.replace("\n", " ")
                + f" Mock.gear = {gear}; Mock.zone, Mock.subzone = '{start}', ''; Mock.hour = {hour} end)")
    lua.execute("Mock.Play(12, 10)")
    if to:
        lua.execute(f"Mock.Travel('{to}')")
    elif change == "night":
        lua.execute("Mock.hour, Mock.minute = 21, 0 for _ = 1, 400 do Mock.Frame(0.05) if BS.Card.IsUp() then break end end")
    elif change == "swim":
        lua.execute("Mock.swim = true for _ = 1, 60 do Mock.Frame(0.05) if BS.Card.IsUp() then break end end")
    lua.execute(f"Mock.Play({seconds}, 20)")
    shot = p.shoot((1366 / 2 - 470, 768 / 2 + 232 - 60 - 92, 940, 230))
    if lua.eval("#BS.errors"):
        print("ERRORS", lua.eval("BS.errors[1].label .. ': ' .. BS.errors[1].message"))
    return shot


def hero():
    image = background()
    heading(image, "Every place, painted", "Enter a new zone: its name over a living picture, and the gear of yours that wakes there.")
    shot = card("{ [2] = 278611, [9] = 278915, [11] = 278656 }", "Mulgore", "Winterspring", 14, 2.6, seconds=6.5)
    place(image, shot, 2300, 900)
    image.save(os.path.join(HERE, "card.png"))
    print("card.png")


def places():
    image = background()
    heading(image, "A picture for every land", "Forests, snow, deserts, haunted woods, volcanoes and caves, by day, by night and in the water.",
            top=70)
    looks = [("Elwynn Forest", ("{ [13] = 19120, [3] = 279892 }", "Alterac Mountains", "Elwynn Forest", 14, None)),
             ("Duskwood", ("{ [11] = 278433 }", "Elwynn Forest", "Duskwood", 14, None)),
             ("Tanaris", ("{ [13] = 277844 }", "Winterspring", "Tanaris", 14, None)),
             ("Burning Steppes", ("{ [13] = 249470 }", "Tanaris", "Burning Steppes", 14, None)),
             ("Nightfall", ("{ [8] = 279488 }", "Mulgore", None, 20, "night")),
             ("Into the water", ("{ [6] = 7052, [16] = 9452 }", "Elwynn Forest", None, 14, "swim"))]
    width, gap = 1180, 50
    for index, (name, (gear, start, to, hour, change)) in enumerate(looks):
        shot = card(gear, start, to, hour, 1.4, seconds=6.5, change=change)
        out, pad = framed(shot, width)
        x = W // 2 - width - gap // 2 - pad if index % 2 == 0 else W // 2 + gap // 2 - pad
        y = 330 + index // 2 * 365 - pad
        image.paste(out, (x, y), out)
    image.save(os.path.join(HERE, "places.png"))
    print("places.png")


def items():
    image = background()
    heading(image, "Where every item wakes", "Hold Shift, Ctrl or Alt on an item: every raid, dungeon and zone that wakes it, and whether it's awake here.")
    p = S.Painter(1.75, 1.06)
    lua = p.lua
    lua.execute("BS = Mock.Boot({ showMinimap = false, miniText = false }, function() " + S.GEAR.replace("\n", " ") + S.NAMES
                + " Mock.named = true Mock.zone, Mock.subzone = 'Winterspring', '' end) Mock.Play(4, 20) MinimapZoneText:Hide()")
    lua.execute(S.WINDOWS + " SLOT = Slots(800, 120, 10, 7, 'Bags')")
    lua.execute("local x, y = SLOT(6, 3) Mock.Over(19120, x, y) Mock.Hold('LCTRL') Mock.Play(1.5, 20)")
    boxes = [list(p.rect(p.G[name]).values()) for name in ("GameTooltip", "BiomeSynergyItemPlaces")] + [[800, 120, 1230, 453]]
    left, bottom, right, top = (f(box[i] for box in boxes) for i, f in enumerate((min, min, max, max)))
    shot = p.shoot((left - 22, bottom - 22, right - left + 44, top - bottom + 44), np.array([0.075, 0.08, 0.095], np.float32))
    place(image, shot, 2000, 880)
    image.save(os.path.join(HERE, "items.png"))
    print("items.png")


def minimap():
    image = background()
    heading(image, "Always at hand", "The biomes under the minimap's name, and a window onto the place: point at it for everything the card said.")
    p = S.Painter(2.2)
    lua = p.lua
    lua.execute("BS = Mock.Boot(nil, function() " + S.GEAR.replace("\n", " ")
                + " Mock.gear = { [2] = 278611, [9] = 278915, [11] = 278656, [8] = 279488, [6] = 7052 }; Mock.auras[1308511] = true;"
                " Mock.zone, Mock.subzone = 'Winterspring', ''; end)")
    lua.execute("Mock.Play(14, 20) Mock.Run(BiomeSynergyMinimapButton, 'OnEnter') Mock.Play(1, 20)")
    shot = p.shoot((1366 - 560, 768 - 540, 560, 540), np.array([0.075, 0.08, 0.095], np.float32))
    place(image, shot, 1080, 860)
    image.save(os.path.join(HERE, "minimap.png"))
    print("minimap.png")


def settings():
    image = background()
    heading(image, "Yours to shape", "Point at an option and a sketch shows where it applies. Cinema bars, a calmer look, every sound to choose.")
    p = S.Painter(1.6)
    lua = p.lua
    lua.execute("BS = Mock.Boot({ cardBars = true }, function() Mock.zone, Mock.subzone = 'Winterspring', '' end) Mock.Play(2, 20)"
                " BS.Settings.Toggle() Mock.Play(2, 20)")
    lua.execute("local links = BS.Settings.Parts() links[6]:Click('LeftButton') Mock.Play(1, 20)")
    lua.execute('for _, frame in ipairs(Mock.frames) do if frame.kind == "Button" and frame:IsVisible() then'
                ' for _, r in ipairs({ frame:GetRegions() }) do if r.text == "Black bars above and below the world" then'
                ' Mock.Run(frame, "OnEnter") end end end end Mock.Play(0.5, 20)')
    # the page and the sketch over it, with a little room around
    edges = lua.eval("(function() local a, b = BiomeSynergySettings, BiomeSynergySettingsPreview"
                     " return math.min(a:GetLeft(), b:GetLeft()), math.min(a:GetBottom(), b:GetBottom()),"
                     " math.max(a:GetRight(), b:GetRight()), math.max(a:GetTop(), b:GetTop()) end)()")
    left, bottom, right, top = edges
    shot = p.shoot((left - 16, bottom - 16, right - left + 32, top - bottom + 32), np.array([0.075, 0.08, 0.095], np.float32))
    place(image, shot, 1240, 880)
    image.save(os.path.join(HERE, "settings.png"))
    print("settings.png")


if __name__ == "__main__":
    for make in (hero, places, items, minimap, settings):
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]:
            make()
