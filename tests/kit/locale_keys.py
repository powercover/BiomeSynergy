"""The addon's translation keys (its English text), and a check of every locale file against them.

python locale_keys.py            list the keys, by the file they come from
python locale_keys.py --check    check Locales/*.lua: missing and unknown keys, placeholders, color codes

suite.py runs the check, and also fails when the addon asks in the smoke test for a text this list doesn't know
(a text reached through a table nobody listed here).
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))

STRING = r'"((?:[^"\\]|\\.)*)"'


def unescape(text):
    return text.encode("utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8")


def block(source, start):
    """The text of a table from the line that starts it to its closing brace."""
    at = source.index(start)
    depth, index = 0, source.index("{", at)
    for index in range(index, len(source)):
        depth += {"{": 1, "}": -1}.get(source[index], 0)
        if depth == 0:
            return source[at:index + 1]
    raise ValueError(start)


# Texts kept in tables and translated where they're shown (L[item.name] and the like): the file, where the table
# starts, and which of its strings are text (the rest are keys, files and colors).
def table_keys(read):
    keys = []
    settings, preview = read("Settings.lua"), read("SettingsPreview.lua")
    # name = "text" pairs
    for source, start in ((settings, "local THINGS = {"), (read("Core.lua"), "local LANDS = {"), (read("Synergy.lua"), "local LINES = {"),
                          (read("Items.lua"), "BS.EFFECTS = {"), (read("ItemTip.lua"), "local HEADINGS = {")):
        keys += re.findall(r'\w+ = ' + STRING, block(source, start))
    keys += re.findall(r'name = ' + STRING, block(read("Place.lua"), "Place.INFO = {"))
    # { "key", "text" } pairs
    sound = read("Sound.lua")
    for source, start in ((sound, "Sound.LIST = {"), (sound, "Sound.CHANNELS = {"), (settings, "local MODES = {")):
        keys += re.findall(r'\{ "[^"]+", ' + STRING + r' \}', block(source, start))
    keys.append("None")  # (Sound.Name: no sound)
    # every string
    keys += re.findall(STRING, block(read("Minimap.lua"), "local ACTIONS = {"))
    keys += re.findall(STRING, block(settings, 'for _, text in ipairs({ "Zone card"'))
    # the live picture's biomes to try: { "text", { ... } }
    keys += re.findall(r'\{ ' + STRING + r', \{', block(settings, "local TRY = {"))
    # the sketches: where, and the caption
    sketches = block(preview, "local SKETCHES = {")
    keys += re.findall(r'Where\(' + STRING + r'\)', sketches)
    keys += re.findall(r'Where\("[^"]*"\), ' + STRING, sketches.replace("\n        ", " "))
    return keys


def code_keys():
    def read(name):
        return open(os.path.join(ROOT, name), encoding="utf-8").read()

    keys = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "*.lua"))):
        name = os.path.basename(path)
        for match in re.finditer(r'\bL\[' + STRING + r'\]', read(name)):
            keys.setdefault(unescape(match.group(1)), name)
    for key in table_keys(read):
        keys.setdefault(unescape(key), "(tables)")
    return keys


def placeholders(text):
    return sorted(re.findall(r"%[-+#0]*\d*(?:\.\d+)?[sdifx]|%%", text))  # (no space flag: "100% is" is words)


def color_codes(text):
    return (len(re.findall(r"\|c[0-9a-fA-F]{8}", text)), text.count("|r"), text.count("\n"))


def locale_strings(path):
    source = open(path, encoding="utf-8").read()
    pairs = re.findall(r'^\s*\[' + STRING + r'\]\s*=\s*' + STRING + r',', source, re.M)
    return {unescape(key): unescape(value) for key, value in pairs}, source


def check():
    """Problems in the locale files, as lines."""
    keys, problems = code_keys(), []
    for path in sorted(glob.glob(os.path.join(ROOT, "Locales", "*.lua"))):
        name = os.path.basename(path)
        if name == "Locales.lua":
            continue
        strings, source = locale_strings(path)
        code = name[:-4]
        if f'Register("{code}"' not in source:
            problems.append(f"{name}: doesn't register {code}")
        for key in sorted(set(keys) - set(strings)):
            problems.append(f"{name}: missing {key!r}")
        for key in sorted(set(strings) - set(keys)):
            problems.append(f"{name}: not the addon's text {key!r}")
        for key, value in strings.items():
            if key not in keys:
                continue
            if not value.strip():
                problems.append(f"{name}: empty {key!r}")
            if placeholders(key) != placeholders(value):
                problems.append(f"{name}: placeholders differ in {key!r}")
            if color_codes(key) != color_codes(value):
                problems.append(f"{name}: color codes or lines differ in {key!r}")
    return problems


if __name__ == "__main__":
    if "--check" in sys.argv:
        found = check()
        print("\n".join(found) or "all locale files complete")
        sys.exit(1 if found else 0)
    by_file = {}
    for key, name in code_keys().items():
        by_file.setdefault(name, []).append(key)
    for name in sorted(by_file):
        print(f"-- {name}")
        for key in by_file[name]:
            print(f"    {key}")
    print(f"{sum(len(v) for v in by_file.values())} keys")
