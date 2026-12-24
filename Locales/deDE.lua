local _, BS = ...

-- Deutsch (German). Each line pairs the addon's English text with its translation;
-- %d and %s stand for numbers and words filled in by the addon, in the same order as the English.
-- Grouped by where the addon shows them, in the order it does.
BS.Locale.Register("deDE", {
    -- Biomes, as they show side by side
    ["Forest and Grassland"] = "Wald und Grasland",
    ["Mountainous"] = "Gebirgig",
    ["Snowy"] = "Verschneit",
    ["Desert"] = "Wüste",
    ["Wasteland"] = "Ödland",
    ["Marsh and Swamp"] = "Moor und Sumpf",
    ["Haunted"] = "Heimgesucht",
    ["Cavernous or Underground"] = "Höhle oder Untergrund",
    ["Volcanic"] = "Vulkanisch",
    ["Strongholds and Cities"] = "Festungen und Städte",
    ["Night"] = "Nacht",
    ["Day"] = "Tag",
    ["Water"] = "Wasser",

    -- The zone card
    ["Nightfall"] = "Einbruch der Nacht",
    ["Daybreak"] = "Tagesanbruch",
    ["Into the water"] = "Ins Wasser",
    ["Back on land"] = "Zurück an Land",
    ["in your bags"] = "in deinen Taschen",
    ["use it here"] = "hier benutzen",
    ["At rest"] = "Ruht",
    ["The place weighs on you"] = "Der Ort lastet auf dir",
    ["A gift of the place"] = "Ein Geschenk des Ortes",
    ["Your bags hold gear for this place"] = "Deine Taschen tragen Ausrüstung für diesen Ort",
    ["The zone card"] = "Die Zonentafel",
    ["Drag it where you want it."] = "Zieh sie, wohin du willst.",

    -- Lines of story, under the place's name
    ["The wilds answer your gear"] = "Die Wildnis antwortet deiner Ausrüstung",
    ["The mountains lend their strength"] = "Die Berge leihen dir ihre Kraft",
    ["The frost wakes your gear"] = "Der Frost weckt deine Ausrüstung",
    ["The desert wind is with you"] = "Der Wüstenwind ist mit dir",
    ["The wastes stir your gear"] = "Das Ödland regt deine Ausrüstung",
    ["The marsh breathes through your gear"] = "Der Sumpf atmet durch deine Ausrüstung",
    ["The restless dead lend their power"] = "Die ruhelosen Toten leihen dir ihre Macht",
    ["The deep stone hums in your gear"] = "Der tiefe Stein summt in deiner Ausrüstung",
    ["The fire below feeds your gear"] = "Das Feuer der Tiefe nährt deine Ausrüstung",
    ["These walls stand with you"] = "Diese Mauern stehen zu dir",
    ["The night wakes your gear"] = "Die Nacht weckt deine Ausrüstung",
    ["Daylight warms your gear"] = "Das Tageslicht wärmt deine Ausrüstung",
    ["The water carries you"] = "Das Wasser trägt dich",
    ["This land remembers your gear"] = "Dieses Land erinnert sich an deine Ausrüstung",

    -- What gear gives
    ["%s Attack Power"] = "%s Angriffskraft",
    ["%s spell damage and healing"] = "%s Zauberschaden und Heilung",
    ["%s healing, %s spell damage"] = "%s Heilung, %s Zauberschaden",
    ["%s Frost and Shadow damage"] = "%s Frost- und Schattenschaden",
    ["%s Fire damage on its strike"] = "%s Feuerschaden bei seinem Schlag",
    ["%s Spell Piercing"] = "%s Zauberdurchschlagskraft",
    ["%s to all Resistances"] = "%s auf alle Widerstände",
    ["%s Mana every 5 sec"] = "%s Mana alle 5 Sek.",
    ["%s Health every 5 sec"] = "%s Gesundheit alle 5 Sek.",
    ["%s Mana when used"] = "%s Mana bei Benutzung",
    ["%s Mana a second when used"] = "%s Mana pro Sekunde bei Benutzung",
    ["%s Health when used"] = "%s Gesundheit bei Benutzung",
    ["%s to all attributes"] = "%s auf alle Werte",
    ["%s Stamina"] = "%s Ausdauer",
    ["%s Strength"] = "%s Stärke",
    ["%s Intellect"] = "%s Intelligenz",
    ["%s Spirit"] = "%s Willenskraft",
    ["%s stealth level"] = "%s Verstohlenheitsstufe",
    ["%s critical strike chance"] = "%s kritische Trefferchance",
    ["%s block chance"] = "%s Blockchance",
    ["%s dodge chance"] = "%s Ausweichchance",
    ["%s chance of a holy shield"] = "%s Chance auf einen heiligen Schild",
    ["%s movement speed"] = "%s Bewegungsgeschwindigkeit",
    ["%s mounted speed"] = "%s Reitgeschwindigkeit",
    ["%s swim speed"] = "%s Schwimmgeschwindigkeit",
    ["%s breath underwater"] = "%s Atem unter Wasser",
    ["%s slow on nearby enemies"] = "%s Verlangsamung naher Feinde",
    ["%s longer Well Fed"] = "%s längere Dauer von „Satt“",
    ["%s less damage taken"] = "%s weniger erlittener Schaden",
    ["%s Nature damage when you block"] = "%s Naturschaden, wenn du blockst",
    ["%s critical strike chance after hits"] = "%s kritische Trefferchance nach Treffern",
    ["Removes bleeds, diseases and poisons"] = "Entfernt Blutungen, Krankheiten und Gifte",
    ["Works twice as often"] = "Wirkt doppelt so oft",
    ["Ready in half the hits"] = "Bereit nach halb so vielen Treffern",
    ["Restores twice the Mana"] = "Stellt doppelt so viel Mana wieder her",
    ["Heals twice as much"] = "Heilt doppelt so viel",
    ["Twice the Mana while casting"] = "Doppelt so viel Mana beim Zaubern",

    -- Minimap button and its popup
    ["Left-click"] = "Linksklick",
    ["Show this place again"] = "Diesen Ort erneut zeigen",
    ["Right-click"] = "Rechtsklick",
    ["Settings"] = "Einstellungen",
    ["Drag"] = "Ziehen",
    ["Move this button"] = "Diese Schaltfläche verschieben",
    ["%dh %dm"] = "%d Std. %d Min.",
    ["%dm"] = "%d Min.",
    ["This place wakes: %s"] = "Dieser Ort weckt: %s",
    ["Awake here"] = "Hier wach",
    ["Resting"] = "Ruhend",
    ["In your bags, for here"] = "In deinen Taschen, für hier",
    ["buff seen"] = "Stärkungszauber gesehen",
    ["Waits for: %s"] = "Wartet auf: %s",
    ["No biome here that gear answers to"] = "Kein Biom hier, auf das Ausrüstung antwortet",
    ["Night, day breaks in %s"] = "Nacht, Tagesanbruch in %s",
    ["Day, night falls in %s"] = "Tag, Einbruch der Nacht in %s",
    ["Under water"] = "Unter Wasser",
    ["Swimming"] = "Schwimmen",
    ["Nothing you wear answers to a biome, the night or water yet."] =
        "Noch antwortet nichts, was du trägst, auf ein Biom, die Nacht oder Wasser.",

    -- The biomes under the minimap's zone name
    ["The place's biomes"] = "Die Biome des Ortes",

    -- Edit mode
    ["Edit mode"] = "Bearbeitungsmodus",
    ["Guidelines"] = "Hilfslinien",
    ["Done"] = "Fertig",
    ["Drag to move. Right-click puts it back."] = "Ziehen zum Verschieben. Rechtsklick setzt es zurück.",
    ["Edit mode waits until the fight is over."] = "Der Bearbeitungsmodus wartet, bis der Kampf vorbei ist.",
    ["Zone card"] = "Zonentafel",
    ["Biomes on the minimap"] = "Biome an der Minikarte",

    -- Another addon that shows the zone's name
    ["Two addons show the zone's name"] = "Zwei Addons zeigen den Namen der Zone",
    ["Biome Synergy and %s both show something when you enter a new zone. Which do you want?"] =
        "Biome Synergy und %s zeigen beide etwas, wenn du eine neue Zone betrittst. Welches möchtest du?",
    ["Use both"] = "Beide nutzen",
    ["They work together. This is what happens if you close this window."] =
        "Sie arbeiten zusammen. Das geschieht auch, wenn du dieses Fenster schließt.",
    ["Only Biome Synergy"] = "Nur Biome Synergy",
    ["Turns %s off for all characters and reloads the game's windows."] =
        "Schaltet %s für alle Charaktere aus und lädt die Oberfläche des Spiels neu.",
    ["Only %s"] = "Nur %s",
    ["Turns our zone card off. The minimap button and the map text stay."] =
        "Schaltet unsere Zonentafel aus. Die Minikarten-Schaltfläche und der Kartentext bleiben.",
    ["Reloading waits until the fight is over."] = "Das Neuladen wartet, bis der Kampf vorbei ist.",
    ["The zone card is off. The minimap button and the map text stay. /biome brings the card back."] =
        "Die Zonentafel ist aus. Die Minikarten-Schaltfläche und der Kartentext bleiben. /biome bringt die Tafel zurück.",
    ["No other addon here shows its own message for a new zone."] = "Kein anderes Addon zeigt hier eine eigene Meldung für eine neue Zone.",

    -- Chat
    ["Every setting is back to its default."] = "Jede Einstellung ist wieder auf ihrem Standard.",
    ["Loading: files %.1f ms, then %.1f ms over %d frames, %.1f ms at most in one."] =
        "Laden: Dateien %.1f ms, dann %.1f ms über %d Frames, höchstens %.1f ms in einem.",
    ["read from its tooltip"] = "aus dem Tooltip gelesen",
    ["The settings open when the fight is over."] = "Die Einstellungen öffnen sich, wenn der Kampf vorbei ist.",

    -- Settings: the sections on the left
    ["Synergy"] = "Synergie",
    ["Day, night and water"] = "Tag, Nacht und Wasser",
    ["Sounds"] = "Klänge",
    ["Maps"] = "Karten",
    ["Appearance"] = "Darstellung",
    ["Tools"] = "Werkzeuge",
    ["About"] = "Über",
    ["Version %s  •  by %s"] = "Version %s  •  von %s",
    ["Coming soon"] = "Demnächst",

    -- What's new: a click on the version in About, or /biome news
    ["What's new"] = "Neuigkeiten",
    ["Got it"] = "Verstanden",
    ["The light of the hour"] = "Das Licht der Stunde",
    ["The sun stands low at daybreak and before nightfall, and the land turns gold."] = "Bei Tagesanbruch und vor Einbruch der Nacht steht die Sonne tief, und das Land wird golden.",
    ["On the world map, point at a zone: it shows the gear of yours that would wake there."] = "Zeige auf der Weltkarte auf eine Zone: Du siehst, was von deiner Ausrüstung dort erwachen würde.",
    ["The card says whose land it is, above the place's name."] = "Die Tafel sagt, wessen Land es ist, über dem Namen des Ortes.",
    ["Scenic flights, in Appearance: black bars and a faded interface for the whole flight. Move the mouse or type, and it's back."] = "Malerische Flüge, unter „Darstellung“: schwarze Balken und eine ausgeblendete Oberfläche für den ganzen Flug. Bewege die Maus oder tippe, und sie ist wieder da.",
    ["Long names and long words fit, in every language and at any text size."] = "Lange Namen und lange Wörter passen hinein, in jeder Sprache und bei jeder Textgröße.",

    -- Settings: the zone card
    ["Show the card in a new place"] = "Die Tafel an einem neuen Ort zeigen",
    ["The place's name over a living picture of it, with the gear that wakes there."] =
        "Der Name des Ortes über einem lebendigen Bild von ihm, mit der Ausrüstung, die dort erwacht.",
    ["Whose land it is, above the name"] = "Wessen Land es ist, über dem Namen",
    ["In place of the game's zone text"] = "Anstelle des Zonentexts des Spiels",
    ["Off: the game's own text shows too. Small places inside a zone keep the game's text either way."] =
        "Aus: Der Text des Spiels erscheint ebenfalls. Kleine Orte in einer Zone behalten ihn in jedem Fall.",
    ["Also for parts of a zone with a biome of their own"] = "Auch für Teile einer Zone mit eigenem Biom",
    ["Also when you log in or reload"] = "Auch beim Einloggen oder Neuladen",
    ["Also in combat"] = "Auch im Kampf",
    ["Outdoors only: never in a fight in a dungeon, a raid, a battleground or an arena."] =
        "Nur im Freien: nie im Kampf in Dungeons, Schlachtzügen, Schlachtfeldern oder Arenen.",
    ["Time on screen"] = "Anzeigedauer",
    ["%d seconds"] = "%d Sekunden",
    ["Show it now"] = "Jetzt zeigen",
    ["Its look, the cinema's bars and the interface fading: Appearance. To move it: Edit mode, on the left."] =
        "Ihr Aussehen, die Kinobalken und das Verblassen der Oberfläche: Darstellung. Zum Verschieben: Bearbeitungsmodus, links.",

    -- Settings: synergy
    ["On the card"] = "Auf der Tafel",
    ["A line of story when gear wakes"] = "Eine Zeile Erzählung, wenn Ausrüstung erwacht",
    ["Such as \"%s\"."] = "Etwa „%s“.",
    ["Also show gear that goes to rest"] = "Auch Ausrüstung zeigen, die zur Ruhe geht",
    ["What was awake in the last place and isn't in this one, in gray."] = "Was am letzten Ort wach war und an diesem nicht ist, in Grau.",
    ["Also gear in your bags"] = "Auch Ausrüstung in deinen Taschen",
    ["Gear you carry that would wake where you are, marked \"in your bags\"."] =
        "Ausrüstung, die du bei dir hast und die hier erwachen würde, markiert mit „in deinen Taschen“.",
    ["More cards"] = "Weitere Tafeln",
    ["Show the card when you put on gear that is awake here"] = "Die Tafel zeigen, wenn du Ausrüstung anlegst, die hier wach ist",
    ["Show buffs and debuffs the place gives you"] = "Stärkungs- und Schwächungszauber des Ortes zeigen",
    ["New ones that come as the place changes and that nobody cast. Not in combat: the game hides them then."] =
        "Neue, die mit dem Ort kommen und die niemand gewirkt hat. Nicht im Kampf: Dann verbirgt das Spiel sie.",

    -- Settings: sounds
    ["Play sounds with the card"] = "Klänge mit der Tafel abspielen",
    ["Each kind of place has its own. Click a sound to choose another, or none; the arrow plays it."] =
        "Jede Art von Ort hat einen eigenen. Klicke auf einen Klang, um einen anderen oder keinen zu wählen; der Pfeil spielt ihn ab.",
    ["Places"] = "Orte",
    ["Forest"] = "Wald",
    ["Mountains"] = "Berge",
    ["Snow"] = "Schnee",
    ["Marsh"] = "Sumpf",
    ["Cave"] = "Höhle",
    ["Volcano"] = "Vulkan",
    ["City"] = "Stadt",
    ["Your gear"] = "Deine Ausrüstung",
    ["Gear wakes"] = "Erwachen",
    ["Every sound back to its own"] = "Alle Klänge zurücksetzen",
    ["Loudness"] = "Lautstärke",
    ["Which of the game's own volume sliders these sounds follow."] = "Welchem Lautstärkeregler des Spiels diese Klänge folgen.",
    ["None"] = "Kein Klang",
    ["Chime"] = "Klang",
    ["Harp"] = "Harfe",
    ["Deep bell"] = "Tiefe Glocke",
    ["Crystals"] = "Kristalle",
    ["Birds and a flute"] = "Vögel und eine Flöte",
    ["Wind and a far horn"] = "Wind und ein fernes Horn",
    ["Ice bells"] = "Eisglocken",
    ["Reed over the sand"] = "Rohrflöte über dem Sand",
    ["Hollow wind"] = "Hohler Wind",
    ["Frogs and bubbles"] = "Frösche und Blasen",
    ["Ghostly voices"] = "Geisterstimmen",
    ["Drops in the dark"] = "Tropfen im Dunkeln",
    ["Rumble and embers"] = "Grollen und Glut",
    ["Town bells"] = "Stadtglocken",
    ["Owl and crickets"] = "Eule und Grillen",
    ["Morning harp"] = "Morgenharfe",
    ["Under the surface"] = "Unter der Oberfläche",
    ["Out of the water"] = "Aus dem Wasser",
    ["Effects"] = "Effekte",
    ["Ambience"] = "Umgebung",
    ["Master"] = "Gesamt",

    -- Settings: day, night and water
    ["Nightfall and daybreak"] = "Einbruch der Nacht und Tagesanbruch",
    ["With matching gear"] = "Mit passender Ausrüstung",
    ["Always"] = "Immer",
    ["Never"] = "Nie",
    ["With matching gear: only when something you wear works at that time, or in water."] =
        "Mit passender Ausrüstung: nur wenn etwas, das du trägst, zu dieser Zeit oder im Wasser wirkt.",

    -- Settings: maps
    ["World map"] = "Weltkarte",
    ["Biomes under the zone's name"] = "Biome unter dem Namen der Zone",
    ["The gear of yours that would wake there"] = "Deine Ausrüstung, die dort erwachen würde",
    ["Point at a zone on the map. Works with the game's map and with map addons that keep its label."] =
        "Zeige auf der Karte auf eine Zone. Funktioniert mit der Karte des Spiels und mit Karten-Addons, die ihre Beschriftung behalten.",
    ["Minimap"] = "Minikarte",
    ["Biomes under the place's name"] = "Biome unter dem Namen des Ortes",
    ["Wherever your minimap shows the name: the game's own, or a minimap addon's. Move it in Edit mode."] =
        "Wo immer deine Minikarte den Namen zeigt: im Spiel oder in einem Minikarten-Addon. Verschieben im Bearbeitungsmodus.",
    ["A button on the minimap"] = "Eine Schaltfläche an der Minikarte",
    ["Left-click: this place again. Right-click: these settings."] = "Linksklick: dieser Ort erneut. Rechtsklick: diese Einstellungen.",
    ["Everything about the place on hover"] = "Alles über den Ort beim Überfahren",
    ["Lock position"] = "Position sperren",
    ["Fade until hovered"] = "Bis zum Überfahren blass",
    ["Moving picture"] = "Bewegtes Bild",
    ["While hovered"] = "Beim Überfahren",
    ["Reset position"] = "Position zurücksetzen",

    -- Settings: appearance
    ["The card"] = "Die Tafel",
    ["Size"] = "Größe",
    ["Width"] = "Breite",
    ["Fits your screen"] = "Passt zum Bildschirm",
    ["Picture opacity"] = "Deckkraft des Bildes",
    ["Words only"] = "Nur Worte",
    ["100% is a solid picture. Click \"Show it now\" to see it over the game."] =
        "100 % ist ein volles Bild. Klicke auf „Jetzt zeigen“, um es über dem Spiel zu sehen.",
    ["Calmer pictures"] = "Ruhigere Bilder",
    ["Less snow, leaves and sparks, and fewer frames a second. For older computers, or quieter eyes."] =
        "Weniger Schnee, Blätter und Funken und weniger Bilder pro Sekunde. Für ältere Computer oder ruhigere Augen.",
    ["Cinema"] = "Kino",
    ["On the ground, while the card shows"] = "Am Boden, solange die Tafel zu sehen ist",
    ["Black bars above and below the world"] = "Schwarze Balken über und unter der Welt",
    ["Height"] = "Höhe",
    ["Also in a fight"] = "Auch im Kampf",
    ["Fade the interface while the card shows"] = "Oberfläche ausblenden, solange die Tafel zu sehen ist",
    ["Windows stay open and work; a click on the interface brings it back whole. Never in a fight, a dungeon or a raid."] = "Fenster bleiben offen und nutzbar; ein Klick auf die Oberfläche holt sie ganz zurück. Nie im Kampf, in Dungeons oder Schlachtzügen.",
    ["Scenic flights"] = "Malerische Flüge",
    ["On a flight path, for the whole flight: black bars, and the interface faded."] = "Auf einer Flugroute, den ganzen Flug über: schwarze Balken und eine ausgeblendete Oberfläche.",
    ["Move the mouse, press a key or type, and it's back at once."] = "Bewege die Maus, drück eine Taste oder tippe, und sie ist sofort wieder da.",
    ["Any input ends it"] = "Endet mit jeder Eingabe",
    ["Turning or zooming the camera too: an ordinary flight from then on. Off: the interface only comes back for some seconds."] = "Auch Drehen oder Zoomen der Kamera: danach ist es ein gewöhnlicher Flug. Aus: Die Oberfläche kommt nur für ein paar Sekunden zurück.",
    ["How much stays"] = "Wie viel bleibt",
    ["Nothing"] = "Nichts",
    ["These settings"] = "Diese Einstellungen",
    ["Show where an option applies when you point at it"] = "Zeigen, wo eine Option wirkt, wenn du auf sie zeigst",
    ["Text size"] = "Textgröße",
    ["Default"] = "Standard",
    ["The item texts, the popup and these settings. The card's title follows the card's size."] =
        "Die Gegenstandstexte, das Fenster und diese Einstellungen. Der Titel der Tafel folgt ihrer Größe.",
    ["Accent color"] = "Akzentfarbe",
    ["The color of the place you're in"] = "Die Farbe des Ortes, an dem du bist",
    ["Custom"] = "Eigene",
    ["Language"] = "Sprache",
    ["Game language"] = "Spielsprache",
    ["Game language: %s"] = "Spielsprache: %s",
    ["Reload now"] = "Jetzt neu laden",

    -- Settings: the live picture, a place to try
    ["Click a place to see how the picture travels there."] = "Klicke auf einen Ort, um zu sehen, wie das Bild dorthin wandert.",
    ["Night has two steps: the evening's light, then the dark. Water too: swimming, then under water."] = "Nacht hat zwei Schritte: das Licht des Abends, dann die Dunkelheit. Wasser auch: schwimmen, dann unter Wasser.",
    ["Snowy mountains"] = "Verschneite Berge",

    -- Settings: tools
    ["See every place"] = "Jeden Ort ansehen",
    ["Print status"] = "Status ausgeben",
    ["Reset settings"] = "Einstellungen zurücksetzen",
    ["Click again to reset"] = "Zum Zurücksetzen erneut klicken",
    ["A tour of every kind of place on the card, a minute and a half long."] =
        "Eine Reise durch jede Art von Ort auf der Tafel, anderthalb Minuten lang.",
    ["Status lists the place, its biomes and your gear in chat: good to add to a bug report."] =
        "Der Status listet Ort, Biome und deine Ausrüstung im Chat auf: gut für einen Fehlerbericht.",
    ["Other addons"] = "Andere Addons",
    ["Look for zone addons"] = "Nach Zonen-Addons suchen",
    ["If another addon shows its own message for a new zone, choose which to keep. Asked by itself only once."] =
        "Zeigt ein anderes Addon eine eigene Meldung für eine neue Zone, wähle, welche bleibt. Von selbst wird nur einmal gefragt.",
    ["Chat commands"] = "Chatbefehle",
    ["these settings"] = "diese Einstellungen",
    ["this place again"] = "dieser Ort erneut",
    ["every kind of place, on the card"] = "jede Art von Ort, auf der Tafel",
    ["edit mode: move what's on the screen"] = "Bearbeitungsmodus: verschieben, was auf dem Bildschirm ist",
    ["the place and your gear, in chat"] = "der Ort und deine Ausrüstung, im Chat",
    ["what's new in the addon"] = "Neuigkeiten im Addon",

    -- Settings: about
    ["Some gear in WoW Forever only wakes in the right place: in snow, in haunted lands, at night, in the water."] =
        "Manche Ausrüstung in WoW Forever erwacht nur am richtigen Ort: im Schnee, in heimgesuchten Landen, bei Nacht, im Wasser.",
    ["Biome Synergy paints the place you enter and shows which of your items just woke, and what they give."] =
        "Biome Synergy malt den Ort, den du betrittst, und zeigt, welche deiner Gegenstände gerade erwacht sind und was sie geben.",
    ["Links"] = "Links",

    -- Settings: the sketch of where an option applies
    ["Over the world"] = "Über der Welt",
    ["With the card"] = "Mit der Tafel",
    ["Everywhere"] = "Überall",
    ["The {zone card}: the place's name over a living picture, when you enter a new place."] =
        "Die {Zonentafel}: der Name des Ortes über einem lebendigen Bild, wenn du einen neuen Ort betrittst.",
    ["{Whose land} it is, above the place's name."] = "{Wessen Land} es ist, über dem Namen des Ortes.",
    ["The card {takes the place of the game's own zone text}."] = "Die Tafel {ersetzt den Zonentext des Spiels}.",
    ["A card also for {a part of a zone} with a biome of its own: a city, a cave."] =
        "Eine Tafel auch für {einen Teil einer Zone} mit eigenem Biom: eine Stadt, eine Höhle.",
    ["A card for {where you are} when you log in or reload."] =
        "Eine Tafel für {den Ort, an dem du bist}, wenn du dich einloggst oder neu lädst.",
    ["Cards {in a fight} too, outdoors."] = "Tafeln auch {im Kampf}, im Freien.",
    ["{How long} the card stays."] = "{Wie lange} die Tafel bleibt.",
    ["{The card's size}, the gear under it too."] = "{Die Größe der Tafel}, auch die der Ausrüstung darunter.",
    ["{How wide} the picture reaches."] = "{Wie weit} das Bild reicht.",
    ["{The picture} behind the words: solid, or only a breath of it."] = "{Das Bild} hinter den Worten: voll oder nur ein Hauch davon.",
    ["Less snow, leaves and sparks {in the pictures}."] = "Weniger Schnee, Blätter und Funken {in den Bildern}.",
    ["{Black bars} above and below the world while the card shows."] =
        "{Schwarze Balken} über und unter der Welt, solange die Tafel zu sehen ist.",
    ["{How tall} the bars are."] = "{Wie hoch} die Balken sind.",
    ["The bars {in a fight} too."] = "Die Balken auch {im Kampf}.",
    ["On {a flight path}: black bars and a faded interface, the whole way."] = "Auf {einer Flugroute}: schwarze Balken und eine ausgeblendete Oberfläche, den ganzen Weg.",
    ["{Any input} of yours ends it for this flight, the camera's too."] = "{Jede Eingabe} beendet es für diesen Flug, auch die der Kamera.",
    ["{The whole interface} fades while the card shows, and comes back. A click on it brings it back at once."] = "{Die ganze Oberfläche} verblasst, solange die Tafel zu sehen ist, und kommt wieder. Ein Klick darauf holt sie sofort zurück.",
    ["{A line of story} under the place's name when gear wakes."] =
        "{Eine Zeile Erzählung} unter dem Namen des Ortes, wenn Ausrüstung erwacht.",
    ["Gear that {goes to rest} here, in gray."] = "Ausrüstung, die hier {zur Ruhe geht}, in Grau.",
    ["Gear {in your bags} that would wake here."] = "Ausrüstung {in deinen Taschen}, die hier erwachen würde.",
    ["The card when {you put on} gear that is awake here."] = "Die Tafel, wenn du Ausrüstung {anlegst}, die hier wach ist.",
    ["{Buffs and debuffs} the place gives you, beside your gear."] =
        "{Stärkungs- und Schwächungszauber}, die der Ort dir gibt, neben deiner Ausrüstung.",
    ["A card when {night falls} and {day breaks}."] = "Eine Tafel, wenn {die Nacht hereinbricht} und {der Tag anbricht}.",
    ["A card when you {go into the water} and come out."] = "Eine Tafel, wenn du {ins Wasser gehst} und wieder herauskommst.",
    ["{A sound} for each kind of place, as the card comes."] = "{Ein Klang} für jede Art von Ort, wenn die Tafel erscheint.",
    ["{Your gear} that would wake in the zone you point at."] = "{Deine Ausrüstung}, die in der Zone erwachen würde, auf die du zeigst.",
    ["{The biomes} under a zone's name as you point at it."] = "{Die Biome} unter dem Namen einer Zone, wenn du darauf zeigst.",
    ["{The biomes} under the place's name on the minimap."] = "{Die Biome} unter dem Namen des Ortes an der Minikarte.",
    ["{The button} on the minimap's edge."] = "{Die Schaltfläche} am Rand der Minikarte.",
    ["{Everything about the place} when you point at the button."] = "{Alles über den Ort}, wenn du auf die Schaltfläche zeigst.",
    ["{The button} stays where it is."] = "{Die Schaltfläche} bleibt, wo sie ist.",
    ["{The button} fades until you point at it."] = "{Die Schaltfläche} ist blass, bis du auf sie zeigst.",
    ["When {the button's little picture} moves."] = "Wann sich {das kleine Bild der Schaltfläche} bewegt.",
    ["{The words} of the gear, the popup and these settings."] = "{Die Texte} der Ausrüstung, des Fensters und dieser Einstellungen.",
    ["{The accent}: the card's title, the lines, these settings."] = "{Der Akzent}: der Titel der Tafel, die Linien, diese Einstellungen.",
    ["This update needs a full game restart: a reload isn't enough."] = "Dieses Update braucht einen Neustart des Spiels: Neuladen reicht nicht.",
    ["Sanctuary"] = "Sicheres Gebiet",
    ["PvP Area"] = "PvP-Gebiet",
    ["Contested Territory"] = "Umkämpftes Territorium",
    ["Combat Zone"] = "Kampfzone",
    ["Horde Territory"] = "Territorium der Horde",
    ["Alliance Territory"] = "Territorium der Allianz",
})
