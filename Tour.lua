local _, BS = ...

-- A tour of every kind of place, on the card, without travelling: from the settings or /biome tour. It ends with
-- a short report in the saved settings (BiomeSynergyDB.report): what this client answers, and what the card cost.
BS.Tour = {}

local Tour = BS.Tour
local Utils = BS.Utils
local L = BS.L

local STEP = 6.5 -- seconds a stop

-- Each stop: biomes, night, water (0 to 2), glow (the sun low), and a sample item that wakes there.
local STOPS = {
    { "mountain", biomes = { mountain = true }, item = 278915 },
    { "snow", biomes = { mountain = true, snow = true }, item = 278656 },
    { "night", biomes = { mountain = true, snow = true }, night = true, item = 279488 },
    { "forest", biomes = { forest = true }, item = 19120 },
    { "water", biomes = { forest = true }, water = 1, item = 7052 },
    { "water", biomes = { forest = true }, water = 2, item = 10506 },
    { "marsh", biomes = { marsh = true }, item = 12930 },
    { "haunted", biomes = { haunted = true }, item = 278433 },
    { "waste", biomes = { waste = true }, item = 278253 },
    { "desert", biomes = { desert = true }, glow = 1, item = 274648 },
    { "volcanic", biomes = { volcanic = true, mountain = true }, item = 249470 },
    { "cave", biomes = { cave = true }, item = 18469 },
    { "city", biomes = { city = true }, item = 279863 },
}

local at, ticker = 0, nil
local lowest, total, looks

local function Report()
    local names, areas = 0, 0
    for areaID in pairs(BS.AREAS) do
        areas = areas + 1
        if Utils.IsUsableString(C_Map and Utils.Call(C_Map.GetAreaInfo, areaID)) then
            names = names + 1
        end
    end
    local version, build, _, interface = Utils.Call(GetBuildInfo)
    local now, errors, gear = BS.Place.now, {}, {}
    for index, err in ipairs(BS.errors) do
        errors[index] = string.format("%s x%d: %s", err.label, err.count, err.message)
    end
    for index, entry in ipairs(BS.Synergy.worn) do
        gear[index] = string.format("%s %s%s%s", tostring(entry.key), entry.awake and "awake" or "asleep",
            entry.proven and ", buff seen" or "", entry.data.text and ", read from its tooltip" or "")
    end
    if type(UpdateAddOnMemoryUsage) == "function" then
        Utils.Call(UpdateAddOnMemoryUsage)
    end
    local hour, minute = Utils.Call(GetGameTime)
    BiomeSynergyDB.report = {
        version = BS.VERSION, client = string.format("%s.%s (%s)", tostring(version), tostring(build), tostring(interface)),
        zone = now.zone .. " / " .. now.sub, biomes = table.concat(now.names, " "), night = now.night, water = now.water,
        gameTime = string.format("%s:%s", tostring(hour), tostring(minute)), areaNames = names .. " of " .. areas,
        swimming = type(IsSwimming), submerged = type(IsSubmerged), zoneFrame = type(ZoneTextFrame), subFrame = type(SubZoneTextFrame),
        framesLowest = lowest, framesAverage = looks > 0 and math.floor(total / looks + 0.5) or nil,
        loading = string.format("files %.2f ms, then %.2f ms over %d frames, worst %.2f ms", BS.loading, BS.Queue.spent,
            BS.Queue.frames, BS.Queue.worst),
        memoryKB = Utils.Call(GetAddOnMemoryUsage, "BiomeSynergy"), errors = errors, gear = gear,
        screen = string.format("%.0f x %.0f, scale %.2f", UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale()),
    }
end

-- `keep`: another card takes this one's place.
function Tour.Stop(keep)
    if ticker then
        ticker:Cancel()
        ticker = nil
        if not keep then
            BS.Card.Hide()
        end
        Report()
    end
end

function Tour.On()
    return ticker ~= nil
end

local function Stop(index)
    local stop = STOPS[index]
    local info = BS.Place.INFO[stop[1]]
    local color, words = info.color, {}
    for _, biome in ipairs(BS.Place.BIOMES) do
        if stop.biomes[biome] and biome ~= stop[1] then
            words[#words + 1] = BS.Place.Paint(biome)
        end
    end
    BS.Card.Show({
        title = L[info.name], r = 0.5 + color[1] / 2, g = 0.5 + color[2] / 2, b = 0.5 + color[3] / 2, color = color,
        words = table.concat(words, "|cff9a9aa0  ·  |r"),
        woke = { { key = stop.item, item = stop.item, data = BS.ITEMS[stop.item], awake = true } },
        sound = stop[1], look = { biomes = stop.biomes, night = stop.night == true, water = stop.water or 0, glow = stop.glow },
    })
end

-- (not over a fight; Core.lua ends it as one starts)
function Tour.Start()
    if ticker or Utils.InFight() then
        return
    end
    BS.Edit.Stop(true)
    for _, stop in ipairs(STOPS) do
        -- (names and icons of items you don't have come from the server)
        Utils.Call(C_Item and C_Item.RequestLoadItemDataByID, stop.item)
    end
    at, lowest, total, looks = 0, nil, 0, 0
    local clock = STEP
    ticker = C_Timer.NewTicker(0.5, Utils.Protect("tour", function()
        if Utils.InFight() then
            Tour.Stop()
            return
        end
        local frames = Utils.Call(GetFramerate)
        if Utils.IsUsableNumber(frames) and at > 0 then
            frames = math.floor(frames + 0.5)
            lowest, total, looks = math.min(lowest or frames, frames), total + frames, looks + 1
        end
        clock = clock + 0.5
        if clock >= STEP then
            clock, at = 0, at + 1
            if STOPS[at] then
                Stop(at)
            else
                Tour.Stop()
            end
        end
    end))
end
