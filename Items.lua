local _, BS = ...

-- The gear that answers to a place, the night, the day or water, from the client's own spells (build
-- 1.60.1.71542). For each item:
--   when   what wakes it: biomes, "night", "day", "water"; or `place`, an area group (Areas.lua)
--   kind   what it gives: a line of BS.EFFECTS
--   a, b   how much asleep and awake (a2, b2: a second number); without `a` it gives nothing asleep
--   aura   the spell the game turns on while it's awake: seen on you, it's proof
--   use    it's used by hand: awake means "use it here"
-- Names, icons and qualities come from the game.
BS.ITEMS = {
    -- Forest and Grassland
    [19120] = { when = "forest", kind = "AP", a = 14, b = 42, aura = 1287704 },
    [270275] = { when = "forest", kind = "AP", a = 14, b = 42, aura = 1317999 },
    [270225] = { when = "forest", kind = "SPELL", a = 8, b = 24, aura = 1318002 },
    [270276] = { when = "forest", kind = "SPELL", a = 8, b = 24, aura = 1318003 },
    [21565] = { when = "forest", kind = "PIERCE", a = 3, b = 10, aura = 1317444 },
    [21566] = { when = "forest", kind = "PIERCE", a = 2, b = 6, aura = 1315971 },
    [21567] = { when = "forest", kind = "RESIST", a = 3, b = 10, aura = 1317442 },
    [21568] = { when = "forest", kind = "RESIST", a = 2, b = 6, aura = 1315990 },
    [271903] = { when = "forest", kind = "MP5", a = 5, b = 15, aura = 1318132 },
    [271905] = { when = "forest", kind = "MP5", a = 3, b = 9, aura = 1316054 },
    [272059] = { when = "forest", kind = "MP5", a = 3, b = 9, aura = 1316056 },
    [272061] = { when = "forest", kind = "MP5", a = 5, b = 15, aura = 1318125 },
    [271904] = { when = "forest", kind = "RESIST", a = 3, b = 8, aura = 1316058 },
    [271906] = { when = "forest", kind = "RESIST", a = 4, b = 12, aura = 1318103 },
    [272060] = { when = "forest", kind = "RESIST", a = 4, b = 12, aura = 1318130 },
    [272062] = { when = "forest", kind = "RESIST", a = 3, b = 8, aura = 1316052 },
    [270226] = { when = "forest", kind = "ALLSTATS", a = 16, b = 32, use = true },
    [277910] = { when = "forest", kind = "STAMINA", b = 10, use = true },
    [278211] = { when = "forest", kind = "MOVE", b = 5, aura = 1306076 },
    [279891] = { when = "forest", kind = "MOVE", b = 2, aura = 1308520 },
    [287043] = { when = "forest", kind = "MOVE", b = 2, aura = 1308520 },
    [279892] = { when = "forest", kind = "MP5", b = 4, aura = 1308531 },
    [278480] = { when = "forest", kind = "STEALTH", b = 1, aura = 1308022 },
    [18470] = { when = "forest", kind = "SPIRIT", b = 16, aura = 1318478 },
    -- Mountainous
    [11819] = { when = "mountain", kind = "MANATICK", a = 63, b = 126, use = true },
    [227967] = { when = "mountain", kind = "MANATICK", a = 63, b = 126, use = true },
    [278268] = { when = "mountain", kind = "HEALSPELL", b = 18, b2 = 6, aura = 1306699 },
    [278915] = { when = "mountain", kind = "STRENGTH", b = 6, aura = 1308764 },
    [278920] = { when = "mountain", kind = "BLOCK", a = 1, b = 2, aura = 1308770 },
    -- Snowy
    [249469] = { when = "snow", kind = "FROSTSHADOW", a = 29, b = 58, use = true },
    [274760] = { when = "snow", kind = "TWICEFAST", use = true },
    [278223] = { when = "snow", kind = "HEALSPELL", b = 18, b2 = 6, aura = 1306905 },
    [278316] = { when = "snow", kind = "MOVE", b = 3, aura = 1306908 },
    [278224] = { when = "snow", kind = "FIRESTRIKE", b = 84 },
    [278656] = { when = "snow", kind = "SPELL", a = 21, b = 42, aura = 1308352 },
    [278611] = { when = "snow", kind = "CRIT", a = 1, b = 2, aura = 1308511 },
    -- Desert
    [274648] = { when = "desert", kind = "MOUNT", b = 7, aura = 1294646 },
    [277844] = { when = "desert", kind = "MOVE", a = 25, b = 50, use = true },
    [286556] = { when = "desert", kind = "SLOW", a = 50, b = 80, use = true },
    -- Wasteland
    [277950] = { when = "waste", kind = "WELLFED", a = 50, b = 100 },
    [278253] = { when = "waste", kind = "MP5", b = 10, aura = 1306632 },
    [11302] = { when = "waste haunted", kind = "HOLYSHIELD", a = 2, b = 4 },
    [20512] = { when = "waste haunted", kind = "MANA", a = 340, b = 680 },
    -- Marsh and Swamp
    [286982] = { when = "marsh", kind = "THORNS", a = 22, b = 44 },
    [12930] = { when = "marsh", kind = "SPELL", a = 15, b = 30, aura = 1318327 },
    [278250] = { when = "marsh", kind = "HP5", b = 30, aura = 1306672 },
    -- Haunted
    [278433] = { when = "haunted", kind = "AP", a = 38, b = 50, aura = 1307199 },
    [278450] = { when = "haunted", kind = "HEALSPELL", b = 18, b2 = 6, aura = 1307334 },
    [18472] = { when = "haunted", kind = "MP5", b = 9, aura = 1318477 },
    -- Cavernous or Underground
    [18469] = { when = "cave", kind = "SPIRIT", b = 16, aura = 1318480 },
    -- Volcanic
    [249470] = { when = "volcanic", kind = "AP", a = 55, b = 110, use = true },
    -- Strongholds and Cities
    [19287] = { when = "city", kind = "TWICEOFTEN" },
    [20147] = { when = "city", kind = "TWICEOFTEN" },
    [14557] = { when = "city", kind = "TWICEOFTEN" },
    [272440] = { when = "city", kind = "BLOCK", a = 8, b = 16, use = true },
    [274386] = { when = "city", kind = "DODGE", a = 3, b = 6, use = true },
    [13966] = { when = "city", kind = "HEALTH", a = 620, b = 1240, use = true },
    [279863] = { when = "city", kind = "HEALSPELL", a = 11, a2 = 4, b = 22, b2 = 8, aura = 1320332 },
    -- Night and day
    [278203] = { when = "night", kind = "HEALSPELL", a = 22, a2 = 7, b = 44, b2 = 14 },
    [279488] = { when = "night", kind = "STEALTH", a = 1, b = 2, aura = 1308021 },
    [284193] = { when = "night", kind = "INTELLECT", b = 5, aura = 1315330 },
    [278545] = { when = "day", kind = "HEALSPELL", a = 18, a2 = 6, b = 36, b2 = 12, aura = 1308024 },
    -- Water
    [7052] = { when = "water", kind = "SWIM", b = 15 },
    [209677] = { when = "water", kind = "SWIM", b = 10 },
    [273084] = { when = "water", kind = "SWIM", b = 78 },
    [19979] = { when = "water", kind = "SWIM", b = 25, use = true },
    [278930] = { when = "water", kind = "CRIT", a = 1, b = 2 },
    [19141] = { when = "water", kind = "CLEANSE", use = true },
    [9452] = { when = "water", kind = "BREATH", b = 50 },
    [21526] = { when = "water", kind = "BREATH", b = 50 },
    [213289] = { when = "water", kind = "BREATH", b = 50 },
    [234135] = { when = "water", kind = "BREATH", b = 50 },
    [286646] = { when = "water", kind = "BREATH", b = 50 },
    [284699] = { when = "water", kind = "BREATH", b = 50 },
    [286998] = { when = "water", kind = "BREATH", b = 25 },
    [10506] = { when = "water", kind = "BREATH", b = 100 },
    -- Named places
    [2042] = { place = 9071, kind = "MOVE", b = 2, aura = 1292011 },
    [6321] = { place = 9073, kind = "MOVE", b = 2, aura = 1292121 },
    [6693] = { place = 9081, kind = "MOVE", b = 3, aura = 1293199 },
    [251533] = { place = 9227, kind = "MOVE", b = 2, aura = 1309369 },
    [251534] = { place = 9227, kind = "MOVE", b = 2, aura = 1309369 },
    [273820] = { place = 8217, kind = "MOVE", b = 2, aura = 1292575 },
    [279851] = { place = 9237, kind = "MOVE", b = 3, aura = 1319427 },
    [279861] = { place = 9237, kind = "MOVE", b = 3, aura = 1319423 },
    [279862] = { place = 9237, kind = "MOVE", b = 3, aura = 1310015 },
    [279929] = { place = 9237, kind = "MOVE", b = 3, aura = 1319426 },
    [281598] = { place = 9253, kind = "MOVE", b = 4, aura = 1311895 },
    [284266] = { place = 6601, kind = "MOUNT", b = 6, aura = 1315778 },
    [285089] = { place = 9338, kind = "MOVE", b = 3, aura = 1317486 },
    [18706] = { place = 9337, kind = "LESSDAMAGE", b = 5, aura = 1317285 },
    [19024] = { place = 9337, kind = "LESSDAMAGE", b = 6, aura = 1318318 },
}

-- Set bonuses that answer to a place or the night: `need` pieces worn of `items`.
BS.SETS = {
    { need = 4, when = "haunted waste", kind = "TWICEMANA", items = { 286978, 286980, 271207, 271214, 286979 } },
    { need = 4, when = "city", kind = "TWICEHEAL", items = { 275006, 287014, 275005, 287013, 287012 } },
    { need = 4, when = "city", kind = "TWICEREGEN", items = { 273051, 286988, 286987, 286989, 273044 } },
    { need = 5, when = "marsh", kind = "CRITPROC", a = 2, b = 4, items = { 287019, 276741, 287020, 276746, 287021 } },
    { need = 3, when = "night", kind = "CRIT", a = 1, b = 2, aura = 1314829, items = { 18203, 18202, 18204, 18205 } },
}

-- What an effect reads as; %s is the number, colored where it's shown.
BS.EFFECTS = {
    AP = "%s Attack Power",
    SPELL = "%s spell damage and healing",
    HEALSPELL = "%s healing, %s spell damage",
    FROSTSHADOW = "%s Frost and Shadow damage",
    FIRESTRIKE = "%s Fire damage on its strike",
    PIERCE = "%s Spell Piercing",
    RESIST = "%s to all Resistances",
    MP5 = "%s Mana every 5 sec",
    HP5 = "%s Health every 5 sec",
    MANA = "%s Mana when used",
    MANATICK = "%s Mana a second when used",
    HEALTH = "%s Health when used",
    ALLSTATS = "%s to all attributes",
    STAMINA = "%s Stamina",
    STRENGTH = "%s Strength",
    INTELLECT = "%s Intellect",
    SPIRIT = "%s Spirit",
    STEALTH = "%s stealth level",
    CRIT = "%s critical strike chance",
    BLOCK = "%s block chance",
    DODGE = "%s dodge chance",
    HOLYSHIELD = "%s chance of a holy shield",
    MOVE = "%s movement speed",
    MOUNT = "%s mounted speed",
    SWIM = "%s swim speed",
    BREATH = "%s breath underwater",
    SLOW = "%s slow on nearby enemies",
    WELLFED = "%s longer Well Fed",
    LESSDAMAGE = "%s less damage taken",
    THORNS = "%s Nature damage when you block",
    CRITPROC = "%s critical strike chance after hits",
    CLEANSE = "Removes bleeds, diseases and poisons",
    TWICEOFTEN = "Works twice as often",
    TWICEFAST = "Ready in half the hits",
    TWICEMANA = "Restores twice the Mana",
    TWICEHEAL = "Heals twice as much",
    TWICEREGEN = "Twice the Mana while casting",
}
-- Which of them are percentages, and which go without a plus.
BS.EFFECT_PERCENT = {
    CRIT = true, CRITPROC = true, BLOCK = true, DODGE = true, HOLYSHIELD = true, MOVE = true, MOUNT = true, SWIM = true, BREATH = true,
    SLOW = true, WELLFED = true, LESSDAMAGE = true,
}
BS.EFFECT_PLAIN = { THORNS = true, HOLYSHIELD = true, SLOW = true, LESSDAMAGE = true, WELLFED = true, MANA = true, MANATICK = true }
