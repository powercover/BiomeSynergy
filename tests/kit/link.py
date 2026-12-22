"""Links the Forever client's AddOns folder to this project with a junction, so the game reads the
project folder itself and nothing is copied. A change needs a /reload; a new file or a TOC change, a
game restart. BS_GAME overrides the game folder. A folder already in the link's place is left as it is.
"""
import os
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
GAME = os.environ.get("BS_GAME", r"C:\Program Files (x86)\World of Warcraft")
ADDON = "BiomeSynergy"


def link(client):
    addons = os.path.join(GAME, client, "Interface", "AddOns")
    if not os.path.isdir(addons):
        print("%s: no AddOns folder at %s" % (client, addons))
        return False
    path = os.path.join(addons, ADDON)
    if os.path.isjunction(path) or os.path.islink(path):
        target = os.path.realpath(path)
        if os.path.normcase(target) == os.path.normcase(os.path.realpath(ROOT)):
            print("%s: already linked" % client)
            return True
        print("%s: %s links to %s, not this project: left as it is" % (client, path, target))
        return False
    if os.path.exists(path):
        print("%s: a folder is in the link's place (%s): left as it is" % (client, path))
        return False
    subprocess.run(["cmd", "/c", "mklink", "/J", path, ROOT], check=True, capture_output=True)
    print("%s: linked %s -> %s" % (client, path, ROOT))
    return True


if __name__ == "__main__":
    sys.exit(0 if link("_forever_") else 1)
