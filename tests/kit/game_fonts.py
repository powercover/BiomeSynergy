"""The signs each of the game's fonts has, and which of a text's would show as a box.

python game_fonts.py             reads them anew from the client's font cache (_forever_/Fonts/*.slug) into game_fonts.json
python game_fonts.py ruRU TEXT   what TEXT lacks in that language's font
python game_fonts.py --ttf korean_card FILE.TTF    a font the cache doesn't have, from the font itself

A line is drawn in one font: the game's Cyrillic one as soon as it has a Cyrillic letter, and so on. That one has no middle
dot: Utils.Dot has a bullet for it.

The card, the minimap's line and the world map are drawn in the zone text's fonts: in Korean that's another one, K_Pagetext.TTF
(korean_card: it has the dot and no bullet; read on 2026-12-24, file 615972). In traditional Chinese it's blei00d.TTF, not
read: the game itself writes the dot in its Taiwanese texts.
"""
import base64
import json
import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
KEPT = os.path.join(HERE, "game_fonts.json")
CACHE = r"C:\Program Files (x86)\World of Warcraft\_forever_\Fonts"
FILES = {"latin": "615960", "cyrillic": "615971", "korean": "615968", "hans": "615974", "hant": "615965"}
OF = {"ruRU": "cyrillic", "ukUA": "cyrillic", "koKR": "korean", "zhCN": "hans", "zhTW": "hant"}


def slug(path):
    """The code points a font of the client's cache has a glyph for. (Offsets are from 0x50: a page table of 256 signs each.)"""
    data = open(path, "rb").read()
    assert data[:4] == b"guls", path
    _, _, length, table, pages, _ = struct.unpack_from("<6I", data, 0x50)
    found = set()
    for number, page in enumerate(struct.unpack_from(f"<{length}H", data, 0x50 + table)):
        if page != 0xFFFF:
            glyphs = struct.unpack_from("<256I", data, 0x50 + pages + page * 1024)
            found.update(number * 256 + low for low, glyph in enumerate(glyphs) if glyph)
    return found


def ttf(path):
    """The same from a TrueType font: its character map, format 4."""
    data = open(path, "rb").read()
    tables = {}
    for index in range(struct.unpack_from(">H", data, 4)[0]):
        tag, _, offset, _ = struct.unpack_from(">4sIII", data, 12 + index * 16)
        tables[tag] = offset
    base, at = tables[b"cmap"], None
    for index in range(struct.unpack_from(">H", data, base + 2)[0]):
        platform, _, offset = struct.unpack_from(">HHI", data, base + 4 + index * 8)
        if platform in (0, 3) and struct.unpack_from(">H", data, base + offset)[0] == 4:
            at = base + offset
    count = struct.unpack_from(">H", data, at + 6)[0] // 2
    ends, starts, deltas, offsets = (struct.unpack_from(f">{count}{kind}", data, at + 14 + skip + count * 2 * place)
                                     for kind, skip, place in (("H", 0, 0), ("H", 2, 1), ("h", 2, 2), ("H", 2, 3)))
    found = set()
    for index in range(count):
        for code in range(starts[index], min(ends[index], 0xFFFE) + 1):
            glyph = code + deltas[index]
            if offsets[index]:
                where = at + 16 + count * 6 + index * 2 + offsets[index] + (code - starts[index]) * 2
                glyph = struct.unpack_from(">H", data, where)[0]
            if glyph & 0xFFFF:
                found.add(code)
    return found


def pack(codes):
    bits = bytearray(8192)
    for code in codes:
        if code < 65536:
            bits[code >> 3] |= 1 << (code & 7)
    return base64.b64encode(zlib.compress(bytes(bits), 9)).decode()


def write(more=None):
    out = json.load(open(KEPT, encoding="utf-8")) if os.path.exists(KEPT) else {}
    if more:
        out[more[0]] = pack(ttf(more[1]))
        json.dump(out, open(KEPT, "w", encoding="utf-8", newline="\n"), indent=1)
        return
    for font, name in FILES.items():
        out[font] = pack(slug(os.path.join(CACHE, name + ".slug")))
    json.dump(out, open(KEPT, "w", encoding="utf-8", newline="\n"), indent=1)


def read():
    return {font: zlib.decompress(base64.b64decode(text)) for font, text in json.load(open(KEPT, encoding="utf-8")).items()}


FONTS = read() if os.path.exists(KEPT) else {}


def font_of(text, language):
    """The font a line is drawn in, by its letters."""
    if any("\u0400" <= c <= "\u052f" for c in text):
        return "cyrillic"
    if any("\uac00" <= c <= "\ud7a3" for c in text):
        return "korean"
    if any("\u3000" <= c <= "\u9fff" or "\uff00" <= c <= "\uffef" for c in text):
        return OF.get(language) if OF.get(language) in ("hans", "hant") else "hans"
    return "latin"


def lacks(text, language):
    """The signs of `text` that would show as a box: in the font it's drawn in."""
    font = font_of(text, language)

    def has(name, c):
        return ord(c) < 65536 and FONTS[name][ord(c) >> 3] >> (ord(c) & 7) & 1
    # (any Korean text may stand on the card too; only the version in About has a bullet)
    return [c for c in dict.fromkeys(text) if ord(c) > 126
            and not (has(font, c) and (font != "korean" or c == "•" or has("korean_card", c)))]


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    if sys.argv[1:2] == ["--ttf"]:
        write(sys.argv[2:4])
        print({font: sum(bin(byte).count("1") for byte in bits) for font, bits in read().items()}, os.path.getsize(KEPT), "bytes")
    elif len(sys.argv) > 2:
        print(font_of(sys.argv[2], sys.argv[1]), "lacks", lacks(sys.argv[2], sys.argv[1]))
    else:
        write()
        print({font: sum(bin(byte).count("1") for byte in bits) for font, bits in read().items()}, os.path.getsize(KEPT), "bytes")
