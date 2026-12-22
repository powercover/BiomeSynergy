"""Makes description-curseforge.md and description-wago.md from description.md.

Each picture's placeholder becomes its address on that site. A picture with no address there yet is left
out, so both files can be pasted at any time. When a site gives addresses (after uploading the pictures to the
project's gallery), put them here and run this again.
"""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))

# placeholder: (CurseForge, Wago); None until it's uploaded there
ADDRESSES = {
    "IMAGE_LOGO": ("https://media.forgecdn.net/attachments/2459/691/logo-png.png", None),
    "IMAGE_CARD": ("https://media.forgecdn.net/attachments/2459/694/card-png.png", None),
    "IMAGE_PLACES": ("https://media.forgecdn.net/attachments/2459/697/places-png.png", None),
    "IMAGE_MINIMAP": ("https://media.forgecdn.net/attachments/2459/699/minimap-png.png", None),
    "IMAGE_SETTINGS": ("https://media.forgecdn.net/attachments/2459/716/settings-png.png", None),
}


def build(name, site):
    with open(os.path.join(HERE, "description.md"), encoding="utf-8", newline="") as source:
        text = source.read().replace("\r\n", "\n")
    for placeholder, addresses in ADDRESSES.items():
        address = addresses[site]
        if address:
            text = text.replace("(" + placeholder + ")", "(" + address + ")")
        else:
            text = re.sub(r"!\[[^\]]*\]\(" + placeholder + r"\)\n\n?", "", text)
    left = re.findall(r"IMAGE_[A-Z]+", text)
    assert not left, left
    text = text.lstrip("\n")
    with open(os.path.join(HERE, name), "w", encoding="utf-8", newline="\n") as out:
        out.write(text)
    print("wrote", name, sum(1 for line in text.split("\n") if line.startswith("![")), "pictures")


build("description-curseforge.md", 0)
build("description-wago.md", 1)
