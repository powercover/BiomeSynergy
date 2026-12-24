local _, BS = ...

-- Italiano (Italian). Each line pairs the addon's English text with its translation;
-- %d and %s stand for numbers and words filled in by the addon, in the same order as the English.
-- Grouped by where the addon shows them, in the order it does.
BS.Locale.Register("itIT", {
    -- Biomes, as they show side by side
    ["Forest and Grassland"] = "Foresta e prateria",
    ["Mountainous"] = "Montuoso",
    ["Snowy"] = "Innevato",
    ["Desert"] = "Deserto",
    ["Wasteland"] = "Terre desolate",
    ["Marsh and Swamp"] = "Palude e acquitrino",
    ["Haunted"] = "Infestato",
    ["Cavernous or Underground"] = "Caverne o sottosuolo",
    ["Volcanic"] = "Vulcanico",
    ["Strongholds and Cities"] = "Roccaforti e città",
    ["Night"] = "Notte",
    ["Day"] = "Giorno",
    ["Water"] = "Acqua",

    -- The zone card
    ["Nightfall"] = "Calar della notte",
    ["Daybreak"] = "Alba",
    ["Into the water"] = "In acqua",
    ["Back on land"] = "Di nuovo a terra",
    ["in your bags"] = "nelle tue borse",
    ["use it here"] = "da usare qui",
    ["At rest"] = "A riposo",
    ["The place weighs on you"] = "Il luogo ti pesa addosso",
    ["A gift of the place"] = "Un dono del luogo",
    ["Your bags hold gear for this place"] = "Le tue borse hanno equipaggiamento per questo luogo",
    ["The zone card"] = "Il quadro di zona",
    ["Drag it where you want it."] = "Trascinalo dove vuoi.",

    -- Lines of story, under the place's name
    ["The wilds answer your gear"] = "Le terre selvagge rispondono al tuo equipaggiamento",
    ["The mountains lend their strength"] = "Le montagne ti prestano la loro forza",
    ["The frost wakes your gear"] = "Il gelo desta il tuo equipaggiamento",
    ["The desert wind is with you"] = "Il vento del deserto è con te",
    ["The wastes stir your gear"] = "Le terre desolate scuotono il tuo equipaggiamento",
    ["The marsh breathes through your gear"] = "La palude respira attraverso il tuo equipaggiamento",
    ["The restless dead lend their power"] = "I morti senza pace ti prestano il loro potere",
    ["The deep stone hums in your gear"] = "La pietra profonda vibra nel tuo equipaggiamento",
    ["The fire below feeds your gear"] = "Il fuoco delle profondità nutre il tuo equipaggiamento",
    ["These walls stand with you"] = "Queste mura sono al tuo fianco",
    ["The night wakes your gear"] = "La notte desta il tuo equipaggiamento",
    ["Daylight warms your gear"] = "La luce del giorno scalda il tuo equipaggiamento",
    ["The water carries you"] = "L'acqua ti porta",
    ["This land remembers your gear"] = "Questa terra ricorda il tuo equipaggiamento",

    -- What gear gives
    ["%s Attack Power"] = "%s Potenza d'Attacco",
    ["%s spell damage and healing"] = "%s danni e cure degli incantesimi",
    ["%s healing, %s spell damage"] = "%s cure, %s danni degli incantesimi",
    ["%s Frost and Shadow damage"] = "%s danni da Gelo e da Ombra",
    ["%s Fire damage on its strike"] = "%s danni da Fuoco a ogni suo colpo",
    ["%s Spell Piercing"] = "%s Penetrazione degli incantesimi",
    ["%s to all Resistances"] = "%s a tutte le resistenze",
    ["%s Mana every 5 sec"] = "%s Mana ogni 5 s",
    ["%s Health every 5 sec"] = "%s Salute ogni 5 s",
    ["%s Mana when used"] = "%s Mana all'uso",
    ["%s Mana a second when used"] = "%s Mana al secondo all'uso",
    ["%s Health when used"] = "%s Salute all'uso",
    ["%s to all attributes"] = "%s a tutte le caratteristiche",
    ["%s Stamina"] = "%s Tempra",
    ["%s Strength"] = "%s Forza",
    ["%s Intellect"] = "%s Intelletto",
    ["%s Spirit"] = "%s Spirito",
    ["%s stealth level"] = "%s livello di Furtività",
    ["%s critical strike chance"] = "%s probabilità di critico",
    ["%s block chance"] = "%s probabilità di blocco",
    ["%s dodge chance"] = "%s probabilità di schivata",
    ["%s chance of a holy shield"] = "%s probabilità di uno scudo sacro",
    ["%s movement speed"] = "%s velocità di movimento",
    ["%s mounted speed"] = "%s velocità in sella",
    ["%s swim speed"] = "%s velocità di nuoto",
    ["%s breath underwater"] = "%s respiro sott'acqua",
    ["%s slow on nearby enemies"] = "%s rallentamento dei nemici vicini",
    ["%s longer Well Fed"] = "%s durata di Ben Nutrito",
    ["%s less damage taken"] = "%s danni subiti in meno",
    ["%s Nature damage when you block"] = "%s danni da Natura quando blocchi",
    ["%s critical strike chance after hits"] = "%s probabilità di critico dopo i colpi",
    ["Removes bleeds, diseases and poisons"] = "Rimuove sanguinamenti, malattie e veleni",
    ["Works twice as often"] = "Agisce due volte più spesso",
    ["Ready in half the hits"] = "Pronto con metà dei colpi",
    ["Restores twice the Mana"] = "Ripristina il doppio del Mana",
    ["Heals twice as much"] = "Cura il doppio",
    ["Twice the Mana while casting"] = "Il doppio del Mana mentre lanci incantesimi",

    -- Minimap button and its popup
    ["Left-click"] = "Clic sinistro",
    ["Show this place again"] = "Mostra di nuovo questo luogo",
    ["Right-click"] = "Clic destro",
    ["Settings"] = "Impostazioni",
    ["Drag"] = "Trascina",
    ["Move this button"] = "Sposta questo pulsante",
    ["%dh %dm"] = "%d h %d min",
    ["%dm"] = "%d min",
    ["This place wakes: %s"] = "Questo luogo desta: %s",
    ["Awake here"] = "Desto qui",
    ["Resting"] = "A riposo",
    ["In your bags, for here"] = "Nelle tue borse, per qui",
    ["buff seen"] = "beneficio visto",
    ["Waits for: %s"] = "Attende: %s",
    ["No biome here that gear answers to"] = "Nessun bioma qui a cui l'equipaggiamento risponde",
    ["Night, day breaks in %s"] = "Notte, il giorno sorge tra %s",
    ["Day, night falls in %s"] = "Giorno, la notte cala tra %s",
    ["Under water"] = "Sott'acqua",
    ["Swimming"] = "Nuoto",
    ["Nothing you wear answers to a biome, the night or water yet."] =
        "Niente di ciò che indossi risponde ancora a un bioma, alla notte o all'acqua.",

    -- The biomes under the minimap's zone name
    ["The place's biomes"] = "I biomi del luogo",

    -- Edit mode
    ["Edit mode"] = "Modalità Modifica",
    ["Guidelines"] = "Linee guida",
    ["Done"] = "Fine",
    ["Drag to move. Right-click puts it back."] = "Trascina per spostare. Clic destro lo rimette a posto.",
    ["Edit mode waits until the fight is over."] = "La Modalità Modifica attende la fine del combattimento.",
    ["Zone card"] = "Quadro di zona",
    ["Biomes on the minimap"] = "Biomi sulla minimappa",

    -- Another addon that shows the zone's name
    ["Two addons show the zone's name"] = "Due addon mostrano il nome della zona",
    ["Biome Synergy and %s both show something when you enter a new zone. Which do you want?"] =
        "Biome Synergy e %s mostrano entrambi qualcosa quando entri in una nuova zona. Quale vuoi?",
    ["Use both"] = "Usa entrambi",
    ["They work together. This is what happens if you close this window."] =
        "Funzionano insieme. È ciò che accade se chiudi questa finestra.",
    ["Only Biome Synergy"] = "Solo Biome Synergy",
    ["Turns %s off for all characters and reloads the game's windows."] =
        "Disattiva %s per tutti i personaggi e ricarica l'interfaccia del gioco.",
    ["Only %s"] = "Solo %s",
    ["Turns our zone card off. The minimap button and the map text stay."] =
        "Disattiva il nostro quadro di zona. Il pulsante della minimappa e il testo della mappa restano.",
    ["Reloading waits until the fight is over."] = "Il ricaricamento attende la fine del combattimento.",
    ["The zone card is off. The minimap button and the map text stay. /biome brings the card back."] =
        "Il quadro di zona è disattivato. Il pulsante della minimappa e il testo della mappa restano. /biome lo riporta.",
    ["No other addon here shows its own message for a new zone."] =
        "Nessun altro addon qui mostra un proprio messaggio per una nuova zona.",

    -- Chat
    ["Every setting is back to its default."] = "Ogni impostazione è tornata al valore predefinito.",
    ["Loading: files %.1f ms, then %.1f ms over %d frames, %.1f ms at most in one."] =
        "Caricamento: file %.1f ms, poi %.1f ms in %d fotogrammi, %.1f ms al massimo in uno.",
    ["read from its tooltip"] = "letto dalla sua descrizione",
    ["The settings open when the fight is over."] = "Le impostazioni si aprono alla fine del combattimento.",

    -- Settings: the sections on the left
    ["Synergy"] = "Sinergia",
    ["Day, night and water"] = "Giorno, notte e acqua",
    ["Sounds"] = "Suoni",
    ["Maps"] = "Mappe",
    ["Appearance"] = "Aspetto",
    ["Tools"] = "Strumenti",
    ["About"] = "Informazioni",
    ["Version %s  •  by %s"] = "Versione %s  •  di %s",
    ["Coming soon"] = "Prossimamente",

    -- What's new: a click on the version in About, or /biome news
    ["What's new"] = "Novità",
    ["Got it"] = "Ho capito",
    ["The light of the hour"] = "La luce dell'ora",
    ["The sun stands low at daybreak and before nightfall, and the land turns gold."] = "All'alba e prima del calar della notte il sole è basso, e la terra si fa dorata.",
    ["On the world map, point at a zone: it shows the gear of yours that would wake there."] = "Sulla mappa del mondo, indica una zona e vedrai quale parte del tuo equipaggiamento vi si desterebbe.",
    ["The card says whose land it is, above the place's name."] = "Il quadro dice di chi è la terra, sopra il nome del luogo.",
    ["Scenic flights, in Appearance: black bars and a faded interface for the whole flight. Move the mouse or type, and it's back."] = "Voli panoramici, in «Aspetto»: bande nere e l'interfaccia sfumata per tutto il volo. Muovi il mouse o scrivi, e torna.",
    ["Long names and long words fit, in every language and at any text size."] = "Nomi e parole lunghi ci stanno, in ogni lingua e con ogni dimensione del testo.",

    -- Settings: the zone card
    ["Show the card in a new place"] = "Mostra il quadro in un nuovo luogo",
    ["The place's name over a living picture of it, with the gear that wakes there."] =
        "Il nome del luogo su un'immagine viva di esso, con l'equipaggiamento che vi si desta.",
    ["Whose land it is, above the name"] = "Di chi è la terra, sopra il nome",
    ["In place of the game's zone text"] = "Al posto del testo di zona del gioco",
    ["Off: the game's own text shows too. Small places inside a zone keep the game's text either way."] =
        "Disattivato: appare anche il testo del gioco. I piccoli luoghi dentro una zona mantengono comunque il testo del gioco.",
    ["Also for parts of a zone with a biome of their own"] = "Anche per parti di zona con un bioma tutto loro",
    ["Also when you log in or reload"] = "Anche all'accesso o al ricaricamento",
    ["Also in combat"] = "Anche in combattimento",
    ["Outdoors only: never in a fight in a dungeon, a raid, a battleground or an arena."] =
        "Solo all'aperto: mai in combattimento in spedizioni, incursioni, campi di battaglia o arene.",
    ["Time on screen"] = "Tempo sullo schermo",
    ["%d seconds"] = "%d secondi",
    ["Show it now"] = "Mostra ora",
    ["Its look, the cinema's bars and the interface fading: Appearance. To move it: Edit mode, on the left."] =
        "Il suo aspetto, le bande del cinema e la dissolvenza dell'interfaccia: Aspetto. Per spostarlo: Modalità Modifica, a sinistra.",

    -- Settings: synergy
    ["On the card"] = "Sul quadro",
    ["A line of story when gear wakes"] = "Una riga di racconto quando l'equipaggiamento si desta",
    ["Such as \"%s\"."] = "Ad esempio «%s».",
    ["Also show gear that goes to rest"] = "Mostra anche l'equipaggiamento che torna a riposo",
    ["What was awake in the last place and isn't in this one, in gray."] =
        "Ciò che era desto nell'ultimo luogo e non lo è in questo, in grigio.",
    ["Also gear in your bags"] = "Anche l'equipaggiamento nelle tue borse",
    ["Gear you carry that would wake where you are, marked \"in your bags\"."] =
        "L'equipaggiamento che porti con te e che qui si desterebbe, segnato «nelle tue borse».",
    ["More cards"] = "Altri quadri",
    ["Show the card when you put on gear that is awake here"] = "Mostra il quadro quando indossi equipaggiamento desto qui",
    ["Show buffs and debuffs the place gives you"] = "Mostra i benefici e le penalità che il luogo ti dà",
    ["New ones that come as the place changes and that nobody cast. Not in combat: the game hides them then."] =
        "Quelli nuovi che arrivano col cambiare del luogo e che nessuno ha lanciato. Non in combattimento: il gioco allora li nasconde.",

    -- Settings: sounds
    ["Play sounds with the card"] = "Riproduci suoni con il quadro",
    ["Each kind of place has its own. Click a sound to choose another, or none; the arrow plays it."] =
        "Ogni tipo di luogo ha il suo. Clicca su un suono per sceglierne un altro, o nessuno; la freccia lo riproduce.",
    ["Places"] = "Luoghi",
    ["Forest"] = "Foresta",
    ["Mountains"] = "Montagne",
    ["Snow"] = "Neve",
    ["Marsh"] = "Palude",
    ["Cave"] = "Grotta",
    ["Volcano"] = "Vulcano",
    ["City"] = "Città",
    ["Your gear"] = "Il tuo equipaggiamento",
    ["Gear wakes"] = "Risveglio",
    ["Every sound back to its own"] = "Ripristina ogni suono",
    ["Loudness"] = "Volume",
    ["Which of the game's own volume sliders these sounds follow."] = "Quale cursore del volume del gioco seguono questi suoni.",
    ["None"] = "Nessun suono",
    ["Chime"] = "Rintocco",
    ["Harp"] = "Arpa",
    ["Deep bell"] = "Campana profonda",
    ["Crystals"] = "Cristalli",
    ["Birds and a flute"] = "Uccelli e un flauto",
    ["Wind and a far horn"] = "Vento e un corno lontano",
    ["Ice bells"] = "Campanelli di ghiaccio",
    ["Reed over the sand"] = "Canna sulla sabbia",
    ["Hollow wind"] = "Vento cavo",
    ["Frogs and bubbles"] = "Rane e bolle",
    ["Ghostly voices"] = "Voci spettrali",
    ["Drops in the dark"] = "Gocce nel buio",
    ["Rumble and embers"] = "Rombo e braci",
    ["Town bells"] = "Campane della città",
    ["Owl and crickets"] = "Gufo e grilli",
    ["Morning harp"] = "Arpa del mattino",
    ["Under the surface"] = "Sotto la superficie",
    ["Out of the water"] = "Fuori dall'acqua",
    ["Effects"] = "Effetti",
    ["Ambience"] = "Ambiente",
    ["Master"] = "Principale",

    -- Settings: day, night and water
    ["Nightfall and daybreak"] = "Calar della notte e alba",
    ["With matching gear"] = "Con l'equipaggiamento adatto",
    ["Always"] = "Sempre",
    ["Never"] = "Mai",
    ["With matching gear: only when something you wear works at that time, or in water."] =
        "Con l'equipaggiamento adatto: solo quando qualcosa che indossi agisce in quel momento, o in acqua.",

    -- Settings: maps
    ["World map"] = "Mappa del mondo",
    ["Biomes under the zone's name"] = "Biomi sotto il nome della zona",
    ["The gear of yours that would wake there"] = "Il tuo equipaggiamento che si desterebbe lì",
    ["Point at a zone on the map. Works with the game's map and with map addons that keep its label."] =
        "Passa il puntatore su una zona della mappa. Funziona con la mappa del gioco e con gli addon che ne mantengono l'etichetta.",
    ["Minimap"] = "Minimappa",
    ["Biomes under the place's name"] = "Biomi sotto il nome del luogo",
    ["Wherever your minimap shows the name: the game's own, or a minimap addon's. Move it in Edit mode."] =
        "Ovunque la minimappa mostri il nome: quella del gioco o quella di un addon. Spostalo in Modalità Modifica.",
    ["A button on the minimap"] = "Un pulsante sulla minimappa",
    ["Left-click: this place again. Right-click: these settings."] =
        "Clic sinistro: di nuovo questo luogo. Clic destro: queste impostazioni.",
    ["Everything about the place on hover"] = "Tutto sul luogo al passaggio del puntatore",
    ["Lock position"] = "Blocca posizione",
    ["Fade until hovered"] = "Sbiadito fino al passaggio del puntatore",
    ["Moving picture"] = "Immagine animata",
    ["While hovered"] = "Al passaggio del puntatore",
    ["Reset position"] = "Ripristina posizione",

    -- Settings: appearance
    ["The card"] = "Il quadro",
    ["Size"] = "Dimensione",
    ["Width"] = "Larghezza",
    ["Fits your screen"] = "Adatta allo schermo",
    ["Picture opacity"] = "Opacità dell'immagine",
    ["Words only"] = "Solo parole",
    ["100% is a solid picture. Click \"Show it now\" to see it over the game."] =
        "100% indica un'immagine piena. Clicca su «Mostra ora» per vederla sopra il gioco.",
    ["Calmer pictures"] = "Immagini più calme",
    ["Less snow, leaves and sparks, and fewer frames a second. For older computers, or quieter eyes."] =
        "Meno neve, foglie e scintille, e meno fotogrammi al secondo. Per computer più vecchi, o occhi più tranquilli.",
    ["Cinema"] = "Cinema",
    ["On the ground, while the card shows"] = "A terra, mentre il quadro è visibile",
    ["Black bars above and below the world"] = "Bande nere sopra e sotto il mondo",
    ["Height"] = "Altezza",
    ["Also in a fight"] = "Anche in combattimento",
    ["Fade the interface while the card shows"] = "Sfuma l'interfaccia mentre il quadro è visibile",
    ["Windows stay open and work; a click on the interface brings it back whole. Never in a fight, a dungeon or a raid."] = "Le finestre restano aperte e funzionano; un clic sull'interfaccia la riporta intera. Mai in combattimento, in spedizione o in incursione.",
    ["Scenic flights"] = "Voli panoramici",
    ["On a flight path, for the whole flight: black bars, and the interface faded."] = "Su una rotta di volo, per tutto il volo: bande nere e l'interfaccia sfumata.",
    ["Move the mouse, press a key or type, and it's back at once."] = "Muovi il mouse, premi un tasto o scrivi, e torna subito.",
    ["Any input ends it"] = "Finisce a qualsiasi tuo comando",
    ["Turning or zooming the camera too: an ordinary flight from then on. Off: the interface only comes back for some seconds."] = "Anche girando o zoomando la telecamera: da lì in poi è un volo normale. Disattivato: l'interfaccia torna solo per qualche secondo.",
    ["How much stays"] = "Quanto resta",
    ["Nothing"] = "Niente",
    ["These settings"] = "Queste impostazioni",
    ["Show where an option applies when you point at it"] = "Mostra dove si applica un'opzione quando ci passi sopra il puntatore",
    ["Text size"] = "Dimensione del testo",
    ["Default"] = "Predefinito",
    ["The item texts, the popup and these settings. The card's title follows the card's size."] =
        "I testi degli oggetti, la finestra e queste impostazioni. Il titolo del quadro segue la dimensione del quadro.",
    ["Accent color"] = "Colore d'accento",
    ["The color of the place you're in"] = "Il colore del luogo in cui sei",
    ["Custom"] = "Personalizzato",
    ["Language"] = "Lingua",
    ["Game language"] = "Lingua del gioco",
    ["Game language: %s"] = "Lingua del gioco: %s",
    ["Reload now"] = "Ricarica ora",

    -- Settings: the live picture, a place to try
    ["Click a place to see how the picture travels there."] = "Clicca su un luogo per vedere come l'immagine ci arriva.",
    ["Night has two steps: the evening's light, then the dark. Water too: swimming, then under water."] = "La notte ha due passi: la luce della sera, poi il buio. Anche l'acqua: il nuoto, poi sott'acqua.",
    ["Snowy mountains"] = "Montagne innevate",

    -- Settings: tools
    ["See every place"] = "Vedi ogni luogo",
    ["Print status"] = "Stampa lo stato",
    ["Reset settings"] = "Ripristina impostazioni",
    ["Click again to reset"] = "Clicca di nuovo per reimpostare",
    ["A tour of every kind of place on the card, a minute and a half long."] =
        "Un giro di ogni tipo di luogo sul quadro, lungo un minuto e mezzo.",
    ["Status lists the place, its biomes and your gear in chat: good to add to a bug report."] =
        "Lo stato elenca in chat il luogo, i suoi biomi e il tuo equipaggiamento: utile per una segnalazione di bug.",
    ["Other addons"] = "Altri addon",
    ["Look for zone addons"] = "Cerca addon di zona",
    ["If another addon shows its own message for a new zone, choose which to keep. Asked by itself only once."] =
        "Se un altro addon mostra un proprio messaggio per una nuova zona, scegli quale tenere. Chiesto da sé solo una volta.",
    ["Chat commands"] = "Comandi della chat",
    ["these settings"] = "queste impostazioni",
    ["this place again"] = "di nuovo questo luogo",
    ["every kind of place, on the card"] = "ogni tipo di luogo, sul quadro",
    ["edit mode: move what's on the screen"] = "Modalità Modifica: sposta ciò che è sullo schermo",
    ["the place and your gear, in chat"] = "il luogo e il tuo equipaggiamento, in chat",
    ["what's new in the addon"] = "le novità dell'addon",

    -- Settings: about
    ["Some gear in WoW Forever only wakes in the right place: in snow, in haunted lands, at night, in the water."] =
        "In WoW Forever alcuni equipaggiamenti si destano solo nel luogo giusto: nella neve, nelle terre infestate, di notte, in acqua.",
    ["Biome Synergy paints the place you enter and shows which of your items just woke, and what they give."] =
        "Biome Synergy dipinge il luogo in cui entri e mostra quali tuoi oggetti si sono appena destati, e cosa danno.",
    ["Links"] = "Collegamenti",

    -- Settings: the sketch of where an option applies
    ["Over the world"] = "Sopra il mondo",
    ["With the card"] = "Con il quadro",
    ["Everywhere"] = "Ovunque",
    ["The {zone card}: the place's name over a living picture, when you enter a new place."] =
        "Il {quadro di zona}: il nome del luogo su un'immagine viva, quando entri in un nuovo luogo.",
    ["{Whose land} it is, above the place's name."] = "{Di chi è la terra}, sopra il nome del luogo.",
    ["The card {takes the place of the game's own zone text}."] = "Il quadro {prende il posto del testo di zona del gioco}.",
    ["A card also for {a part of a zone} with a biome of its own: a city, a cave."] =
        "Un quadro anche per {una parte di zona} con un bioma tutto suo: una città, una grotta.",
    ["A card for {where you are} when you log in or reload."] = "Un quadro per {il luogo in cui sei} quando accedi o ricarichi.",
    ["Cards {in a fight} too, outdoors."] = "Quadri anche {in combattimento}, all'aperto.",
    ["{How long} the card stays."] = "{Quanto a lungo} resta il quadro.",
    ["{The card's size}, the gear under it too."] = "{La dimensione del quadro}, e anche dell'equipaggiamento sotto.",
    ["{How wide} the picture reaches."] = "{Quanto si allarga} l'immagine.",
    ["{The picture} behind the words: solid, or only a breath of it."] = "{L'immagine} dietro le parole: piena, o solo un soffio.",
    ["Less snow, leaves and sparks {in the pictures}."] = "Meno neve, foglie e scintille {nelle immagini}.",
    ["{Black bars} above and below the world while the card shows."] = "{Bande nere} sopra e sotto il mondo mentre il quadro è visibile.",
    ["{How tall} the bars are."] = "{Quanto sono alte} le bande.",
    ["The bars {in a fight} too."] = "Le bande anche {in combattimento}.",
    ["On {a flight path}: black bars and a faded interface, the whole way."] = "Su {una rotta di volo}: bande nere e l'interfaccia sfumata, per tutto il tragitto.",
    ["{Any input} of yours ends it for this flight, the camera's too."] = "{Qualsiasi comando} lo fa finire per questo volo, anche quello della telecamera.",
    ["{The whole interface} fades while the card shows, and comes back. A click on it brings it back at once."] = "{L'intera interfaccia} sfuma mentre il quadro è visibile, poi ritorna. Un clic la riporta subito.",
    ["{A line of story} under the place's name when gear wakes."] =
        "{Una riga di racconto} sotto il nome del luogo quando l'equipaggiamento si desta.",
    ["Gear that {goes to rest} here, in gray."] = "L'equipaggiamento che qui {torna a riposo}, in grigio.",
    ["Gear {in your bags} that would wake here."] = "L'equipaggiamento {nelle tue borse} che qui si desterebbe.",
    ["The card when {you put on} gear that is awake here."] = "Il quadro quando {indossi} equipaggiamento desto qui.",
    ["{Buffs and debuffs} the place gives you, beside your gear."] =
        "{Benefici e penalità} che il luogo ti dà, accanto al tuo equipaggiamento.",
    ["A card when {night falls} and {day breaks}."] = "Un quadro quando {cala la notte} e quando {sorge il giorno}.",
    ["A card when you {go into the water} and come out."] = "Un quadro quando {entri in acqua} e quando ne esci.",
    ["{A sound} for each kind of place, as the card comes."] = "{Un suono} per ogni tipo di luogo, all'arrivo del quadro.",
    ["{Your gear} that would wake in the zone you point at."] = "{Il tuo equipaggiamento} che si desterebbe nella zona che indichi.",
    ["{The biomes} under a zone's name as you point at it."] = "{I biomi} sotto il nome di una zona quando ci passi sopra il puntatore.",
    ["{The biomes} under the place's name on the minimap."] = "{I biomi} sotto il nome del luogo sulla minimappa.",
    ["{The button} on the minimap's edge."] = "{Il pulsante} sul bordo della minimappa.",
    ["{Everything about the place} when you point at the button."] = "{Tutto sul luogo} quando passi il puntatore sul pulsante.",
    ["{The button} stays where it is."] = "{Il pulsante} resta dov'è.",
    ["{The button} fades until you point at it."] = "{Il pulsante} sfuma finché non ci passi sopra il puntatore.",
    ["When {the button's little picture} moves."] = "Quando si muove {la piccola immagine del pulsante}.",
    ["{The words} of the gear, the popup and these settings."] =
        "{Le parole} dell'equipaggiamento, della finestra e di queste impostazioni.",
    ["{The accent}: the card's title, the lines, these settings."] = "{L'accento}: il titolo del quadro, le linee, queste impostazioni.",
    ["This update needs a full game restart: a reload isn't enough."] = "Questo aggiornamento richiede il riavvio del gioco: una ricarica non basta.",
    ["Sanctuary"] = "Santuario",
    ["PvP Area"] = "Area PvP",
    ["Contested Territory"] = "Territorio conteso",
    ["Combat Zone"] = "Zona di combattimento",
    ["Horde Territory"] = "Territorio dell'Orda",
    ["Alliance Territory"] = "Territorio dell'Alleanza",
})
