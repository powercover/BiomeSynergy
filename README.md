# Biome Synergy

A World of Warcraft Forever addon. Some gear in WoW Forever only wakes in the right place: in snow, in
haunted lands, at night, in the water. Biome Synergy paints the place you enter and shows which of your
items just woke, and what they give.

Get it on [CurseForge](https://www.curseforge.com/wow/addons/biome-synergy) or [Wago](https://addons.wago.io/addons/biome-synergy).

- **Zone cards**: the place's name over a wide, low, living picture of it. The picture travels with you:
  snow settles on the mountains you already see, a pass opens and trees come up behind it, the sun goes
  down and the moon rises.
- **Your gear**: icon, name and effect of each worn item that is awake there, its number climbing from
  what it gives elsewhere to what it gives here.
- **Night, day and water**: the same card, by default only when you wear something that answers to them.
- **The light of the hour**: at daybreak and before nightfall the sun stands low in the picture, and the land turns gold.
- **Whose land it is**, above the place's name, as the game's own text says it.
- **Sounds**: a short one for each kind of place, for night, day and water, and for gear that wakes. Any of them
  can be swapped or turned off.
- **Buffs and debuffs** the place puts on you.
- **World map**: the biomes of the zone under the cursor, below its name, and the gear of yours that would wake there; map
  addons that keep the game's label work too.
- **Minimap button**: a small round window onto the place you're in. Point at it for everything the card
  said, and for the gear that rests and what it waits for.
- **The minimap's name**: the biomes under it, wherever the minimap shows it (the game's own, or a minimap addon's).
- **Gear in your bags** that would wake where you are.
- **An item's tooltip** says whether it's awake where you are, or when it will be: at night, by day, in the water. Hold Shift,
  Ctrl or Alt on it, and a panel lists every place that wakes it: raids, dungeons with their level, battlegrounds, zones and
  towns. The list can stand inside the tooltip instead, or be off; in a fight it never comes.
- **Scenic flights**: on a flight path black bars glide in over the faded interface, for the whole flight. Move the mouse,
  press a key or a gamepad's button, or type, and the interface is back. They can be turned off, or end with any input.
- **Cinema on the ground**, off at first: the black bars, the fading interface, or both, for as long as the zone card shows.
  Running, turning the camera or moving the mouse changes nothing; a click on the interface, typing or a window opened brings
  it back.
- **Edit mode** to move the card and the minimap line, with soft guidelines.
- **Settings** in the game's Options, AddOns, with a live picture to try every place on; point at any option for a
  sketch of where it applies.
- **12 languages.**

`/biome` opens the settings, `/biome show` shows this place again, `/biome edit` (or `move`) opens edit mode, `/biome news` tells
what's new, `/biome status` lists the place and your gear in chat.

All art is drawn by `tests/kit/make_media.py`, and all sounds are made by `tests/kit/make_sounds.py`; none of it comes from the game's files or other pictures.
