"""The cinema under a player who does anything: random stories on cinema_fuzz.lua's rules, each failure shortened.

python cinema_fuzz.py 1 400              seeds 1 to 400
python cinema_fuzz.py 1 400 --mute "a rule" --mute "another"
python cinema_fuzz.py --pairs 0 3        every event right after every other, from every stage: the first of 3 parts
python cinema_fuzz.py --play "[('taxi', True, {'w': 8}), ...]" --set "{'cardFade': True}" --trace 0.1
        --cinema FILE  --card FILE  --core FILE     another version of these
"""
import argparse
import ast
import collections
import os
import random
import sys
import time
from concurrent.futures import ProcessPoolExecutor

from lupa.lua51 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
WAITS = [(0.02, 0.1)] * 5 + [(0.1, 0.7)] * 6 + [(0.7, 3)] * 6 + [(3, 6)] * 3 + [(6, 10)] * 3 + [(21, 35)] * 1
WORLD = {}


def lua_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if value is None:
        return "nil"
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, dict):
        return "{ " + ", ".join(f"[{lua_value(k)}] = {lua_value(v)}" for k, v in value.items()) + " }"
    if isinstance(value, (list, tuple)):
        return "{ " + ", ".join(lua_value(v) for v in value) + " }"
    return '"' + str(value) + '"'


def lua_step(step):
    *args, more = step
    return "{ " + ", ".join(lua_value(a) for a in args) + f", w = {more['w']!r} }}"


def world(swap):
    """The runtime of this process: one for each set of files."""
    key = tuple(sorted(swap.items()))
    if key not in WORLD:
        os.chdir(ROOT)
        lua = LuaRuntime(unpack_returned_tuples=True)
        lua.execute("PyClock = function() return 0 end")  # (every job in one frame: the same story always runs the same way)
        for part in ("mock_wow.lua", "cinema_fuzz.lua"):
            lua.execute(open(os.path.join(HERE, part), encoding="utf-8").read())
        lua.execute("local real = loadfile\n"
                    "SWAP = {}\nfunction loadfile(path) return real(SWAP[path] or path) end")
        for name, path in swap.items():
            lua.globals().SWAP[name] = path
        WORLD[key] = lua
    return WORLD[key]


def run(steps, settings, options, swap):
    lua = world(swap)
    code = ("return FUZZ.Run({ " + ", ".join(lua_step(s) for s in steps) + " }, " + lua_value(settings) + ", " + lua_value(options) + ")")
    found = lua.execute(code)
    if found is None:
        return None
    return {"rule": found["rule"], "text": found["text"], "step": found["step"], "act": found["act"], "time": round(found["time"], 2)}


def story(seed, together=False):
    """A made-up story and its settings. `together`: now and then two things in one frame, which the tester can misread."""
    rnd = random.Random(seed)
    settings = {}
    if rnd.random() < 0.12:
        settings["flights"] = False
    if rnd.random() < 0.3:
        settings["flightEnds"] = True
    kind = rnd.random()
    if kind < 0.25:
        pass
    elif kind < 0.45:
        settings["cardBars"] = True
    elif kind < 0.62:
        settings["cardFade"] = True
    else:
        settings["cardBars"] = settings["cardFade"] = True
    if rnd.random() < 0.3:
        settings["cinemaCombat"] = True
    if rnd.random() < 0.15:
        settings["fights"] = False
    if rnd.random() < 0.2:
        settings["uiFade"] = rnd.choice([0, 0.5, 0.75])
    settings["cardTime"] = rnd.choice([3, 7, 7, 14])
    air = rnd.choice([0.3, 1, 3])  # how much of it is in the air
    tour = False
    steps, taxi, down, open_, asked, typing, tip, fight, inside, hidden, edit, boss = [], False, False, set(), set(), False, False, False, False, False, False, False
    odd = rnd.random()

    def place():
        where = rnd.choice(["world", "ui"])
        return ("move", where, rnd.randrange(50, 1300), rnd.randrange(50, 700))
    for _ in range(rnd.choice([3, 5, 8, 12, 20, 30])):
        choices = [("go", 14), ("move", 10), ("wait", 5), ("key", 5), ("press", 8), ("click", 5), ("tremble", 1), ("win", 6), ("ask", 5),
                   ("focus", 4), ("tip", 6), ("esc", 4), ("altz", 3), ("fight", 5), ("pad", 1), ("zoom", 2), ("place", 5)]
        choices.append(("taxi", 9 * air if not taxi else 5))
        if odd < 0.35:
            choices += [("set", 4), ("edit", 2), ("tour", 1), ("reset", 0.5)]
        elif odd < 0.55:
            choices += [("other", 6)]
        elif odd < 0.75:
            choices += [("load", 4), ("inside", 5), ("reload", 3), ("boss", 3)]
        if down:
            choices.append(("release", 40))
        if typing:
            choices += [("letter", 15), ("focus", 15)]
        if open_:
            choices.append(("close", 20))
        if asked:
            choices.append(("answer", 20))
        if hidden:
            choices = [("altz", 20), ("fight", 5), ("go", 5), ("wait", 5), ("taxi", 4)]
        if fight:
            choices.append(("fight", 25))
        act = rnd.choices([c[0] for c in choices], [c[1] for c in choices])[0]
        if act == "go":
            step = ("go", rnd.randrange(1, 7)) if rnd.random() < 0.85 else ("go", 1, "Everlook")
        elif act == "move":
            step = place()
        elif act == "press":
            if down:
                continue
            down = True
            step = ("press", rnd.choice("LLR"), rnd.random() < 0.5)
        elif act == "release":
            down = False
            step = ("release",)
        elif act == "win":
            name = rnd.choice("CCBSG")
            open_.add(name)
            step = ("win", name, True, rnd.choice(["key", "self"]))
        elif act == "close":
            name = rnd.choice(sorted(open_))
            open_.discard(name)
            step = ("win", name, False, rnd.choice(["key", "self"]))
        elif act == "ask":
            name = rnd.choice(["dialog", "ready", "roll"])
            asked.add(name)
            step = ("ask", name, True)
        elif act == "answer":
            name = rnd.choice(sorted(asked))
            asked.discard(name)
            step = ("ask", name, False)
        elif act == "focus":
            typing = not typing
            step = ("focus", typing)
        elif act == "tip":
            tip = not tip
            step = ("tip", tip)
        elif act == "taxi":
            taxi = not taxi
            step = ("taxi", taxi, rnd.random() < 0.1, rnd.random() < 0.4)
        elif act == "altz":
            hidden = not hidden
            step = ("altz", rnd.random() < 0.5)
        elif act == "fight":
            fight = not fight
            step = ("fight",) if fight else ("peace",)
        elif act == "boss":
            boss = not boss
            step = ("boss", boss)
        elif act == "inside":
            inside = not inside
            step = ("enter", rnd.randrange(1, 4), rnd.choice([0.1, 1, 3]), rnd.random() < 0.2) if inside else ("leave", rnd.randrange(1, 7), 1)
            if inside:
                taxi = False
        elif act == "load":
            step = ("load", rnd.randrange(1, 7), rnd.choice([0.1, 1, 3]))
        elif act == "set":
            key = rnd.choice(["cardBars", "cardFade", "flights", "flightEnds", "cinemaCombat"])
            step = ("set", key, rnd.random() < 0.6)
        elif act == "edit":
            edit = not edit
            step = ("edit", edit)
        elif act == "tour":
            tour = not tour
            step = ("tour", tour)
        elif act == "other":
            step = ("other", rnd.choice([1, 1, 0.8, 0.5, 0.1]))
        else:
            step = (act,)
        steps.append(step + ({"w": 0 if together and rnd.random() < 0.2 else round(rnd.uniform(*rnd.choice(WAITS)), 2)},))
        if act == "ask" and rnd.random() < 0.04:
            steps[-1][-1]["w"] = 128.0
    return steps, settings


# --- every event right after every other ---------------------------------------------------------------------

def w(*step, wait=0.02):
    return step + ({"w": wait},)


UP, DOWN = w("taxi", True, False, True, wait=9), ("taxi", False, False, True)
STAGES = {  # what goes on as they come
    "nothing": [],
    "a card comes": [w("go", 1, wait=0.35)],
    "a card's cinema": [w("go", 1, wait=2)],
    "a card leaves": [w("go", 1, wait=7.6)],
    "a card's cinema, ended": [w("go", 1, wait=2), w("move", "ui", 900, 500, wait=0.1), w("click", wait=0.05)],
    "just aloft": [w("taxi", True, False, True, wait=1)],
    "a flight's cinema comes": [w("taxi", True, False, True, wait=4.8)],
    "a flight's cinema": [UP],
    "a flight's cinema, back": [UP, w("key", wait=0.15)],
    "a card in the air": [UP, w("go", 1, wait=1)],
    "landing": [UP, w(*DOWN, wait=0.4)],
    "a flight ended": [UP, w("esc", wait=0.3)],
    "aloft with a card's cinema": [w("go", 1, wait=1.5), w("taxi", True, False, True, wait=0.4)],
    "faded in a fight's end": [w("go", 1, wait=1), w("fight", wait=0.5), w("peace", wait=0.1)],
}
EVENTS = [("go", 3), ("place",), ("taxi", True, False, True), DOWN, ("taxi", True), ("taxi", False), ("key",), ("move", "ui", 700, 300), ("click",),
          ("press", "R"), ("release",), ("win", "C", True, "self"), ("win", "G", True, "self"), ("win", "G", False, "self"), ("ask", "dialog", True),
          ("focus", True), ("tip", True), ("esc",), ("altz", False), ("fight",), ("peace",), ("boss", True), ("enter", 2, 0.1, True), ("load", 4, 0.1),
          ("set", "cardFade", False), ("set", "flights", False), ("edit", True), ("edit", False), ("other", 0.5), ("reload",), ("reset",)]
CHOSEN = [{"cardBars": True, "cardFade": True}, {}, {"cardFade": True, "flightEnds": True}, {"cardBars": True, "cinemaCombat": True}]
# (what the tester can't tell as two things come in one frame: which of them was seen)
UNSURE = ["a deed in the air ignored", "a deed on the ground ignored", "a quiet flight isn't faded", "a quiet flight has no bars",
          "a flight's cinema ended by nothing", "Escape opens the menu in a flight's cinema", "Escape opens the menu over a card's cinema",
          "a flight not noticed", "it comes back for nothing as you take off", "the bars are there after the card's cinema ended",
          "the flight's cinema ended, and the interface isn't whole", "the flight's cinema ended, and the bars stay", "the bars stay after a deed",
          "it goes away again as you land", "looking around before it begins ends the flight's cinema", "another addon's level is lost"]


def pairs():
    count = 0
    for stage, before in STAGES.items():
        for first in EVENTS:
            for second in EVENTS:
                for gap in (0, 0.02, 0.25):
                    count += 1
                    yield before + [first + ({"w": gap},), second + ({"w": 1.0},)], CHOSEN[(count + count // 97) % len(CHOSEN)]


def pair(job):
    number, steps, settings, options, swap = job
    return number, steps, settings, run(steps, settings, options, swap), {}


def shorten(steps, settings, found, options, swap, budget):
    """The shortest story found that breaks the same rule."""
    end = time.time() + budget

    def breaks(some, chosen):
        if time.time() > end:
            return None
        again = run(some, chosen, options, swap)
        return again if again and again["rule"] == found["rule"] else None
    if isinstance(found["step"], (int, float)):
        steps = steps[:int(found["step"])]
        options = dict(options, short=True)
        if not breaks(steps, settings):
            options = dict(options, short=False)
    changed = True
    while changed and time.time() < end:
        changed = False
        size = max(1, len(steps) // 2)
        while size >= 1:
            at = 0
            while at < len(steps):
                fewer = steps[:at] + steps[at + size:]
                again = breaks(fewer, settings)
                if again:
                    steps, found, changed = fewer, again, True
                else:
                    at += size
            size //= 2
        for key in list(settings):
            fewer = {k: v for k, v in settings.items() if k != key}
            again = breaks(steps, fewer)
            if again:
                settings, found, changed = fewer, again, True
        for at in range(len(steps)):
            for wait in (0.02, 0.3, 1.0, 3.0, 8.0):
                if wait < steps[at][-1]["w"] - 0.005:
                    other = steps[:at] + [steps[at][:-1] + ({"w": wait},)] + steps[at + 1:]
                    again = breaks(other, settings)
                    if again:
                        steps, found, changed = other, again, True
                        break
    return steps, settings, found


def one(job):
    seed, options, swap, budget = job
    steps, settings = story(seed)
    found = run(steps, settings, options, swap)
    if found and found["rule"] != "the tester":
        steps, settings, found = shorten(steps, settings, found, options, swap, budget)
    seen = dict(world(swap).globals().FUZZ.seen)
    world(swap).execute("FUZZ.seen = {}")
    return seed, steps, settings, found, seen


def quietly():
    """Only what nobody else wants of the processor: the owner may be playing."""
    if os.name == "nt":
        import ctypes
        kernel = ctypes.WinDLL("kernel32")
        kernel.GetCurrentProcess.restype = ctypes.c_void_p
        kernel.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_ulong)
        kernel.SetPriorityClass(kernel.GetCurrentProcess(), 0x40)  # (the lowest there is)
    else:
        os.nice(19)


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("seeds", nargs="*", type=int)
    ask.add_argument("--mute", action="append", default=[])
    ask.add_argument("--rate", type=int, default=60)
    ask.add_argument("--play")
    ask.add_argument("--set", default="{}")
    ask.add_argument("--trace", type=float)
    ask.add_argument("--short", action="store_true")
    ask.add_argument("--budget", type=float, default=8)
    ask.add_argument("--show", type=int, default=2)
    ask.add_argument("--pairs", nargs=2, type=int)
    ask.add_argument("--workers", type=int, default=max(2, (os.cpu_count() or 4) // 8))
    for name in ("cinema", "card", "core"):
        ask.add_argument("--" + name)
    said = ask.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    swap = {name.capitalize() + ".lua": os.path.abspath(getattr(said, name)).replace("\\", "/") for name in ("cinema", "card", "core") if getattr(said, name)}
    options = {"mute": {rule: True for rule in said.mute}, "rate": said.rate}
    if said.play:
        options.update(trace=said.trace, short=said.short)
        steps = [tuple(s) if isinstance(s[-1], dict) else tuple(s) + ({"w": 0.02},) for s in ast.literal_eval(said.play)]
        found = run(steps, ast.literal_eval(said.set), options, swap)
        for line in world(swap).globals().FUZZ.trace.values():
            print(line)
        print("BROKEN" if found else "all rules held", found or "")
        return
    began, groups, seen, clean = time.time(), collections.defaultdict(list), collections.Counter(), 0
    if said.pairs:
        options["mute"].update({rule: True for rule in UNSURE})
        play = pair
        jobs = [(number, steps, settings, options, swap) for number, (steps, settings) in enumerate(pairs()) if number % said.pairs[1] == said.pairs[0]]
    else:
        first, last = said.seeds
        play = one
        jobs = [(seed, options, swap, said.budget) for seed in range(first, last + 1)]
    with ProcessPoolExecutor(said.workers, initializer=quietly) as pool:
        for seed, steps, settings, found, there in pool.map(play, jobs, chunksize=16 if said.pairs else 2):
            seen.update(there)
            if found:
                groups[found["rule"]].append((len(steps), seed, steps, settings, found))
            else:
                clean += 1
    print(f"{len(jobs)} stories, {clean} clean, {time.time() - began:.0f} s")
    for rule, cases in sorted(groups.items(), key=lambda item: -len(item[1])):
        cases.sort(key=lambda case: (case[0], sum(s[-1]["w"] for s in case[2])))
        print(f"\n== {rule}: {len(cases)}")
        for _, seed, steps, settings, found in cases[:said.show]:
            print(f"   seed {seed}, {settings}: {found['text']} (step {found['step']} {found['act']}, {found['time']} s)")
            print("      " + repr([s[:-1] + ({'w': s[-1]['w']},) for s in steps]))
    if seen:
        print("\nlooked at:", ", ".join(f"{name} {count}" for name, count in sorted(seen.items())))


if __name__ == "__main__":
    main()
