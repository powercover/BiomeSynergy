"""The addon's tests: it runs on Lua 5.1 (the game's own) in mock_wow.lua, and its files are checked.

python suite.py          everything, the parts side by side
python suite.py edges    only those parts: smoke, edges, languages, files, locales, release

smoke      addon_smoke.lua: played as a player would
edges      edge_smoke.lua: what goes wrong only sometimes, each case in a world of its own
languages  language_smoke.lua: the card, the popup and the settings in every language
monkeys    monkey_smoke.lua: anything, in any order; `python suite.py monkeys 500` for many more of them
stories    cinema_fuzz.py: the bars and the fading under a player who does anything, a sample (cinema_fuzz.py has them all)
"""
import glob
import os
import re
import struct
import sys
import time
from concurrent.futures import ThreadPoolExecutor

from lupa.lua51 import LuaRuntime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cinema_fuzz  # noqa: E402
import game_fonts  # noqa: E402
import locale_keys  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
os.chdir(ROOT)
sys.stdout.reconfigure(encoding="utf-8")
ART = "Interface\\AddOns\\BiomeSynergy\\Media\\"
# Kept for the store's pictures and the small copies made from them (.pkgmeta leaves them out of the release).
SOURCE_ART = {"Ring", "Round", "RingGlow"}
# What the addon writes for the game to find, and names of other addons or of the test kit it may read.
WRITES = {"BiomeSynergyDB", "SLASH_BIOMESYNERGY1", "SLASH_BIOMESYNERGY2", "SLASH_BIOMESYNERGY3", "BiomeSynergy_OnAddonCompartmentClick",
          "BiomeSynergy_OnAddonCompartmentEnter", "BiomeSynergy_OnAddonCompartmentLeave"}


def files():
    return [line.strip().replace("\\", "/") for line in open("BiomeSynergy.toc", encoding="utf-8")
            if line.strip() and not line.startswith("#")]


def play(name, before=""):
    """A test file in a world of its own: its globals, once it's through."""
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.globals().PyClock = time.perf_counter
    lua.execute(before)
    for part in ("mock_wow.lua", name):
        lua.execute(open(os.path.join(HERE, part), encoding="utf-8").read())
    return lua.globals()


def there(path):
    return any(os.path.isfile(os.path.join("Media", *path.split("\\")) + kind) for kind in (".blp", ".tga"))


def smoke(out):
    world = play("addon_smoke.lua")
    used = {path[len(ART):] for path in world.MEDIA_USED if path.startswith(ART)}
    out.failed += [f"no art: {path}" for path in sorted(used) if not there(path)]
    sounds, kept = set(world.MEDIA_SOUNDS.values()), {n[:-4] for n in os.listdir("Media/Sound")}
    if sounds != kept:
        out.failed.append(f"sounds listed and there differ: {sorted(sounds ^ kept)}")
    known = locale_keys.code_keys()
    out.failed += [f"a text to translate that locale_keys.py doesn't list: {text!r}" for text in world.Mock.asked if text not in known]
    spare = {n[:-4] for n in os.listdir("Media") if n.endswith((".blp", ".tga"))} - used - SOURCE_ART
    out.failed += [f"art nobody asks for: {name}" for name in sorted(spare - {"Icon"})]  # (the TOC's)
    out.passed += world.PASSED


def edges(part, parts):
    def run(out):
        result = play("edge_smoke.lua", f"PART, PARTS = {part}, {parts}").EDGE
        out.failed += list(result.failed.values())
        out.passed += result.passed
    run.__name__ = "edges"
    return run


def languages(*some):
    def run(out):
        world = play("language_smoke.lua", "LANGUAGES = { " + ", ".join(f'"{name}"' for name in some) + " }")
        out.passed += world.PASSED
        for language in some:
            shown = [text for text in world.SAID[language] if text]
            out.passed += len(shown)
            boxes = {}
            for text in shown:
                for sign in game_fonts.lacks(text, language):
                    boxes.setdefault(sign, []).append(text)
            out.failed += [f"{language}: {sign!r} is a box in the game's font, in {len(texts)} texts, such as {texts[0][:70]!r}" for sign, texts in boxes.items()]
    run.__name__ = "languages"
    return run


def monkeys(first, seeds):
    def run(out):
        result = play("monkey_smoke.lua", f"FIRST, SEEDS = {first}, {seeds}").MONKEY
        out.failed += list(result.failed.values())
        out.passed += result.played
    run.__name__ = "monkeys"
    return run


def stories(part, parts, made=48, pairs=600):
    def run(out):
        alone = {f"part {part}": ""}  # (a world of its own: the parts run side by side)
        jobs = [(f"story {seed}", *cinema_fuzz.story(seed), {}) for seed in range(1, made + 1)]
        jobs += [(f"pair {number}", *each, {rule: True for rule in cinema_fuzz.UNSURE})
                 for number, each in enumerate(cinema_fuzz.pairs()) if number % pairs == 0]
        for name, steps, settings, mute in jobs[part::parts]:
            found = cinema_fuzz.run(steps, settings, {"mute": mute, "rate": 60}, alone)
            out.passed += not found
            if found:
                out.failed.append(f"{name}, {settings}: {found['rule']}, {found['text']} (step {found['step']} {found['act']}) in {steps}")
    run.__name__ = "stories"
    return run


def global_names(code):
    """The globals a compiled file reads and writes, in its functions too: from Lua 5.1's bytecode."""
    at, reads, writes = 12, set(), set()
    size_t = code[8]

    def number(size):
        nonlocal at
        at += size
        return int.from_bytes(code[at - size:at], "little")

    def text():
        nonlocal at
        size = number(size_t)
        at += size
        return code[at - size:at - 1].decode("utf-8", "replace") if size else None

    def function():
        nonlocal at
        text()
        at += 8 + 4
        lines = struct.unpack_from(f"<{number(4)}I", code, at)
        at += 4 * len(lines)
        constants = []
        for _ in range(number(4)):
            kind = number(1)
            if kind == 4:
                constants.append(text())
            else:
                at += {0: 0, 1: 1, 3: 8}[kind]
                constants.append(None)
        for line in lines:
            if line & 63 in (5, 7):  # GETGLOBAL, SETGLOBAL
                (reads if line & 63 == 5 else writes).add(constants[line >> 14])
        for _ in range(number(4)):
            function()
        count = number(4)
        at += 4 * count
        for _ in range(number(4)):
            text()
            at += 8
        for _ in range(number(4)):
            text()
    function()
    return reads, writes


def check_files(out):
    lua = LuaRuntime(unpack_returned_tuples=True, encoding=None)
    dump = lua.eval(b"function(path) return string.dump(assert(loadfile(path))) end")
    known = {name.decode() for name in lua.globals().keys()} | WRITES
    known |= set(open(os.path.join(HERE, "game_names.txt"), encoding="utf-8").read().split())
    for path in files():
        reads, writes = global_names(dump(path.encode()))
        out.failed += [f"{path} writes the global {name}" for name in sorted(writes - WRITES)]
        out.failed += [f"{path} reads {name}: not in game_names.txt" for name in sorted(reads - known)]
        for number, line in enumerate(open(path, encoding="utf-8"), 1):
            # (a translation pairs the English with its text on one line: those may be longer)
            if len(line) > 141 and not path.startswith("Locales/"):
                out.failed.append(f"{path}:{number} is {len(line)} long")
            if "—" in line:
                out.failed.append(f"{path}:{number} has a long dash")


def modules(out):
    """Core.lua knows every module our files make: without one of them it asks for a restart of the game."""
    made = {name for path in files() for name in re.findall(r"^BS\.([A-Z][a-z]\w*) = \{\}", open(path, encoding="utf-8").read(), re.M)}
    known = set(re.findall(r'"(\w+)"', re.search(r"for _, name in ipairs\(\{(.*?)\}\) do\n    if not BS\[name\]", open("Core.lua", encoding="utf-8").read(), re.S).group(1)))
    out.failed += [f"Core.lua doesn't ask for a restart without {name}" for name in sorted(made - known - {"Utils", "Locale"})]
    out.failed += [f"Core.lua asks for {name}, which no file makes" for name in sorted(known - made)]
    out.passed += len(known)


def locales(out):
    out.failed += locale_keys.check()
    ready = re.search(r"^Locale\.Ready = (\w+)", open("Locales/Locales.lua", encoding="utf-8").read(), re.M)
    if ready and ready.group(1) == "true" and len(glob.glob("Locales/*.lua")) < 12:
        out.failed.append("Locale.Ready, but not every language is there")


def release(out):
    """The TOC's version is the changelog's newest."""
    toc = re.search(r"^## Version: (\S+)", open("BiomeSynergy.toc", encoding="utf-8").read(), re.M).group(1)
    log = re.search(r"^# Biome Synergy (\S+)", open("CHANGELOG.md", encoding="utf-8").read(), re.M).group(1)
    if toc != log:
        out.failed.append(f"the TOC says {toc}, the changelog {log}")
    news = re.search(r'^News\.VERSION = "(\S+)"', open("News.lua", encoding="utf-8").read(), re.M).group(1)
    if f"# Biome Synergy {news}\n" not in open("CHANGELOG.md", encoding="utf-8").read():
        out.failed.append(f"What's new tells of {news}, which the changelog doesn't know")


class Outcome:
    def __init__(self):
        self.failed, self.passed = [], 0


def run(part):
    out = Outcome()
    try:
        part(out)
    except Exception as error:  # noqa: BLE001
        out.failed.append(f"{part.__name__}: {error}")
    return out


def main():
    # (the longest first: they run side by side, and the last one to end is the time it takes)
    parts = [edges(part, 4) for part in range(4)]
    parts += [languages(*two) for two in (("deDE", "esES"), ("esMX", "frFR"), ("itIT", "koKR"), ("ptBR", "ruRU"), ("enUS", "ukUA"), ("zhCN", "zhTW"))]
    parts += [smoke, check_files, modules, locales, release]
    wanted = sys.argv[1:]
    more = [int(word) for word in wanted if word.isdigit()]
    parts += [monkeys(1 + each * (more[0] // 4), more[0] // 4) for each in range(4)] if more else [monkeys(1, 15), monkeys(16, 15), monkeys(31, 15)]
    parts += [stories(each, 5) for each in range(5)]
    wanted = [word for word in wanted if not word.isdigit()]
    if wanted:
        parts = [part for part in parts if part.__name__.replace("check_", "") in wanted]
    cinema_fuzz.quietly()
    with ThreadPoolExecutor(8) as pool:
        outcomes = list(pool.map(run, parts))
    failed = [line for out in outcomes for line in out.failed]
    for line in failed:
        print("FAIL", line)
    print(sum(out.passed for out in outcomes), "checks passed" if not failed else f"checks passed, {len(failed)} FAILED")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
