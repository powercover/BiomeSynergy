local _, BS = ...

-- Where you are: the biomes of the place, night or day, in the water or out of it.
BS.Place = {}

local Place = BS.Place
local Utils = BS.Utils

-- The order biomes are named in. Colors are quiet: they tint words and thin lines.
Place.BIOMES = { "snow", "volcanic", "haunted", "desert", "marsh", "waste", "mountain", "forest", "cave", "city" }
Place.INFO = {
    forest = { name = "Forest and Grassland", color = { 0.62, 0.76, 0.46 } },
    mountain = { name = "Mountainous", color = { 0.70, 0.75, 0.82 } },
    snow = { name = "Snowy", color = { 0.68, 0.84, 0.97 } },
    desert = { name = "Desert", color = { 0.92, 0.76, 0.48 } },
    waste = { name = "Wasteland", color = { 0.80, 0.63, 0.47 } },
    marsh = { name = "Marsh and Swamp", color = { 0.54, 0.72, 0.58 } },
    haunted = { name = "Haunted", color = { 0.70, 0.62, 0.86 } },
    cave = { name = "Cavernous or Underground", color = { 0.52, 0.74, 0.78 } },
    volcanic = { name = "Volcanic", color = { 0.94, 0.55, 0.36 } },
    city = { name = "Strongholds and Cities", color = { 0.86, 0.78, 0.60 } },
    night = { name = "Night", color = { 0.60, 0.68, 0.92 } },
    day = { name = "Day", color = { 0.96, 0.83, 0.54 } },
    water = { name = "Water", color = { 0.48, 0.78, 0.86 } },
}

local GOLD = { 0.85, 0.65, 0.2 }
-- The hours the night begins and ends at, in minutes of game time. Whether it's night the game tells; these, from a
-- guide, are for the popup's countdown, until the game has been seen to turn (Place.Turned).
local NIGHT_FROM, NIGHT_TO = 21 * 60, 5 * 60 + 30

-- What the rest of the addon reads. `biomes`: a set; `names`: the same in order. `night`: nil until it's first looked
-- at. `water`: 0 on land, 1 swimming, 2 under water. One table, kept for good.
Place.now = { zone = "", sub = "", biomes = {}, names = {}, night = nil, water = 0, glow = 0 }

local now = Place.now
-- A spot: what an area (or several called the same) is: { ids = a set of area IDs, and each of its biomes = true }.
local byName -- zones, by name in the game's language; built once, in a job after login (Core.lua)
local parts -- parts of a zone with biomes of their own: by the zone's area ID, then by name
local homes -- those zones' area IDs, by name
local byArea = {} -- one area's spot, for dungeons: made when it's first needed
local areas, last = {}, {} -- the area IDs you're in now, and those before

local function AreaName(id)
    local name = C_Map and Utils.Call(C_Map.GetAreaInfo, id)
    return Utils.IsUsableString(name) and name or nil
end

local function Note(map, key, areaID)
    local spot = map[key]
    if not spot then
        spot = { ids = {} }
        map[key] = spot
    end
    spot.ids[areaID] = true
    for biome in (BS.AREAS[areaID] or ""):gmatch("%a+") do
        spot[biome] = true
    end
    return spot
end

-- (in a job, in small steps: Core.lua)
function Place.Learn()
    local zones, inside, called = {}, {}, {}
    local function Take(areaID)
        local name = AreaName(areaID)
        if not name then
            return
        end
        local parent = BS.AREA_PARENT[areaID]
        if not parent then
            Note(zones, name, areaID)
            return
        end
        inside[parent] = inside[parent] or {}
        Note(inside[parent], name, areaID)
        local home = AreaName(parent)
        if home then
            called[home] = called[home] or {}
            called[home][parent] = true
        end
    end
    for areaID in pairs(BS.AREAS) do
        Take(areaID)
        BS.Queue.Rest()
    end
    -- places that only some gear names (Items.lua)
    for _, group in pairs(BS.PLACES) do
        for _, areaID in ipairs(group) do
            if not BS.AREAS[areaID] then
                Take(areaID)
            end
        end
    end
    byName, parts, homes = zones, inside, called -- (all at once: nobody sees a half of it)
end

local function Add(spot)
    if not spot then
        return
    end
    for id in pairs(spot.ids) do
        areas[id] = true
    end
    for _, biome in ipairs(Place.BIOMES) do
        if spot[biome] then
            now.biomes[biome] = true
        end
    end
end

local function Text(func)
    local value = Utils.Call(func)
    return Utils.IsUsableString(value) and value or ""
end

-- A dungeon, a raid or a battleground is known by the game's number for it: its name inside can be another than
-- its area's ("Sunken Temple" is "The Temple of Atal'Hakkar").
local function Instance()
    local map = type(GetInstanceInfo) == "function" and select(8, Utils.Call(GetInstanceInfo)) or nil
    return Utils.IsUsableNumber(map) and BS.INSTANCES[map] or nil
end

-- Reads the place again. A part of a place keeps the biomes of the whole and adds its own, as the
-- game's area checks do. Between two places the game may have no name for a moment: false then, and the
-- last place stands. Else true, and whether it's another place as far as gear goes.
function Place.Read()
    if not byName then
        Place.Learn()
    end
    local zone, sub = Text(GetRealZoneText), Text(GetSubZoneText)
    if zone == "" then
        zone = Text(GetZoneText)
    end
    if zone == "" then
        return false
    end
    local moved = zone ~= now.zone
    now.zone, now.sub = zone, sub
    wipe(now.biomes)
    areas, last = last, areas
    wipe(areas)
    local instance = Instance()
    if instance then
        Add(byArea[instance] or Note(byArea, instance, instance))
    else
        Add(byName[zone])
    end
    for id, named in pairs(sub ~= "" and parts or {}) do
        if named[sub] and (areas[id] or homes[zone] and homes[zone][id]) then
            Add(named[sub])
        end
    end
    wipe(now.names)
    for _, biome in ipairs(Place.BIOMES) do
        if now.biomes[biome] then
            now.names[#now.names + 1] = biome
        end
    end
    for id in pairs(areas) do
        moved = moved or not last[id]
    end
    for id in pairs(last) do
        moved = moved or not areas[id]
    end
    return true, moved
end

function Place.InGroup(group)
    for _, areaID in ipairs(BS.PLACES[group] or {}) do
        if areas[areaID] then
            return true
        end
    end
    return false
end

-- Whether you're in it: the zone itself, or that part of it.
function Place.IsIn(areaID)
    return areas[areaID] == true
end

-- Minutes since midnight by the game's clock.
local function Clock()
    local hour, minute = Utils.Call(GetGameTime)
    if Utils.IsUsableNumber(hour) and Utils.IsUsableNumber(minute) then
        return hour * 60 + minute
    end
end

local function Hours()
    local seen = BiomeSynergyDB.hours
    local night, day = seen and seen.night, seen and seen.day
    return type(night) == "number" and night or NIGHT_FROM, type(day) == "number" and day or NIGHT_TO
end

local function InNight(time)
    local from, to = Hours()
    if from <= to then
        return time >= from and time < to
    end
    return time >= from or time < to
end

local tells = false -- the game has been heard to say whether it's day

-- Whether it's night, and whether that's the game's own word (its minimap's sun and moon ask the same). A client
-- without it: by the hours. No answer for a moment: as it was.
function Place.IsNight()
    local day = C_DateAndTime and Utils.Call(C_DateAndTime.IsDayTime)
    if type(day) == "boolean" then
        tells = true
        return not day, true
    end
    if tells and now.night ~= nil then
        return now.night, true
    end
    local time = Clock()
    if not time then
        return now.night, false
    end
    return InNight(time), false
end

-- The game has just turned to night or to day: the hour is remembered, for the countdown.
function Place.Turned(night)
    local time = Clock()
    if time then
        BiomeSynergyDB.hours = BiomeSynergyDB.hours or {}
        BiomeSynergyDB.hours[night and "night" or "day"] = time
    end
end

-- Minutes until night falls or day breaks. Nothing where the hours don't fit what the game says: then they're wrong.
function Place.UntilTurn()
    local time = Clock()
    if time and InNight(time) == (now.night == true) then
        local from, to = Hours()
        return ((now.night and to or from) - time) % 1440
    end
end

function Place.Minutes(minutes)
    local L = BS.L
    if minutes >= 60 then
        return string.format(L["%dh %dm"], math.floor(minutes / 60), minutes % 60)
    end
    return string.format(L["%dm"], math.max(1, minutes))
end

-- The time of day in words, and how long it lasts, where that's known.
function Place.Time()
    local L, left = BS.L, Place.UntilTurn()
    if left then
        return string.format(now.night and L["Night, day breaks in %s"] or L["Day, night falls in %s"], Place.Minutes(left))
    end
    return now.night and L["Night"] or L["Day"]
end

-- How low the sun stands, in quarters: 1 as night is about to fall or day has just broken, 0 when it's high, and at night.
-- (0 too where our hours don't fit what the game says.)
local GOLDEN = 100 -- minutes, either side of the night

function Place.Glow()
    local time = not now.night and Clock()
    if not time or InNight(time) then
        return 0
    end
    local from, to = Hours()
    local near = math.min((from - time) % 1440, (time - to) % 1440)
    return near < GOLDEN and math.ceil((1 - near / GOLDEN) * 4) / 4 or 0
end

function Place.ReadWater()
    if Utils.Call(IsSubmerged) == true then
        return 2
    end
    return Utils.Call(IsSwimming) == true and 1 or 0
end

-- The color of the place: its first biome's, or gold.
function Place.Color()
    local first = now.names[1]
    return first and Place.INFO[first].color or GOLD
end

function Place.Paint(word)
    local info = Place.INFO[word]
    return string.format("|cff%02x%02x%02x%s|r", info.color[1] * 255, info.color[2] * 255, info.color[3] * 255,
        BS.L[info.name])
end

-- Words in a row, a gray dot between them; `from` and `to`: only some of them.
function Place.Join(list, from, to)
    return table.concat(list, "|cff9a9aa0  " .. Utils.Dot() .. "  |r", from or 1, to or #list)
end

-- The biomes in words, each in its color.
function Place.Words()
    return Place.Join(Place.WordList())
end

-- The same, each biome on its own (to lay them in lines).
function Place.WordList()
    local words = {}
    for index, biome in ipairs(now.names) do
        words[index] = Place.Paint(biome)
    end
    return words
end

local function Wide(label, words)
    label:SetTextScale(1)
    label:SetText(words)
    return label:GetUnboundedStringWidth() or 0
end

-- Those lines, as wide as `room` at most: one line; a little smaller, down to `least`; else two even lines, broken between
-- biomes and never inside one. `label` measures them. The text, its scale, how wide it shows, in how many lines.
function Place.Lay(label, list, room, least)
    local joined = Place.Join(list)
    local wide = Wide(label, joined)
    if not room or wide <= room then
        return joined, 1, wide, 1
    end
    if room / wide >= least or #list < 2 then
        local scale, shows = Utils.Fit(label, joined, room)
        return joined, scale, shows, 1
    end
    local evenest, first, second
    for cut = 1, #list - 1 do
        local one, two = Place.Join(list, 1, cut), Place.Join(list, cut + 1)
        local longer = math.max(Wide(label, one), Wide(label, two))
        if not evenest or longer < evenest then
            evenest, first, second = longer, one, two
        end
    end
    local scale, shows = Utils.Fit(label, first, room)
    local other, too = Utils.Fit(label, second, room)
    return first .. "\n" .. second, math.min(scale, other), math.max(shows, too), 2
end

-- What's known of any place by its name: a zone, or a part of the zone `home`, which keeps what the zone has and adds
-- its own.
local function Spots(name, home)
    if not byName then
        return nil
    end
    local first, second = byName[name], nil
    if not first then
        first = byName[home]
        for id in pairs(homes[home] or {}) do
            second = second or parts[id][name]
        end
    end
    return first, second
end

-- Whether gear that answers to `data` (Items.lua) would wake there: by the place alone, not by the hour or the water.
function Place.Wakes(data, name, home)
    local first, second = Spots(name, home)
    if data.place then
        for _, areaID in ipairs(BS.PLACES[data.place] or {}) do
            if first and first.ids[areaID] or second and second.ids[areaID] then
                return true
            end
        end
        return false
    end
    for word in data.when:gmatch("%a+") do
        if Place.INFO[word] and (first and first[word] or second and second[word]) then
            return true
        end
    end
    return false
end

-- The same for any place by name. Nothing for a place without biomes.
function Place.WordsOf(name, home)
    local first, second = Spots(name, home)
    local words = {}
    for _, biome in ipairs(Place.BIOMES) do
        if (first and first[biome]) or (second and second[biome]) then
            words[#words + 1] = Place.Paint(biome)
        end
    end
    return #words > 0 and Place.Join(words) or nil
end
