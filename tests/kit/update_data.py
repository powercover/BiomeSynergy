"""Brings the addon's data up to a game build, from the client's own tables (read from wago.tools).

python update_data.py            the newest live WoW Forever build: rewrites Areas.lua, and lists the gear that's
                                 new, changed or gone since the last look, and any number that doesn't add up
python update_data.py --accept   the same, and remembers this gear as seen (after Items.lua was brought up to date)
python update_data.py --build X  another build, a beta's for a look ahead (Areas.lua is left alone)
python update_data.py names      the places' names in the game's languages, for the tests (area_names.lua)

Places need nobody: the client has a list of areas for each biome. Gear is only reported: what an item gives
is written in words for players, so a person decides how the card says it, in Items.lua.
"""
import csv
import io
import json
import os
import re
import sys
import urllib.request
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor

from lupa.lua51 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
CACHE = os.path.join(HERE, "db")
SEEN = os.path.join(HERE, "gear_seen.json")
SITE = "https://wago.tools/"
PRODUCT = "wowf"
TABLES = ("SpellCastingRequirements", "AreaGroupMember", "AreaTable", "Spell", "SpellEffect", "ItemEffect", "ItemXItemEffect",
          "ItemSparse", "ItemSet", "ItemSetSpell", "Map", "UiMap", "UiMapAssignment", "MapDifficulty", "ContentTuning", "LFGDungeons")
# The area groups behind the biomes, in the order the addon names them, and those of single places.
BIOMES = (("forest", 9161), ("mountain", 9165), ("snow", 9164), ("desert", 9097), ("waste", 9163), ("marsh", 9162),
          ("haunted", 9202), ("cave", 9324), ("volcanic", 9203), ("city", 9326))
LANGUAGES = ("enUS", "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW")
PLACES = (6601, 8217, 9071, 9073, 9081, 9227, 9237, 9253, 9337, 9338)
# The world map's continents, and what's out in them though that map has no page for it: Blackrock Mountain, the Gates of
# Ahn'Qiraj. (Gilneas has none either: nobody gets there.)
CONTINENTS = {"1414": "kalimdor", "1415": "eastern"}
UNMAPPED = {25: "eastern", 3478: "kalimdor"}
WORDS = re.compile(r"((Forest|Grassland|Mountainous|Snowy|Desert|Wasteland|Marsh|Swamp|Haunted|Cavernous|Underground|Volcanic|"
                   r"Strongholds?|Cities)\b.{0,60}\bareas?\b|in swamps|\bat night\b|during the (day|night)|in or on water|"
                   r"Strongholds and Cities|swim speed (increased )?by|breathe? (underwater|water)|underwater breath|water breathing)", re.I)
# Season of Discovery's items are still in the tables, and nobody can get them.
LEFTOVER = range(190000, 248000)
WORN = set(range(1, 24)) | {25, 26, 28}


def fetch(path):
    ask = urllib.request.Request(SITE + path, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(ask, timeout=60) as answer:
        return answer.read()


def newest():
    builds = json.loads(fetch("api/builds"))[PRODUCT]
    return max((b["version"] for b in builds), key=lambda v: [int(part) for part in v.split(".")])


def tables(build):
    folder = os.path.join(CACHE, build)
    os.makedirs(folder, exist_ok=True)

    def one(name):
        path = os.path.join(folder, name + ".csv")
        if not os.path.isfile(path):
            data = fetch(f"db2/{name}/csv?build={build}")
            if b"ID" not in data.split(b"\n", 1)[0].strip().split(b","):  # (an answer of another kind: a page, an error)
                raise SystemExit(f"{name}: not a table")
            with open(path, "wb") as f:
                f.write(data)
        with open(path, encoding="utf-8", newline="") as f:
            return name, list(csv.DictReader(f))
    with ThreadPoolExecutor(5) as pool:
        return dict(pool.map(one, TABLES))


# --- places --------------------------------------------------------------------------------------

def instances(db, table, biomes):
    """Dungeons, raids and battlegrounds: the game's number for each, to its area. By number, as the name the game
    gives inside can be another than the area's ("Sunken Temple" is "The Temple of Atal'Hakkar"). Some have no area
    of their own in the table: for those, the one on their map that's called the same."""
    def plain(name):
        return re.sub(r"^the ", "", name.lower())
    found = {}
    for row in db["Map"]:
        number, own = int(row["ID"]), int(row["AreaTableID"])
        if row["InstanceType"] == "0":
            continue
        same = [area for area, r in table.items() if int(r["ContinentID"]) == number and int(r["ParentAreaID"]) == 0
                and area in biomes and plain(r["AreaName_lang"]) == plain(row["MapName_lang"])]
        if own in biomes:
            found[number] = own
        elif len(same) == 1:
            found[number] = same[0]
    return found


def world(db, table, biomes, parents, inside):
    """Where a player can go, by kind, and the level a dungeon is from: what an item's tooltip lists (ItemTip.lua). A zone counts
    if the world map has it (the tables also have copies for holidays, and lands nobody can enter); a dungeon if it has a level,
    its map's or the group finder's (the two agree where both have one); a part of a zone always: it's listed where the zone
    itself isn't."""
    def plain(name):
        return re.sub(r"^the ", "", name.lower())
    tuning = {row["ID"]: int(float(row["MinLevelSquish"] or 0)) for row in db["ContentTuning"]}
    finder = {plain(row["Name_lang"]): tuning.get(row["ContentTuningID"], 0) for row in db["LFGDungeons"]}
    levels, kinds = {}, {key: [] for key in ("raids", "dungeons", "battlegrounds", "kalimdor", "eastern", "places")}
    for row in db["MapDifficulty"]:
        if tuning.get(row["ContentTuningID"]):
            levels.setdefault(int(row["MapID"]), tuning[row["ContentTuningID"]])
    maps = {int(row["ID"]): row for row in db["Map"]}
    left = []
    for number, area in inside.items():
        kind, name = {"1": "dungeons", "2": "raids", "3": "battlegrounds"}.get(maps[number]["InstanceType"]), maps[number]["MapName_lang"]
        if kind == "dungeons" and number not in levels and finder.get(plain(name)):
            levels[number] = finder[plain(name)]
        if kind == "dungeons" and number not in levels:
            left.append(name)
        elif kind:
            kinds[kind].append(area)
    pages = {row["ID"]: row for row in db["UiMap"]}
    lands = {}
    for row in db["UiMapAssignment"]:
        page = pages.get(row["UiMapID"])
        if page and page["Type"] == "3" and int(row["AreaID"]):
            lands.setdefault(int(row["AreaID"]), CONTINENTS.get(page["ParentUiMapID"], "places"))
    lands.update(UNMAPPED)
    instances = set(inside.values())
    for area in biomes:
        if area in instances:
            continue
        if area in lands:
            kinds[lands[area]].append(area)
        elif area in parents and (parents[area] in lands):
            kinds["places"].append(area)
        elif area not in parents:
            left.append(table[area]["AreaName_lang"])
    names = {area: table[area]["AreaName_lang"] for area in table}
    level = {inside[number]: value for number, value in levels.items() if number in inside and inside[number] in kinds["dungeons"]}
    for key, found in kinds.items():
        found.sort(key=lambda area: (level.get(area, 0), names[area]))
    print("  left out of the world:", ", ".join(sorted(left)))
    return kinds, level


def areas(db, build):
    members = defaultdict(list)
    for row in db["AreaGroupMember"]:
        members[int(row["AreaGroupID"])].append(int(row["AreaID"]))
    table = {int(row["ID"]): row for row in db["AreaTable"]}
    biomes, parents = defaultdict(list), {}
    for biome, group in BIOMES:
        if not members[group]:
            raise SystemExit(f"the {biome} group {group} is gone: Areas.lua is left as it is")
        for area in members[group]:
            if area in table and biome not in biomes[area]:
                biomes[area].append(biome)
    for area in list(biomes) + [a for group in PLACES for a in members[group]]:
        parent = int(table[area]["ParentAreaID"]) if area in table else 0
        if parent:
            parents[area] = parent
    out = ["local _, BS = ...", "",
           "-- Which biomes each place counts as, by the game's own area IDs: written by tests/kit/update_data.py from",
           "-- the client's area groups, the lists its biome items check.", f'BS.AREAS_BUILD = "{build}"', "", "BS.AREAS = {"]
    out += [f'    [{area}] = "{" ".join(biomes[area])}",' for area in sorted(biomes)]
    out += ["}", "", "-- Places inside a place that count by themselves: the bigger place they are in.", "BS.AREA_PARENT = {"]
    out += [f"    [{area}] = {parents[area]}," for area in sorted(parents)]
    inside = instances(db, table, biomes)
    out += ["}", "", "-- Dungeons, raids and battlegrounds: the game's number for each (GetInstanceInfo), to its area.", "BS.INSTANCES = {"]
    out += [f"    [{number}] = {inside[number]}," for number in sorted(inside)]
    kinds, level = world(db, table, biomes, parents, inside)
    out += ["}", "", "-- Where a player can go, by kind, as an item's tooltip lists it (ItemTip.lua): `places` are towns in a zone and isles.",
            "BS.WORLD = {"]
    for key, found in kinds.items():
        out += [f"    {key} = {{"] + ["        " + " ".join(f"{area}," for area in found[at:at + 16]) for at in range(0, len(found), 16)] + ["    },"]
    out += ["}", "", "-- The level each dungeon is from.", "BS.LEVELS = {"]
    out += [f"    [{area}] = {level[area]}," for area in sorted(level)]
    out += ["}", "", "-- Places some gear names one by one, by the group its spell checks.", "BS.PLACES = {"]
    out += [f"    [{group}] = {{ {', '.join(str(a) for a in members[group])} }}," for group in PLACES]
    names = {area: table[area]["AreaName_lang"] for area in table}
    return "\n".join(out + ["}", ""]), biomes, names


# --- gear ----------------------------------------------------------------------------------------

def gear(db, groups):
    """Every worn item and set bonus whose spells speak of a biome, the night, the day or water, or work only in
    certain places: { key: { name, text, numbers } }."""
    text = {int(r["ID"]): (r["Description_lang"] or "").replace("\r", "").strip() for r in db["Spell"]}
    points = defaultdict(list)
    for row in db["SpellEffect"]:
        points[int(row["SpellID"])].append(float(row["EffectBasePointsF"]))
    bound = {int(r["SpellID"]): int(r["RequiredAreasID"]) for r in db["SpellCastingRequirements"] if int(r["RequiredAreasID"])}
    effects = {int(r["ID"]): int(r["SpellID"]) for r in db["ItemEffect"]}
    spells = defaultdict(list)
    for row in db["ItemXItemEffect"]:
        if int(row["ItemEffectID"]) in effects:
            spells[int(row["ItemID"])].append(effects[int(row["ItemEffectID"])])
    sparse = {int(r["ID"]): r for r in db["ItemSparse"]}

    def entry(name, own):
        related = set(own)
        for spell in own:
            related |= {int(other) for other in re.findall(r"\$(\d{4,})", text.get(spell, ""))}
        return {"name": name, "text": " / ".join(text.get(s, "") for s in own if text.get(s)),
                "numbers": {str(s): points[s] for s in sorted(related) if points[s]}}

    def speaks(own):
        return any(WORDS.search(text.get(s, "")) or bound.get(s) in groups for s in own)
    found = {}
    for item, own in spells.items():
        row = sparse.get(item)
        # (some items' names are only sent by the server: they have no row, and may be worn)
        if speaks(own) and item not in LEFTOVER and (row is None or int(row["InventoryType"]) in WORN):
            found[str(item)] = entry(row["Display_lang"] if row else "", sorted(own))
    sets = {int(r["ID"]): r for r in db["ItemSet"]}
    for row in db["ItemSetSpell"]:
        if speaks([int(row["SpellID"])]) and int(row["ItemSetID"]) in sets:
            whole = sets[int(row["ItemSetID"])]
            pieces = [whole[f"ItemID_{i}"] for i in range(17) if whole.get(f"ItemID_{i}", "0") != "0"]
            found[f"set {row['ItemSetID']} ({row['Threshold']})"] = dict(
                entry(whole["Name_lang"], [int(row["SpellID"])]), pieces=pieces)
    return found


def listed():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("BS = {}")
    lua.eval("function(path) assert(loadfile(path))('BiomeSynergy', BS) end")(os.path.join(ROOT, "Items.lua"))
    items = lua.globals().BS
    return items.ITEMS, items.SETS


def adds_up(entry, data, aura):
    """Whether the numbers in Items.lua can be made from the client's."""
    base = {abs(p) for values in entry["numbers"].values() for p in values} | {abs(p) for p in aura}
    base |= {round(p / 5, 2) for p in base} | {p / 14 for p in base}
    makes = {round(x, 2) for p in base for x in (p, 2 * p, 3 * p)} | {round(p + q, 2) for p in base for q in base}
    return all(value is None or round(value, 2) in makes for value in (data["a"], data["b"], data["a2"], data["b2"]))


def spoken(build):
    """The names of the places the addon knows, and of the continents, in every language of the game: into area_names.lua."""
    lua = LuaRuntime()
    lua.execute("BS = {}")
    lua.eval("function(path) assert(loadfile(path))('BiomeSynergy', BS) end")(os.path.join(ROOT, "Areas.lua"))
    known = lua.globals().BS
    places = set(known.AREAS) | set(known.AREA_PARENT.values()) | {area for group in known.PLACES.values() for area in group.values()}

    def one(language):
        def table(name):
            return csv.DictReader(io.StringIO(fetch(f"db2/{name}/csv?build={build}&locale={language}").decode("utf-8")))
        found = {int(row["ID"]): row["AreaName_lang"] for row in table("AreaTable") if int(row["ID"]) in places}
        return language, found, {row["ID"]: row["Name_lang"] for row in table("UiMap") if row["ID"] in CONTINENTS}
    out = ["-- What the game calls its places, in each of its languages: written by update_data.py (names), for the tests.", "Mock.NAMES = {"]
    with ThreadPoolExecutor(5) as pool:
        for language, found, maps in pool.map(one, LANGUAGES):
            out += [f"    {language} = {{"] + [f"        [{area}] = {json.dumps(found[area], ensure_ascii=False)}," for area in sorted(found)]
            out += ["        maps = { " + ", ".join(f"[{number}] = {json.dumps(maps[number], ensure_ascii=False)}" for number in sorted(maps)) + " },", "    },"]
            print(" ", language, len(found), "names")
    with open(os.path.join(HERE, "area_names.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out + ["}", ""]))


def main():
    args = sys.argv[1:]
    build = args[args.index("--build") + 1] if "--build" in args else newest()
    print("build", build)
    if "names" in args:
        spoken(build)
        return
    db = tables(build)
    source, biomes, names = areas(db, build)
    path = os.path.join(ROOT, "Areas.lua")
    old = dict(re.findall(r'^    \[(\d+)\] = "([a-z ]+)"', open(path, encoding="utf-8").read(), re.M))
    new = {str(area): " ".join(words) for area, words in biomes.items()}
    for area in sorted(set(old) | set(new), key=int):
        if old.get(area) != new.get(area):
            print(f"  place {area} {names.get(int(area), '?')}: {old.get(area, 'nothing')} -> {new.get(area, 'nothing')}")
    if "--build" not in args:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(source)
    print(len(new), "places")

    found = gear(db, {group for _, group in BIOMES} | set(PLACES))
    seen = json.load(open(SEEN, encoding="utf-8")) if os.path.isfile(SEEN) else {}
    for key in sorted(set(found) | set(seen)):
        if key not in seen:
            print(f"  NEW {key} {found[key]['name']}: {found[key]['text'][:200]}")
        elif key not in found:
            print(f"  GONE {key} {seen[key]['name']}")
        elif found[key] != seen[key]:
            print(f"  CHANGED {key} {found[key]['name']}: {seen[key]['numbers']} -> {found[key]['numbers']} {found[key]['text'][:200]}")
    items, _ = listed()
    points = defaultdict(list)
    for row in db["SpellEffect"]:
        points[int(row["SpellID"])].append(float(row["EffectBasePointsF"]))
    for item, data in items.items():
        if str(item) not in found:
            if item not in LEFTOVER:
                print(f"  Items.lua has {item}, and the tables don't speak of it")
        elif not adds_up(found[str(item)], data, points[data["aura"]] if data["aura"] else []):
            print(f"  Items.lua's numbers for {item} don't add up: {found[str(item)]['numbers']} {found[str(item)]['text'][:120]}")
    missing = [key for key in found if key.isdigit() and int(key) not in set(items)]
    for key in sorted(missing, key=int):
        print(f"  not in Items.lua: {key} {found[key]['name']}: {found[key]['text'][:200]}")
    print(len(found), "items and set bonuses in the tables,", len(set(items)), "items in Items.lua")
    if "--accept" in args:
        with open(SEEN, "w", encoding="utf-8", newline="\n") as f:
            json.dump(found, f, indent=1, sort_keys=True, ensure_ascii=False)
            f.write("\n")
        print("remembered")


if __name__ == "__main__":
    main()
