local _, BS = ...

-- (the TOC's: one place to change it)
BS.VERSION = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("BiomeSynergy", "Version") or "?"
BS.AUTHOR = "powercover"

local Utils, L = BS.Utils, BS.L
local Place, Synergy = BS.Place, BS.Synergy

-- The game looks for new files only as it starts. After an update that brought some, a reload runs the new code without them:
-- then nothing of ours runs until the game has been restarted, and it says why, at login and when it's asked for anything.
for _, name in ipairs({ "Queue", "Place", "Synergy", "Sound", "Scene", "Cinema", "Card", "Tour", "MapText", "ItemTip", "Choice", "Minimap",
    "MiniText", "Edit", "SettingsPreview", "News", "Settings" }) do
    if not BS[name] then
        local Say = Utils.Protect("restart", function()
            Utils.Print(L["This update needs a full game restart: a reload isn't enough."])
        end)
        local waiter = CreateFrame("Frame")
        waiter:RegisterEvent("PLAYER_LOGIN")
        waiter:SetScript("OnEvent", function()
            BS.Locale.Apply()
            Say()
        end)
        SLASH_BIOMESYNERGY1 = "/biome"
        SlashCmdList.BIOMESYNERGY = Say
        BiomeSynergy_OnAddonCompartmentClick = Say
        BiomeSynergy_OnAddonCompartmentEnter, BiomeSynergy_OnAddonCompartmentLeave = function() end, function() end
        return
    end
end

-- Conditions (night and day, water): "gear" shows a card only when something you wear answers to it.
local DEFAULTS = {
    language = "auto",
    fontSize = 0,
    placeAccent = true,
    -- the card
    card = true,
    atLogin = false, -- a card for where you are when you log in or reload
    cardBars = false, -- on the ground: black bars above and below the world while the card shows
    cinemaSize = 0.65, -- the bars' height, by a wide film's
    cinemaCombat = false, -- ... in a fight too
    cardFade = false, -- ... and the whole interface fades meanwhile
    uiFade = 0.25, -- ... to this much
    flights = true, -- the bars and the faded interface for a whole flight
    flightEnds = false, -- ... until any input of yours, the camera's too
    hints = true, -- the settings: a sketch of where an option applies, on pointing at it
    replaceText = true,
    territory = true, -- whose land it is, above the name
    subzones = true,
    cardTime = 7,
    cardScale = 1,
    cardWidth = 1,
    cardAlpha = 0.9,
    calm = false,
    fights = true, -- cards in a fight outdoors; in a dungeon, a raid, a battleground or an arena never
    -- synergy
    lines = true,
    showAsleep = false,
    onEquip = true,
    auras = true,
    sound = true,
    bags = true, -- also gear in the bags
    sounds = {}, -- thing to sound, where the player chose another (Sound.lua)
    soundChannel = "SFX",
    -- conditions
    time = "gear",
    water = "gear",
    mapText = true, -- the biomes under a zone's name on the world map
    mapGear = true, -- ... and the gear that would wake there
    miniText = true, -- ... and under the place's name on the minimap
    itemPlaces = "panel", -- the places that wake an item, with a key held on it: "panel" (ours), "tooltip" (the game's) or "off"
    guides = true, -- edit mode: the screen's middle lines, and pieces stick to them
    -- the button
    showMinimap = true,
    minimapMotion = "always",
    minimapPopup = true,
    lockMinimap = false,
    fadeMinimap = false,
}

-- What's saved without a default: where things were moved to, the hours the game turned at, a color.
local KINDS = { cardX = "number", cardY = "number", miniX = "number", miniY = "number", minimapAngle = "number", hours = "table",
    accentColor = "table" }
-- As far as the settings' sliders go, and no screen is wider.
local LIMITS = { cardTime = { 4, 14 }, cardScale = { 0.6, 1.5 }, cardWidth = { 0.6, 1.5 }, cardAlpha = { 0, 1 },
    cinemaSize = { 0.4, 1.5 }, uiFade = { 0, 0.75 }, fontSize = { -5, 5 }, cardX = { -5000, 5000 }, cardY = { -5000, 5000 },
    miniX = { -5000, 5000 }, miniY = { -5000, 5000 } }

local events = CreateFrame("Frame")
local ready = false
local loading = true -- a loading screen is up (at first, the one you log in behind): nothing's shown behind it
local arrived = 0 -- when the last one went
local lastZone, lastSub
local WATER_SETTLE = 0.9 -- seconds in or out before it counts: a hop over a stream isn't a swim
local WATER_REST = 12 -- and between two water cards

function BS.ApplyDefaults()
    -- (the first test versions saved other defaults for the picture)
    local saved = BiomeSynergyDB
    if type(saved) == "table" and saved.mapText == nil and (saved.cardAlpha == 1 or saved.cardAlpha == 0.1) then
        saved.cardAlpha = nil
    end
    BiomeSynergyDB = Utils.CopyDefaults(BiomeSynergyDB, DEFAULTS)
    BiomeSynergyDB.combat = nil -- (before 1.0: "fights" now, outdoors only)
    -- (before 1.1.1: the cinema is a flight's now, and on the ground a choice to make anew: cardBars, cardFade)
    BiomeSynergyDB.cinema, BiomeSynergyDB.hideUI = nil, nil
    -- (a file changed by hand mustn't stop the addon: what can't be is as if it had never been saved)
    saved = BiomeSynergyDB
    for key, kind in pairs(KINDS) do
        if type(saved[key]) ~= kind then
            saved[key] = nil
        end
    end
    for key, limit in pairs(LIMITS) do
        saved[key] = saved[key] and math.max(limit[1], math.min(limit[2], saved[key]))
    end
end

-- --- what to show --------------------------------------------------------------------------------

-- The color the game gives a place's name: whose land it is.
local TERRITORY = {
    sanctuary = { 0.62, 0.84, 0.96 },
    friendly = { 0.72, 0.90, 0.58 },
    hostile = { 0.96, 0.52, 0.42 },
    combat = { 0.96, 0.52, 0.42 },
    arena = { 0.96, 0.52, 0.42 },
    contested = { 1.00, 0.86, 0.56 },
}

local function TitleColor()
    local kind = Utils.Call(C_PvP and C_PvP.GetZonePVPInfo or GetZonePVPInfo)
    local color = Utils.IsUsableString(kind) and TERRITORY[kind]
    if color then
        return color[1], color[2], color[3]
    end
    return 1, 0.94, 0.80
end

-- Whose land it is, as the game's zone text says it ("Contested Territory"): our card stands in for that text. The words are the
-- game's, kept with our translations: its own line comes in its language, not in the one chosen here (there's no Ukrainian
-- game), and in Russian the client bends the name only as it draws it, and only as its list has it, not in capitals.
local LANDS = { sanctuary = "Sanctuary", arena = "PvP Area", contested = "Contested Territory", combat = "Combat Zone" }

local function Territory()
    if BiomeSynergyDB.territory == false then
        return nil
    end
    local kind, _, faction = Utils.Call(C_PvP and C_PvP.GetZonePVPInfo or GetZonePVPInfo)
    if not Utils.IsUsableString(kind) then
        return nil
    elseif LANDS[kind] then
        return Utils.Upper(L[LANDS[kind]])
    elseif not Utils.IsUsableString(faction) then
        return nil
    elseif faction == FACTION_HORDE then
        return Utils.Upper(L["Horde Territory"])
    elseif faction == FACTION_ALLIANCE then
        return Utils.Upper(L["Alliance Territory"])
    elseif Utils.IsUsableString(FACTION_CONTROLLED_TERRITORY) then
        -- (another side: the game's line. Some languages have it in brackets, Chinese in wide ones)
        local words = FACTION_CONTROLLED_TERRITORY:format(faction)
        return Utils.Upper(words:match("^%((.*)%)$") or words:match("^\239\188\136(.*)\239\188\137$") or words)
    end
end

-- In a fight only outdoors, and only if asked (it is at first); never in a dungeon, a raid, a battleground or an arena.
local function FightsAllowed()
    return BiomeSynergyDB.fights ~= false and not Utils.InInstance()
end

local function MayShow()
    return ready and not loading and BiomeSynergyDB.card ~= false and (not Utils.InFight() or FightsAllowed())
end

-- A fight starts, yours or a boss's without you: the tour and edit mode end, a card on the screen leaves, unless cards
-- may stay in fights here, the interface is back whole, and the one question waits.
local function Quiet()
    BS.Tour.Stop()
    BS.Edit.Stop(true)
    if not FightsAllowed() then
        BS.Card.Hide()
    end
    BS.Cinema.Whole()
    BS.Choice.Wait()
    if Utils.InInstance() then
        BS.News.Close()
    end
end

local info = {} -- what the card is told; one table, used again

local packed = {} -- what the bags hold for the card

-- `woke`: the gear that's awake; `slept`: what went to rest (Rests); `bags`: what of the bags' gear to show, as
-- Synergy.BagsHere has it ("place", "time", "water"); `land`: whose it is (Territory).
local function ShowCard(sound, title, r, g, b, words, color, woke, slept, bags, land)
    BS.Tour.Stop(true)
    info.land = land
    info.title, info.r, info.g, info.b, info.words, info.color = title, r, g, b, words, color
    info.woke, info.slept, info.sound = woke, slept, sound
    info.bags = bags and Synergy.BagsHere(packed, bags) or nil
    BS.Card.Show(info)
end

local here = {}

-- What has just gone to rest, for a card asked to say so. A copy: the card may have to wait, and the list is used again.
local function Rests()
    return BiomeSynergyDB.showAsleep and { unpack(Synergy.slept) } or nil
end

local function ShowZone(title, slept)
    local r, g, b = TitleColor()
    ShowCard(BS.Sound.OfPlace(Place.now.biomes), title, r, g, b, Place.Words(), nil, Synergy.Here(here, "place"), slept, "place",
        Territory())
end

-- The place you know, for its gear: all that's awake, whatever wakes it. `sound`: the place's too, not only the gear's.
local function ShowGear(sound, bags)
    local r, g, b = TitleColor()
    ShowCard(sound and BS.Sound.OfPlace(Place.now.biomes) or nil, Place.now.zone, r, g, b, Place.Words(), nil,
        Synergy.Here(here), nil, bags, Territory())
end

-- A card nobody asked for makes room: the game holds its own zone text back while one of its banners is up (a new
-- level, a boss's end), which stands where the card does. The card waits for it, a while; a later one takes its turn.
local PATIENCE = 12 -- seconds
local turn = 0

local function Toasting()
    local manager = EventToastManagerFrame
    return type(manager) == "table" and Utils.Call(manager.IsCurrentlyToasting, manager) and true or false
end

local function Present(show)
    turn = turn + 1
    local mine, left = turn, PATIENCE
    local function Try()
        if mine ~= turn or not MayShow() then
            return
        end
        if left > 0 and Toasting() then
            left = left - 1
            C_Timer.After(1, Utils.Protect("card", Try))
            return
        end
        show()
    end
    Try()
end

-- The minimap button, a click on it: the place again. (In a dungeon's or a raid's fight a click is a slip: nothing
-- covers one. What the card would say is in the button's popup.)
function BS.ShowPlace()
    if ready and not (Utils.InFight() and Utils.InInstance()) then
        ShowGear(true, "place")
    end
end

-- `place`: it's the place that changed, not only the hour or the water.
local function Follow(place)
    if place then
        BS.MiniText.Refresh()
        BS.Minimap.RefreshBroker()
    end
    BS.Minimap.Refresh()
end

-- --- buffs and debuffs the game puts on you ------------------------------------------------------

-- For a moment after the place changes, a new buff or debuff that nobody cast is the place's own.
local auraUntil = 0
local casts = {} -- your own latest casts, by spell

local function WatchAuras()
    if BiomeSynergyDB.auras ~= false and not InCombatLockdown() then
        auraUntil = GetTime() + 3
        events:RegisterUnitEvent("UNIT_AURA", "player")
        events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        C_Timer.After(3.2, function()
            if GetTime() >= auraUntil then
                events:UnregisterEvent("UNIT_AURA")
                events:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
            end
        end)
    end
end

local function IsWornAura(spellID)
    for _, entry in ipairs(Synergy.worn) do
        if entry.data.aura == spellID then
            return true
        end
    end
    return false
end

-- A passing player's: the game may have no unit for them.
local function FromSomeone(aura)
    local player = aura.isFromPlayerOrPlayerPet
    return Utils.IsSecret(player) or player == true
end

local function OnAuras(update)
    if GetTime() > auraUntil or type(update) ~= "table" or Utils.IsSecret(update.addedAuras) or not update.addedAuras then
        return
    end
    for _, aura in ipairs(update.addedAuras) do
        local spellID, name, source = aura.spellId, aura.name, aura.sourceUnit
        if Utils.IsUsableNumber(spellID) and Utils.IsUsableString(name) and not Utils.IsSecret(source)
            and (source == "player" or source == nil and not FromSomeone(aura))
            and not (casts[spellID] and GetTime() - casts[spellID] < 5) and not IsWornAura(spellID) then
            local harmful = aura.isHarmful
            BS.Card.AddAura(name, aura.icon, not Utils.IsSecret(harmful) and harmful == true)
        end
    end
end

-- --- changes -------------------------------------------------------------------------------------

-- A moment after a change the game has taken the last place's buffs off you and put this one's on: what shows then is
-- proof. Gear that only now turns out to be awake joins the card, if it's still up.
local SETTLED = 2.5
local looks = 0

local function LookAgain()
    looks = looks + 1
    local mine = looks
    C_Timer.After(SETTLED, Utils.Protect("gear", function()
        if mine ~= looks then
            return
        end
        local woke, slept = Synergy.Update()
        if #woke > 0 or #slept > 0 then
            BS.Card.Join(woke)
            BS.Minimap.Refresh()
        end
    end))
end

-- The place, or a part of it. Three events can come for one step: they're answered once, together.
local due = false
local crossed = false -- through a loading screen, and the place there not looked at yet

local function OnPlace()
    due = false
    if not ready or loading then
        return
    end
    local now = Place.now
    local first, before = lastZone == nil, now.zone .. table.concat(now.names)
    if not first then
        BS.Card.Remember(now) -- (its card opens on where you were, at this hour; not on what the last card showed)
    end
    local read, moved = Place.Read()
    if not read then
        return -- (the game has no name for it yet: another event is on its way)
    end
    -- (night falling is OnTime's to notice, with its card; but another map may have an hour of its own)
    if crossed then
        crossed, now.night = false, Synergy.Night() or false
    end
    now.glow = Place.Glow()
    local woke, slept = Synergy.Update(moved)
    if moved then
        LookAgain()
    end
    local newZone, newSub = now.zone ~= lastZone, now.sub ~= lastSub
    lastZone, lastSub = now.zone, now.sub
    if first and not BiomeSynergyDB.atLogin then
        -- (logged in, or reloaded: you know where you are; the first card opens on this place and turns into the next)
        BS.Card.Remember()
        Follow(true)
        return
    end
    local newBiomes = before ~= now.zone .. table.concat(now.names)
    if not (newZone or newBiomes or #woke > 0 or #slept > 0) then
        return
    end
    -- (a part of the place with biomes of its own has a card too: Everlook, Booty Bay)
    if newZone or (newSub and BiomeSynergyDB.subzones ~= false) then
        local rests = Rests()
        Present(function()
            ShowZone(not newZone and now.sub ~= "" and now.sub or now.zone, rests)
            WatchAuras()
        end)
    end
    Follow(true)
end

local function PlaceSoon()
    if not due then
        due = true
        C_Timer.After(0.05, Utils.Protect("place", OnPlace))
    end
end

local function Wanted(setting, what)
    return setting == "always" or (setting == "gear" and Synergy.Wears(what))
end

-- A card for a condition: `what` ("time" or "water") wakes its gear, `word` ("night", "day" or "water") colors it.
local function ShowCondition(sound, title, word, what, slept, bags)
    local color = Place.INFO[word].color
    ShowCard(sound, title, 0.5 + color[1] / 2, 0.5 + color[2] / 2, 0.5 + color[3] / 2, Place.now.zone, color,
        Synergy.Here(here, what), slept, bags and what or nil)
    WatchAuras()
end

local function OnTime()
    if crossed then
        return -- (another place, another hour maybe: OnPlace reads it, and no night has fallen)
    end
    local night, before = Synergy.Night() or false, Place.now.glow
    local turned = night ~= Place.now.night
    if turned then
        BS.Card.Remember(Place.now) -- (and this one's on the hour that ends)
    end
    Place.now.night = night
    Place.now.glow = Place.Glow()
    if not turned then
        if Place.now.glow ~= before then
            BS.Minimap.Refresh() -- (the sun sinks toward the evening, and climbs in the morning)
        end
        return
    end
    Synergy.Update()
    if Wanted(BiomeSynergyDB.time, "time") then
        local rests = Rests()
        Present(function()
            if night == Place.now.night then -- (it may have waited)
                local word = night and "night" or "day"
                ShowCondition(word, night and L["Nightfall"] or L["Daybreak"], word, "time", rests, true)
            end
        end)
    end
    Follow()
end

local waterSeen, waterSince, waterShown = 0, 0, -100

local function OnWater(water, moment)
    if water ~= waterSeen then
        waterSeen, waterSince = water, moment
        return
    end
    if water == Place.now.water or moment - waterSince < WATER_SETTLE then
        return
    end
    local before = Place.now.water
    BS.Card.Remember(Place.now)
    Place.now.water = water
    Synergy.Update()
    -- in, or out: going under and coming up only changes the picture
    if (before == 0 or water == 0) and moment - waterShown > WATER_REST and MayShow() and Wanted(BiomeSynergyDB.water, "water") then
        waterShown = moment
        local rests = Rests()
        Present(function()
            if (water > 0) == (Place.now.water > 0) then
                ShowCondition(water > 0 and "water" or "land", water > 0 and L["Into the water"] or L["Back on land"], "water",
                    "water", rests, water > 0)
            end
        end)
    end
    Follow()
end

-- The game sends no word of swimming: twice a second one look at the water. It does send word as night falls and day
-- breaks (DIEL_CYCLE_CHANGED); one look every ten seconds is for a turn that came at a bad moment.
local beats = 0

-- Lava swims as water does, as far as the game tells. Water takes your breath under it, lava never: where
-- there's lava (a volcanic place) a swim is water once the breath timer has come.
local breathed = false

local function Water()
    local water = Place.ReadWater()
    if water == 0 then
        breathed = false
    elseif Place.now.biomes.volcanic and not breathed then
        return 0
    end
    return water
end

local function Beat()
    if loading then
        return
    end
    if crossed then
        PlaceSoon() -- (the place had no name yet when it was looked at)
    end
    local moment = GetTime()
    if BiomeSynergyDB.flights == true or BS.Cinema.IsFlying() then
        local up = Utils.Call(UnitOnTaxi, "player")
        BS.Cinema.Fly(BiomeSynergyDB.flights == true and not Utils.IsSecret(up) and up == true and not Utils.InInstance())
    end
    OnWater(Water(), moment)
    beats = beats + 1
    if beats % 20 == 0 then
        OnTime()
    end
end

local GearSoon, BagsSoon
local TRIES = 5 -- looks at an item whose words the server hasn't sent yet, 3 seconds apart
local tries, bagTries = 0, 0
local put = false -- something was put on or taken off: what wakes by that is worth a card (words that come late aren't)

-- (in a job: a whole new set of gear has many words to read)
local function OnGear()
    Synergy.Scan()
    if not ready then
        return
    end
    if not Synergy.waiting then
        tries = 0
    elseif tries < TRIES then
        tries = tries + 1
        C_Timer.After(3, GearSoon)
    end
    local woke = Synergy.Update()
    if put and lastZone and #woke > 0 and BiomeSynergyDB.onEquip ~= false then
        Present(ShowGear)
    end
    put = put and Synergy.waiting
    BS.Minimap.Refresh()
    BS.MapText.Renew()
end

local gearDue = false

function GearSoon()
    if not gearDue then
        gearDue = true
        C_Timer.After(0.3, function()
            gearDue = false
            BS.Queue.Add("gear", OnGear)
        end)
    end
end

-- The bags changed: looked at again a moment later, in a job; after a fight, if it's in one.
local bagsDue, bagsLater = false, false

local function OnBags()
    bagsDue = false
    Synergy.ScanBags()
    if not Synergy.bagsWaiting then
        bagTries = 0
    elseif bagTries < TRIES then
        bagTries = bagTries + 1
        C_Timer.After(3, BagsSoon)
    end
    BS.Minimap.RefreshPopup()
    BS.MapText.Renew()
end

function BagsSoon()
    if not ready or bagsDue then
        return
    end
    if InCombatLockdown() then
        bagsLater = true
        return
    end
    bagsDue = true
    C_Timer.After(1, function()
        BS.Queue.Add("bags", OnBags)
    end)
end
BS.BagsSoon = BagsSoon

-- --- settings and chat ---------------------------------------------------------------------------

function BS.ApplySettings()
    BS.Card.TakeOver()
    BS.Card.Place()
    BS.Minimap.Apply()
    BS.MiniText.Refresh()
    BS.MiniText.Place()
end

-- (the language stays, and what was answered, noted or learned once: those are no settings)
function BS.ResetSettings()
    BS.Edit.Stop(true)
    local old = BiomeSynergyDB
    BiomeSynergyDB = Utils.CopyDefaults({ language = old.language, asked = old.asked, report = old.report, hours = old.hours }, DEFAULTS)
    Utils.ApplyFontSize()
    BS.Card.Rebuild()
    BS.ApplySettings()
    BS.MapText.Apply()
    BS.ItemTip.Apply()
    BS.Minimap.ResetPosition()
    BagsSoon()
    BS.Settings.Relayout()
    BS.Settings.Refresh()
    Utils.Print(L["Every setting is back to its default."])
end

function BS.PrintStatus()
    local now = Place.now
    local version, build, _, interface = Utils.Call(GetBuildInfo)
    local dot = "  " .. Utils.Dot() .. "  "
    Utils.Print(string.format("%s%s%s (%s, %s)", BS.VERSION, dot, tostring(version), tostring(build), tostring(interface)))
    Utils.Print(string.format("%s / %s: %s", now.zone, now.sub, table.concat(now.names, ", ")))
    Utils.Print(string.format("%s%s%s %d", now.night and L["Night"] or L["Day"], dot, L["Water"], now.water))
    Utils.Print(string.format(L["Loading: files %.1f ms, then %.1f ms over %d frames, %.1f ms at most in one."],
        BS.loading, BS.Queue.spent, BS.Queue.frames, BS.Queue.worst))
    for _, entry in ipairs(Synergy.worn) do
        Utils.Print(string.format("%s: %s%s", (Synergy.Item(entry)), entry.awake and L["Awake here"] or L["Resting"],
            (entry.proven and " (" .. L["buff seen"] .. ")" or "")
                .. (entry.data.text and " (" .. L["read from its tooltip"] .. ")" or "")))
    end
    for _, entry in ipairs(Synergy.bags) do
        Utils.Print(string.format("%s: %s", (Synergy.Item(entry)), L["in your bags"]))
    end
    for _, err in ipairs(BS.errors) do
        Utils.Print(string.format("%s ×%d: %s", err.label, err.count, err.message))
    end
end

SLASH_BIOMESYNERGY1, SLASH_BIOMESYNERGY2, SLASH_BIOMESYNERGY3 = "/biome", "/bsyn", "/biomesynergy"
SlashCmdList.BIOMESYNERGY = Utils.Protect("chat command", function(text)
    text = Utils.Trim(text):lower()
    BS.Queue.Finish()
    if text == "status" then
        BS.PrintStatus()
    elseif text == "show" then
        BS.ShowPlace()
    elseif text == "tour" then
        BS.Tour.Start()
    elseif text == "move" or text == "edit" then
        BS.Edit.Start()
    elseif text == "news" then
        BS.News.Show()
    else
        BS.Settings.Toggle()
    end
end)

-- --- starting ------------------------------------------------------------------------------------

local started = false

-- After the loading screen, in small steps over a few frames (Queue.lua). Until the last one nothing else
-- of the addon runs: whatever the player asks for sooner finishes it first (Queue.Finish).
local function Start()
    if started then
        return
    end
    started = true
    BS.Queue.Add("places", Place.Learn)
    BS.Queue.Add("gear", Synergy.Scan)
    BS.Queue.Add("bags", Synergy.ScanBags)
    BS.Queue.Add("minimap", function()
        Place.Read()
        Place.now.night, Place.now.water = Synergy.Night() or false, Place.ReadWater()
        Place.now.glow = Place.Glow()
        waterSeen = Place.now.water
        BS.Queue.Rest()
        BS.Minimap.Apply()
    end)
    BS.Queue.Add("card", function()
        if BiomeSynergyDB.card ~= false then
            BS.Card.Warm()
        end
    end)
    BS.Queue.Add("start", function()
        ready, put = true, false -- (some logins tell of the gear you came with: nothing was put on)
        if Synergy.waiting then
            C_Timer.After(3, GearSoon)
        end
        if Synergy.bagsWaiting then
            C_Timer.After(3, BagsSoon)
        end
        BS.ApplySettings()
        BS.Minimap.RegisterBroker()
        BS.MapText.Start()
        BS.ItemTip.Start()
        BS.Choice.Start()
        BS.MiniText.Start()
        -- the game's Edit Mode moves our pieces with the rest
        if EventRegistry and EventRegistry.RegisterCallback then
            EventRegistry:RegisterCallback("EditMode.Enter", Utils.Protect("edit mode", function()
                BS.Edit.Start("game")
            end), BS.Edit)
            EventRegistry:RegisterCallback("EditMode.Exit", Utils.Protect("edit mode", function()
                if BS.Edit.FromGame() then
                    BS.Edit.Stop()
                end
            end), BS.Edit)
        end
        C_Timer.NewTicker(0.5, Utils.Protect("beat", Beat))
        PlaceSoon()
    end)
end

local screens = 0 -- loading screens so far

function BS.Loading()
    return loading
end

local function Loaded()
    if loading then
        loading, crossed, arrived = false, true, GetTime()
        PlaceSoon()
    end
end

local handlers = {
    ADDON_LOADED = function(name)
        if name == "BiomeSynergy" then
            events:UnregisterEvent("ADDON_LOADED")
            BS.ApplyDefaults()
            BS.Locale.Apply()
            Utils.ApplyFontSize()
        end
    end,
    PLAYER_LOGIN = function()
        BS.Settings.Register()
    end,
    PLAYER_ENTERING_WORLD = function()
        Start()
        PlaceSoon()
        -- (the loading screen's end is told; if it ever isn't, the place is looked at all the same)
        local mine = screens
        C_Timer.After(10, Utils.Protect("place", function()
            if mine == screens then
                Loaded()
            end
        end))
    end,
    LOADING_SCREEN_ENABLED = function()
        loading, screens = true, screens + 1
    end,
    LOADING_SCREEN_DISABLED = Loaded,
    -- night falls, day breaks. The hour is worth remembering only out in the world, where it's the clock that turned:
    -- a dungeon can have an hour of its own.
    DIEL_CYCLE_CHANGED = function(isDay)
        if not ready or loading then
            return
        end
        if type(isDay) == "boolean" and not Utils.InInstance() and GetTime() - arrived > 30 then
            Place.Turned(not isDay)
        end
        OnTime()
    end,
    ZONE_CHANGED_NEW_AREA = PlaceSoon,
    ZONE_CHANGED = PlaceSoon,
    ZONE_CHANGED_INDOORS = PlaceSoon,
    PLAYER_EQUIPMENT_CHANGED = function()
        tries, put = 0, true
        GearSoon()
        BagsSoon() -- (what came off went into the bags)
    end,
    BAG_UPDATE_DELAYED = BagsSoon,
    MIRROR_TIMER_START = function(timer)
        if timer == "BREATH" then
            breathed = true
        end
    end,
    ENCOUNTER_START = Quiet, -- (a boss, though you aren't fighting yourself)
    PLAYER_REGEN_DISABLED = function()
        Quiet()
        BS.Minimap.Rest(true)
    end,
    -- (what the game kept to itself in the fight can be seen again)
    PLAYER_REGEN_ENABLED = function()
        BS.Minimap.Rest(false)
        if bagsLater then
            bagsLater = false
            BagsSoon()
        end
        if ready then
            Synergy.Update()
            BS.Minimap.Refresh()
        end
    end,
    UNIT_AURA = function(_, update)
        OnAuras(update)
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(_, _, spellID)
        if GetTime() < auraUntil and Utils.IsUsableNumber(spellID) then
            casts[spellID] = GetTime()
        end
    end,
}

for event in pairs(handlers) do
    -- (those two only for a moment after the place changes: WatchAuras. One the client doesn't know is an error of its
    -- own, and mustn't keep the others from being heard)
    if event ~= "UNIT_AURA" and event ~= "UNIT_SPELLCAST_SUCCEEDED" then
        Utils.Call(events.RegisterEvent, events, event)
    end
end

local Handle = Utils.Protect("events", function(event, ...)
    handlers[event](...)
end)
events:SetScript("OnEvent", function(_, event, ...)
    Handle(event, ...)
end)

-- What it took to read the addon's files, in milliseconds.
BS.loading = BS.began and debugprofilestop() - BS.began or 0
