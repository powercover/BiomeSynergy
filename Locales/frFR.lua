local _, BS = ...

-- Français (French). Each line pairs the addon's English text with its translation;
-- %d and %s stand for numbers and words filled in by the addon, in the same order as the English.
-- Grouped by where the addon shows them, in the order it does.
BS.Locale.Register("frFR", {
    -- Biomes, as they show side by side
    ["Forest and Grassland"] = "Forêt et prairie",
    ["Mountainous"] = "Montagneux",
    ["Snowy"] = "Enneigé",
    ["Desert"] = "Désert",
    ["Wasteland"] = "Terres désolées",
    ["Marsh and Swamp"] = "Marais et marécage",
    ["Haunted"] = "Hanté",
    ["Cavernous or Underground"] = "Caverneux ou souterrain",
    ["Volcanic"] = "Volcanique",
    ["Strongholds and Cities"] = "Forteresses et cités",
    ["Night"] = "Nuit",
    ["Day"] = "Jour",
    ["Water"] = "Eau",

    -- The zone card
    ["Nightfall"] = "Tombée de la nuit",
    ["Daybreak"] = "Lever du jour",
    ["Into the water"] = "Dans l'eau",
    ["Back on land"] = "Retour sur terre",
    ["in your bags"] = "dans vos sacs",
    ["use it here"] = "à utiliser ici",
    ["At rest"] = "Au repos",
    ["The place weighs on you"] = "Le lieu pèse sur vous",
    ["A gift of the place"] = "Un don du lieu",
    ["Your bags hold gear for this place"] = "Vos sacs contiennent de l'équipement pour ce lieu",
    ["The zone card"] = "Le tableau de zone",
    ["Drag it where you want it."] = "Faites-le glisser où vous voulez.",

    -- Lines of story, under the place's name
    ["The wilds answer your gear"] = "Les terres sauvages répondent à votre équipement",
    ["The mountains lend their strength"] = "Les montagnes vous prêtent leur force",
    ["The frost wakes your gear"] = "Le givre éveille votre équipement",
    ["The desert wind is with you"] = "Le vent du désert est avec vous",
    ["The wastes stir your gear"] = "Les terres désolées remuent votre équipement",
    ["The marsh breathes through your gear"] = "Le marais respire à travers votre équipement",
    ["The restless dead lend their power"] = "Les morts sans repos vous prêtent leur pouvoir",
    ["The deep stone hums in your gear"] = "La pierre profonde vibre dans votre équipement",
    ["The fire below feeds your gear"] = "Le feu des profondeurs nourrit votre équipement",
    ["These walls stand with you"] = "Ces murs se tiennent à vos côtés",
    ["The night wakes your gear"] = "La nuit éveille votre équipement",
    ["Daylight warms your gear"] = "La lumière du jour réchauffe votre équipement",
    ["The water carries you"] = "L'eau vous porte",
    ["This land remembers your gear"] = "Cette terre se souvient de votre équipement",

    -- What gear gives
    ["%s Attack Power"] = "%s à la puissance d'attaque",
    ["%s spell damage and healing"] = "%s aux dégâts et aux soins des sorts",
    ["%s healing, %s spell damage"] = "%s aux soins, %s aux dégâts des sorts",
    ["%s Frost and Shadow damage"] = "%s aux dégâts de Givre et d'Ombre",
    ["%s Fire damage on its strike"] = "%s points de dégâts de Feu à chaque coup porté",
    ["%s Spell Piercing"] = "%s à la pénétration des sorts",
    ["%s to all Resistances"] = "%s à toutes les résistances",
    ["%s Mana every 5 sec"] = "%s points de mana toutes les 5 s",
    ["%s Health every 5 sec"] = "%s points de vie toutes les 5 s",
    ["%s Mana when used"] = "%s points de mana à l'utilisation",
    ["%s Mana a second when used"] = "%s points de mana par seconde à l'utilisation",
    ["%s Health when used"] = "%s points de vie à l'utilisation",
    ["%s to all attributes"] = "%s à toutes les caractéristiques",
    ["%s Stamina"] = "%s Endurance",
    ["%s Strength"] = "%s Force",
    ["%s Intellect"] = "%s Intelligence",
    ["%s Spirit"] = "%s Esprit",
    ["%s stealth level"] = "%s au niveau de camouflage",
    ["%s critical strike chance"] = "%s de chances de coup critique",
    ["%s block chance"] = "%s de chances de bloquer",
    ["%s dodge chance"] = "%s de chances d'esquiver",
    ["%s chance of a holy shield"] = "%s de chances d'un bouclier sacré",
    ["%s movement speed"] = "%s de vitesse de déplacement",
    ["%s mounted speed"] = "%s de vitesse en monture",
    ["%s swim speed"] = "%s de vitesse de nage",
    ["%s breath underwater"] = "%s de respiration sous l'eau",
    ["%s slow on nearby enemies"] = "%s de ralentissement des ennemis proches",
    ["%s longer Well Fed"] = "%s de durée de Bien nourri",
    ["%s less damage taken"] = "%s de dégâts subis en moins",
    ["%s Nature damage when you block"] = "%s points de dégâts de Nature quand vous bloquez",
    ["%s critical strike chance after hits"] = "%s de chances de coup critique après des coups",
    ["Removes bleeds, diseases and poisons"] = "Dissipe les saignements, maladies et poisons",
    ["Works twice as often"] = "Agit deux fois plus souvent",
    ["Ready in half the hits"] = "Prêt en deux fois moins de coups",
    ["Restores twice the Mana"] = "Rend deux fois plus de mana",
    ["Heals twice as much"] = "Soigne deux fois plus",
    ["Twice the Mana while casting"] = "Deux fois plus de mana pendant l'incantation",

    -- Minimap button and its popup
    ["Left-click"] = "Clic gauche",
    ["Show this place again"] = "Montrer de nouveau ce lieu",
    ["Right-click"] = "Clic droit",
    ["Settings"] = "Options",
    ["Drag"] = "Glisser",
    ["Move this button"] = "Déplacer ce bouton",
    ["%dh %dm"] = "%d h %d min",
    ["%dm"] = "%d min",
    ["This place wakes: %s"] = "Ce lieu éveille : %s",
    ["Awake here"] = "Éveillé ici",
    ["Resting"] = "Au repos",
    ["In your bags, for here"] = "Dans vos sacs, pour ici",
    ["buff seen"] = "amélioration vue",
    ["Waits for: %s"] = "Attend : %s",
    ["No biome here that gear answers to"] = "Aucun biome ici auquel l'équipement répond",
    ["Night, day breaks in %s"] = "Nuit, le jour se lève dans %s",
    ["Day, night falls in %s"] = "Jour, la nuit tombe dans %s",
    ["Under water"] = "Sous l'eau",
    ["Swimming"] = "Nage",
    ["Nothing you wear answers to a biome, the night or water yet."] =
        "Rien de ce que vous portez ne répond encore à un biome, à la nuit ou à l'eau.",

    -- The biomes under the minimap's zone name
    ["The place's biomes"] = "Les biomes du lieu",

    -- Edit mode
    ["Edit mode"] = "Mode Édition",
    ["Guidelines"] = "Repères",
    ["Done"] = "Terminé",
    ["Drag to move. Right-click puts it back."] = "Glissez pour déplacer. Un clic droit le remet en place.",
    ["Edit mode waits until the fight is over."] = "Le mode Édition attend la fin du combat.",
    ["Zone card"] = "Tableau de zone",
    ["Biomes on the minimap"] = "Biomes sur la minicarte",

    -- Another addon that shows the zone's name
    ["Two addons show the zone's name"] = "Deux addons affichent le nom de la zone",
    ["Biome Synergy and %s both show something when you enter a new zone. Which do you want?"] =
        "Biome Synergy et %s affichent tous deux quelque chose quand vous entrez dans une nouvelle zone. Lequel voulez-vous ?",
    ["Use both"] = "Utiliser les deux",
    ["They work together. This is what happens if you close this window."] =
        "Ils fonctionnent ensemble. C'est ce qui se passe si vous fermez cette fenêtre.",
    ["Only Biome Synergy"] = "Seulement Biome Synergy",
    ["Turns %s off for all characters and reloads the game's windows."] =
        "Désactive %s pour tous les personnages et recharge l'interface du jeu.",
    ["Only %s"] = "Seulement %s",
    ["Turns our zone card off. The minimap button and the map text stay."] =
        "Désactive notre tableau de zone. Le bouton de la minicarte et le texte de la carte restent.",
    ["Reloading waits until the fight is over."] = "Le rechargement attend la fin du combat.",
    ["The zone card is off. The minimap button and the map text stay. /biome brings the card back."] =
        "Le tableau de zone est désactivé. Le bouton de la minicarte et le texte de la carte restent. /biome le fait revenir.",
    ["No other addon here shows its own message for a new zone."] =
        "Aucun autre addon n'affiche ici son propre message pour une nouvelle zone.",

    -- Chat
    ["Every setting is back to its default."] = "Chaque option est revenue à sa valeur par défaut.",
    ["Loading: files %.1f ms, then %.1f ms over %d frames, %.1f ms at most in one."] =
        "Chargement : fichiers %.1f ms, puis %.1f ms sur %d images, %.1f ms au plus pour une seule.",
    ["read from its tooltip"] = "lu dans son infobulle",
    ["The settings open when the fight is over."] = "Les options s'ouvrent à la fin du combat.",

    -- Settings: the sections on the left
    ["Synergy"] = "Synergie",
    ["Day, night and water"] = "Jour, nuit et eau",
    ["Sounds"] = "Sons",
    ["Maps"] = "Cartes",
    ["Appearance"] = "Apparence",
    ["Tools"] = "Outils",
    ["About"] = "À propos",
    ["Version %s  •  by %s"] = "Version %s  •  par %s",
    ["Coming soon"] = "Bientôt",

    -- What's new: a click on the version in About, or /biome news
    ["What's new"] = "Nouveautés",
    ["Got it"] = "Compris",
    ["The light of the hour"] = "La lumière de l'heure",
    ["The sun stands low at daybreak and before nightfall, and the land turns gold."] = "Le soleil est bas au lever du jour et avant la tombée de la nuit, et la terre se dore.",
    ["On the world map, point at a zone: it shows the gear of yours that would wake there."] = "Sur la carte du monde, survolez une zone : vous voyez quelles pièces de votre équipement s'y éveilleraient.",
    ["The card says whose land it is, above the place's name."] = "Le tableau dit à qui est la terre, au-dessus du nom du lieu.",
    ["Scenic flights, in Appearance: black bars and a faded interface for the whole flight. Move the mouse or type, and it's back."] = "Vols panoramiques, dans « Apparence » : des bandes noires et l'interface estompée pendant tout le vol. Bougez la souris ou écrivez, et elle revient.",
    ["Long names and long words fit, in every language and at any text size."] = "Les longs noms et les longs mots tiennent, dans toutes les langues et à toute taille de texte.",

    -- Settings: the zone card
    ["Show the card in a new place"] = "Montrer le tableau dans un nouveau lieu",
    ["The place's name over a living picture of it, with the gear that wakes there."] =
        "Le nom du lieu sur une image vivante de celui-ci, avec l'équipement qui s'y éveille.",
    ["Whose land it is, above the name"] = "À qui est cette terre, au-dessus du nom",
    ["In place of the game's zone text"] = "À la place du texte de zone du jeu",
    ["Off: the game's own text shows too. Small places inside a zone keep the game's text either way."] =
        "Désactivé : le texte du jeu s'affiche aussi. Les petits lieux d'une zone gardent le texte du jeu dans tous les cas.",
    ["Also for parts of a zone with a biome of their own"] = "Aussi pour les parties de zone ayant leur propre biome",
    ["Also when you log in or reload"] = "Aussi à la connexion ou au rechargement",
    ["Also in combat"] = "Aussi en combat",
    ["Outdoors only: never in a fight in a dungeon, a raid, a battleground or an arena."] =
        "En extérieur seulement : jamais en combat en donjon, en raid, sur un champ de bataille ou en arène.",
    ["Time on screen"] = "Durée à l'écran",
    ["%d seconds"] = "%d secondes",
    ["Show it now"] = "Montrer maintenant",
    ["Its look, the cinema's bars and the interface fading: Appearance. To move it: Edit mode, on the left."] =
        "Son aspect, les bandes du cinéma et l'interface qui s'estompe : Apparence. Pour le déplacer : mode Édition, à gauche.",

    -- Settings: synergy
    ["On the card"] = "Sur le tableau",
    ["A line of story when gear wakes"] = "Une ligne de récit quand l'équipement s'éveille",
    ["Such as \"%s\"."] = "Par exemple « %s ».",
    ["Also show gear that goes to rest"] = "Montrer aussi l'équipement qui retourne au repos",
    ["What was awake in the last place and isn't in this one, in gray."] =
        "Ce qui était éveillé dans le dernier lieu et ne l'est plus dans celui-ci, en gris.",
    ["Also gear in your bags"] = "Aussi l'équipement dans vos sacs",
    ["Gear you carry that would wake where you are, marked \"in your bags\"."] =
        "L'équipement que vous transportez et qui s'éveillerait ici, marqué « dans vos sacs ».",
    ["More cards"] = "Plus de tableaux",
    ["Show the card when you put on gear that is awake here"] = "Montrer le tableau quand vous équipez un objet éveillé ici",
    ["Show buffs and debuffs the place gives you"] = "Montrer les améliorations et affaiblissements que le lieu vous donne",
    ["New ones that come as the place changes and that nobody cast. Not in combat: the game hides them then."] =
        "Les nouveaux effets qui viennent avec le lieu et que personne n'a lancés. Pas en combat : le jeu les cache alors.",

    -- Settings: sounds
    ["Play sounds with the card"] = "Jouer des sons avec le tableau",
    ["Each kind of place has its own. Click a sound to choose another, or none; the arrow plays it."] =
        "Chaque type de lieu a le sien. Cliquez sur un son pour en choisir un autre, ou aucun ; la flèche le joue.",
    ["Places"] = "Lieux",
    ["Forest"] = "Forêt",
    ["Mountains"] = "Montagnes",
    ["Snow"] = "Neige",
    ["Marsh"] = "Marais",
    ["Cave"] = "Grotte",
    ["Volcano"] = "Volcan",
    ["City"] = "Cité",
    ["Your gear"] = "Votre équipement",
    ["Gear wakes"] = "Éveil",
    ["Every sound back to its own"] = "Rétablir chaque son",
    ["Loudness"] = "Volume",
    ["Which of the game's own volume sliders these sounds follow."] = "Le curseur de volume du jeu que ces sons suivent.",
    ["None"] = "Aucun son",
    ["Chime"] = "Carillon",
    ["Harp"] = "Harpe",
    ["Deep bell"] = "Cloche grave",
    ["Crystals"] = "Cristaux",
    ["Birds and a flute"] = "Oiseaux et flûte",
    ["Wind and a far horn"] = "Vent et cor lointain",
    ["Ice bells"] = "Clochettes de glace",
    ["Reed over the sand"] = "Roseau sur le sable",
    ["Hollow wind"] = "Vent creux",
    ["Frogs and bubbles"] = "Grenouilles et bulles",
    ["Ghostly voices"] = "Voix spectrales",
    ["Drops in the dark"] = "Gouttes dans le noir",
    ["Rumble and embers"] = "Grondement et braises",
    ["Town bells"] = "Cloches de la ville",
    ["Owl and crickets"] = "Hibou et grillons",
    ["Morning harp"] = "Harpe du matin",
    ["Under the surface"] = "Sous la surface",
    ["Out of the water"] = "Hors de l'eau",
    ["Effects"] = "Effets",
    ["Ambience"] = "Ambiance",
    ["Master"] = "Principal",

    -- Settings: day, night and water
    ["Nightfall and daybreak"] = "Tombée de la nuit et lever du jour",
    ["With matching gear"] = "Avec l'équipement adapté",
    ["Always"] = "Toujours",
    ["Never"] = "Jamais",
    ["With matching gear: only when something you wear works at that time, or in water."] =
        "Avec l'équipement adapté : seulement quand un objet que vous portez agit à ce moment-là, ou dans l'eau.",

    -- Settings: maps
    ["World map"] = "Carte du monde",
    ["Biomes under the zone's name"] = "Biomes sous le nom de la zone",
    ["The gear of yours that would wake there"] = "Votre équipement qui s'y éveillerait",
    ["Point at a zone on the map. Works with the game's map and with map addons that keep its label."] =
        "Survolez une zone sur la carte. Fonctionne avec la carte du jeu et les addons de carte qui gardent son étiquette.",
    ["Minimap"] = "Minicarte",
    ["Biomes under the place's name"] = "Biomes sous le nom du lieu",
    ["Wherever your minimap shows the name: the game's own, or a minimap addon's. Move it in Edit mode."] =
        "Là où votre minicarte affiche le nom : celle du jeu ou celle d'un addon. Déplacez-le en mode Édition.",
    ["A button on the minimap"] = "Un bouton sur la minicarte",
    ["Left-click: this place again. Right-click: these settings."] = "Clic gauche : ce lieu de nouveau. Clic droit : ces options.",
    ["Everything about the place on hover"] = "Tout sur le lieu au survol",
    ["Lock position"] = "Verrouiller la position",
    ["Fade until hovered"] = "Estompé jusqu'au survol",
    ["Moving picture"] = "Image animée",
    ["While hovered"] = "Au survol",
    ["Reset position"] = "Réinitialiser la position",

    -- Settings: appearance
    ["The card"] = "Le tableau",
    ["Size"] = "Taille",
    ["Width"] = "Largeur",
    ["Fits your screen"] = "Adapté à votre écran",
    ["Picture opacity"] = "Opacité de l'image",
    ["Words only"] = "Mots seuls",
    ["100% is a solid picture. Click \"Show it now\" to see it over the game."] =
        "100 % indique une image pleine. Cliquez sur « Montrer maintenant » pour la voir au-dessus du jeu.",
    ["Calmer pictures"] = "Images plus calmes",
    ["Less snow, leaves and sparks, and fewer frames a second. For older computers, or quieter eyes."] =
        "Moins de neige, de feuilles et d'étincelles, et moins d'images par seconde. Pour les ordinateurs anciens, ou les yeux las.",
    ["Cinema"] = "Cinéma",
    ["On the ground, while the card shows"] = "Au sol, pendant que le tableau s'affiche",
    ["Black bars above and below the world"] = "Bandes noires au-dessus et au-dessous du monde",
    ["Height"] = "Hauteur",
    ["Also in a fight"] = "Aussi en combat",
    ["Fade the interface while the card shows"] = "Estomper l'interface pendant que le tableau s'affiche",
    ["Windows stay open and work; a click on the interface brings it back whole. Never in a fight, a dungeon or a raid."] = "Les fenêtres restent ouvertes et fonctionnent ; un clic sur l'interface la fait revenir. Jamais en combat, en donjon ou en raid.",
    ["Scenic flights"] = "Vols panoramiques",
    ["On a flight path, for the whole flight: black bars, and the interface faded."] = "Sur un trajet aérien, pendant tout le vol : des bandes noires et l'interface estompée.",
    ["Move the mouse, press a key or type, and it's back at once."] = "Bougez la souris, appuyez sur une touche ou écrivez, et elle revient aussitôt.",
    ["Any input ends it"] = "Se termine à la moindre action",
    ["Turning or zooming the camera too: an ordinary flight from then on. Off: the interface only comes back for some seconds."] = "Tourner la caméra ou zoomer aussi : c'est ensuite un vol ordinaire. Désactivé : l'interface ne revient que quelques secondes.",
    ["How much stays"] = "Ce qui reste",
    ["Nothing"] = "Rien",
    ["These settings"] = "Ces options",
    ["Show where an option applies when you point at it"] = "Montrer où une option s'applique quand vous la survolez",
    ["Text size"] = "Taille du texte",
    ["Default"] = "Par défaut",
    ["The item texts, the popup and these settings. The card's title follows the card's size."] =
        "Les textes des objets, la fenêtre et ces options. Le titre du tableau suit la taille du tableau.",
    ["Accent color"] = "Couleur d'accent",
    ["The color of the place you're in"] = "La couleur du lieu où vous êtes",
    ["Custom"] = "Personnalisée",
    ["Language"] = "Langue",
    ["Game language"] = "Langue du jeu",
    ["Game language: %s"] = "Langue du jeu : %s",
    ["Reload now"] = "Recharger maintenant",

    -- Settings: the live picture, a place to try
    ["Click a place to see how the picture travels there."] = "Cliquez sur un lieu pour voir comment l'image s'y rend.",
    ["Night has two steps: the evening's light, then the dark. Water too: swimming, then under water."] = "La nuit a deux étapes : la lumière du soir, puis l'obscurité. L'eau aussi : la nage, puis sous l'eau.",
    ["Snowy mountains"] = "Montagnes enneigées",

    -- Settings: tools
    ["See every place"] = "Voir chaque lieu",
    ["Print status"] = "Afficher l'état",
    ["Reset settings"] = "Réinitialiser les options",
    ["Click again to reset"] = "Cliquez encore pour réinitialiser",
    ["A tour of every kind of place on the card, a minute and a half long."] =
        "Une visite de chaque type de lieu sur le tableau, d'une minute et demie.",
    ["Status lists the place, its biomes and your gear in chat: good to add to a bug report."] =
        "L'état liste le lieu, ses biomes et votre équipement dans la discussion : utile pour un rapport de bug.",
    ["Other addons"] = "Autres addons",
    ["Look for zone addons"] = "Chercher des addons de zone",
    ["If another addon shows its own message for a new zone, choose which to keep. Asked by itself only once."] =
        "Si un autre addon affiche son propre message pour une nouvelle zone, choisissez lequel garder. Demandé d'office une seule fois.",
    ["Chat commands"] = "Commandes de discussion",
    ["these settings"] = "ces options",
    ["this place again"] = "ce lieu de nouveau",
    ["every kind of place, on the card"] = "chaque type de lieu, sur le tableau",
    ["edit mode: move what's on the screen"] = "mode Édition : déplacer ce qui est à l'écran",
    ["the place and your gear, in chat"] = "le lieu et votre équipement, dans la discussion",
    ["what's new in the addon"] = "les nouveautés de l'addon",

    -- Settings: about
    ["Some gear in WoW Forever only wakes in the right place: in snow, in haunted lands, at night, in the water."] =
        "Dans WoW Forever, certains objets ne s'éveillent qu'au bon endroit : dans la neige, sur les terres hantées, la nuit, dans l'eau.",
    ["Biome Synergy paints the place you enter and shows which of your items just woke, and what they give."] =
        "Biome Synergy peint le lieu où vous entrez et montre quels objets viennent de s'éveiller, et ce qu'ils donnent.",
    ["Links"] = "Liens",

    -- Settings: the sketch of where an option applies
    ["Over the world"] = "Au-dessus du monde",
    ["With the card"] = "Avec le tableau",
    ["Everywhere"] = "Partout",
    ["The {zone card}: the place's name over a living picture, when you enter a new place."] =
        "Le {tableau de zone} : le nom du lieu sur une image vivante, quand vous entrez dans un nouveau lieu.",
    ["{Whose land} it is, above the place's name."] = "{À qui est cette terre}, au-dessus du nom du lieu.",
    ["The card {takes the place of the game's own zone text}."] = "Le tableau {remplace le texte de zone du jeu}.",
    ["A card also for {a part of a zone} with a biome of its own: a city, a cave."] =
        "Un tableau aussi pour {une partie de zone} ayant son propre biome : une cité, une grotte.",
    ["A card for {where you are} when you log in or reload."] =
        "Un tableau pour {l'endroit où vous êtes} à la connexion ou au rechargement.",
    ["Cards {in a fight} too, outdoors."] = "Des tableaux aussi {en combat}, en extérieur.",
    ["{How long} the card stays."] = "{Combien de temps} le tableau reste.",
    ["{The card's size}, the gear under it too."] = "{La taille du tableau}, et de l'équipement en dessous.",
    ["{How wide} the picture reaches."] = "{Jusqu'où} l'image s'étend.",
    ["{The picture} behind the words: solid, or only a breath of it."] = "{L'image} derrière les mots : pleine, ou seulement un souffle.",
    ["Less snow, leaves and sparks {in the pictures}."] = "Moins de neige, de feuilles et d'étincelles {dans les images}.",
    ["{Black bars} above and below the world while the card shows."] =
        "Des {bandes noires} au-dessus et au-dessous du monde pendant que le tableau s'affiche.",
    ["{How tall} the bars are."] = "{La hauteur} des bandes.",
    ["The bars {in a fight} too."] = "Les bandes aussi {en combat}.",
    ["On {a flight path}: black bars and a faded interface, the whole way."] = "Sur {un trajet aérien} : des bandes noires et l'interface estompée, tout du long.",
    ["{Any input} of yours ends it for this flight, the camera's too."] = "{La moindre action} y met fin pour ce vol, celle de la caméra aussi.",
    ["{The whole interface} fades while the card shows, and comes back. A click on it brings it back at once."] = "{Toute l'interface} s'estompe pendant que le tableau s'affiche, puis revient. Un clic dessus la fait revenir aussitôt.",
    ["{A line of story} under the place's name when gear wakes."] =
        "{Une ligne de récit} sous le nom du lieu quand l'équipement s'éveille.",
    ["Gear that {goes to rest} here, in gray."] = "L'équipement qui {retourne au repos} ici, en gris.",
    ["Gear {in your bags} that would wake here."] = "L'équipement {dans vos sacs} qui s'éveillerait ici.",
    ["The card when {you put on} gear that is awake here."] = "Le tableau quand {vous équipez} un objet éveillé ici.",
    ["{Buffs and debuffs} the place gives you, beside your gear."] =
        "{Les améliorations et affaiblissements} que le lieu vous donne, à côté de votre équipement.",
    ["A card when {night falls} and {day breaks}."] = "Un tableau quand {la nuit tombe} et quand {le jour se lève}.",
    ["A card when you {go into the water} and come out."] = "Un tableau quand vous {entrez dans l'eau} et quand vous en sortez.",
    ["{A sound} for each kind of place, as the card comes."] = "{Un son} pour chaque type de lieu, à l'arrivée du tableau.",
    ["{Your gear} that would wake in the zone you point at."] = "{Votre équipement} qui s'éveillerait dans la zone que vous survolez.",
    ["{The biomes} under a zone's name as you point at it."] = "{Les biomes} sous le nom d'une zone quand vous la survolez.",
    ["{The biomes} under the place's name on the minimap."] = "{Les biomes} sous le nom du lieu sur la minicarte.",
    ["{The button} on the minimap's edge."] = "{Le bouton} au bord de la minicarte.",
    ["{Everything about the place} when you point at the button."] = "{Tout sur le lieu} quand vous survolez le bouton.",
    ["{The button} stays where it is."] = "{Le bouton} reste où il est.",
    ["{The button} fades until you point at it."] = "{Le bouton} s'estompe jusqu'à ce que vous le survoliez.",
    ["When {the button's little picture} moves."] = "Quand {la petite image du bouton} bouge.",
    ["{The words} of the gear, the popup and these settings."] = "{Les textes} de l'équipement, de la fenêtre et de ces options.",
    ["{The accent}: the card's title, the lines, these settings."] = "{L'accent} : le titre du tableau, les lignes, ces options.",
    ["This update needs a full game restart: a reload isn't enough."] = "Cette mise à jour demande un redémarrage du jeu : un rechargement ne suffit pas.",
    ["Sanctuary"] = "Sanctuaire",
    ["PvP Area"] = "Zone JcJ",
    ["Contested Territory"] = "Territoire contesté",
    ["Combat Zone"] = "Zone de combat",
    ["Horde Territory"] = "Territoire : Horde",
    ["Alliance Territory"] = "Territoire : Alliance",
})
