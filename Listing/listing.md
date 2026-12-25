# Biome Synergy on CurseForge and Wago

What to fill in when creating the project on each site. The description is the same Markdown on
both: [description.md](description.md). Nothing in this folder ships with the addon.

## The fields

| Field | Value |
| --- | --- |
| Name | Biome Synergy: Cinematic Zone Text |
| URL slug (CurseForge) | `biome-synergy` |
| Summary (173 characters) | Cinematic zone text for WoW Forever: a living picture of each zone you enter, every biome in it, and the gear of yours that wakes there. On the minimap and the world map too |
| Short summary, if a field is shorter (100 characters) | Cinematic zone text for WoW Forever: the place you enter, every biome in it, and the gear that wakes |
| Description | [description.md](description.md), as Markdown ([description-curseforge.md](description-curseforge.md) and [description-wago.md](description-wago.md) once the pictures have addresses) |
| Logo | CurseForge: [logo.gif](logo.gif) (400 x 400, going from place to place). Wago takes 1,024 KB at most: [logo-small.gif](logo-small.gif) (200 x 200). The still one is [logo.png](logo.png) (512 x 512). Not in the description: both pages show it at the top already |
| License | All Rights Reserved |
| Game | World of Warcraft, WoW Forever only (interface 16001) |
| Main category (CurseForge) | Map & Minimap |
| More categories (CurseForge) | Miscellaneous, Achievements & Exploration (or the closest there is), Audio & Video |
| Categories (Wago) | The same ones, or the closest Wago offers |
| Source code link | `https://github.com/powercover/BiomeSynergy`, once the repository is public |
| Issues link | `https://github.com/powercover/BiomeSynergy/issues`, once the repository is public |

The name on the sites is longer than the addon's own (Biome Synergy, in the game and in the TOC). CurseForge's
search goes by the name first (seen with Hey Cousin!, 2026-11-09), and "zone text" is the game's own word for
what the card replaces, so likely the one people type. In the summary and the description's first lines the words that matter have a space after them: one right before a
period may not count. The URL slug stays `biome-synergy`.

## Images

Upload these to each project's gallery, then put each one's address in
[build_descriptions.py](build_descriptions.py) and run it: it writes the two descriptions with the
pictures in place. All are 2560 x 1440.

| Placeholder | Image |
| --- | --- |
| `IMAGE_CARD` | [card.png](card.png): the card in Winterspring, with gear that woke |
| `IMAGE_PLACES` | [places.png](places.png): six cards: forest, haunted, desert, volcanic, nightfall, into the water |
| `IMAGE_ITEMS` | [items.png](items.png): an item in a bag, its tooltip, and the panel of every place that wakes it (new in 1.2.0, not uploaded yet) |
| `IMAGE_MINIMAP` | [minimap.png](minimap.png): the minimap line and the button's popup |
| `IMAGE_SETTINGS` | [settings.png](settings.png): the settings, with the pointer on Cinema and its sketch showing |

The gallery's own order, best first: card, places, items, minimap, settings.

The pictures are drawn by the addon's own code in the test kit (`python Listing/make_shots.py`), so the
card, its art and its words are the addon's. Two things in them are stand-ins: the item icons (the
game draws its own) and the soft green world behind the card. Real screenshots from the game can take
their place: the game's default UI scale, a plain spot, other addons' frames out of the way, then frame
them the same way (make_shots.py's `framed` and `heading`).

## Release, in order

**1. In the game first.** Restart it, type `/biome tour`, watch it through, then `/reload`.

**2. CurseForge.** On authors.curseforge.com, create a project: World of Warcraft, Addons. Fill in the fields
above and upload the logo. Note the **project ID** on the project page.

**3. Wago.** On addons.wago.io, in the developer dashboard, create an addon with the same fields. Note the
**8-character ID** under its name.

**4. Both IDs into BiomeSynergy.toc**, under `## X-License`: `## X-Curse-Project-ID: <number>` and
`## X-Wago-ID: <id>`. They aren't secret. The packager reads them from there.

**5. The two keys for the repository.** On GitHub: `powercover/BiomeSynergy`, Settings, Secrets and variables,
Actions, New repository secret. They can be the same keys as Better Great Vault's and Hey Cousin's:

- `CF_API_KEY`: from authors.curseforge.com, API tokens
- `WAGO_API_TOKEN`: from addons.wago.io, your account's API keys

**6. The pictures**, into each project's gallery. Their addresses go in [build_descriptions.py](build_descriptions.py);
run it, and paste each description into its site. Until then the two descriptions simply have no pictures.

**7. Publish** (the owner's click). The version's notes stand at the top of CHANGELOG.md, `## Version:` in the
TOC matches, all is committed and pushed. Then the tag sends it out by itself:

```bash
git tag 1.0.0
```

```bash
git push origin 1.0.0
```

The Actions tab on GitHub shows it working: it packs the addon and uploads it to CurseForge, Wago and the
repository's releases. A tag with "alpha" or "beta" in its name uploads that kind of file. The first file on
CurseForge goes to its moderators, so it may take a while to appear.
