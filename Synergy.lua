local _, BS = ...

-- The gear you wear, and which of it is awake: by the place, the night or the water, and by the buff
-- the game itself puts on you when that can be seen.
BS.Synergy = {}

local Synergy = BS.Synergy
local Utils = BS.Utils
local L = BS.L

local FIRST_SLOT, LAST_SLOT = 1, 19

-- What's worn that can wake: { key, item, slot, data, awake, proven (its buff is seen), beyond (awake by that alone, where
-- the lists don't say so), doubted }. An entry is kept for good under its key, so looking again while nothing changed
-- makes nothing new.
Synergy.worn = {}
-- What the last Update changed.
Synergy.woke, Synergy.slept = {}, {}

local worn = Synergy.worn
local entries, slots = {}, {}

local function Wear(key, data, itemID, slot)
    local entry = entries[key]
    if not entry then
        entry = { key = key, awake = false, proven = false }
        entries[key] = entry
    end
    entry.data, entry.item, entry.slot, entry.on = data, itemID, slot, true
    worn[#worn + 1] = entry
end

-- --- gear that isn't in the list yet -------------------------------------------------------------

-- A new item works before Items.lua knows it: its own tooltip says where it wakes. Read once an item, and in
-- English only: the words are the game's own, and other languages have others.
local CLIENT = type(GetLocale) == "function" and GetLocale() or ""
local READS = CLIENT == "enUS" or CLIENT == "enGB"
local WAKES = {
    { "Forest and Grassland areas", "forest" }, { "Mountainous.- areas", "mountain" }, { "Snowy.- areas", "snow" },
    { "Desert.- areas", "desert" }, { "Wasteland.- areas", "waste" }, { "Marsh and Swamp areas", "marsh" }, { "in swamps", "marsh" },
    { "Haunted.- areas", "haunted" }, { "Cavernous or Underground areas", "cave" }, { "Volcanic.- areas", "volcanic" },
    { "Strongholds and Cities", "city" }, { "at [Nn]ight", "night" }, { "during the [Dd]ay", "day" }, { "in or on [Ww]ater", "water" },
}
local read = {} -- item to data, or false

-- The tooltip's line as the card says it: what it gives, and how much more.
local function Shorten(line)
    local first = line:gsub("^%u%l+: ", ""):match("^(.-)%.%s") or line:gsub("^%u%l+: ", "")
    local more = (line:find("doubled", 1, true) or line:find("twice", 1, true)) and " (x2)"
        or line:find("tripled", 1, true) and " (x3)" or ""
    return (first:gsub("%.$", "")) .. more
end

-- What an item's tooltip says of it (`data`: the game's), kept for good. Nil: the server hasn't sent its words yet.
local function Read(itemID, data)
    if type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines < 2 then
        return nil
    end
    read[itemID] = false
    for _, row in ipairs(data.lines) do
        local line = row.leftText
        -- (set bonuses are listed on every piece, worn together or not: they're left to BS.SETS)
        if Utils.IsUsableString(line) and (line:find("^Equip: ") or line:find("^Use: ")) then
            local when = {}
            for _, wake in ipairs(WAKES) do
                if line:find(wake[1]) then
                    when[#when + 1] = wake[2]
                end
            end
            if #when > 0 then
                read[itemID] = { when = table.concat(when, " "), text = Shorten(line), use = line:find("^Use: ") ~= nil }
                break
            end
        end
    end
    return read[itemID]
end

-- `bag`: a bag's number, `slot` a place in it; without `bag`, a slot of what's worn. Nil: no words yet, and Core.lua looks
-- again.
local function ReadTooltip(slot, itemID, bag)
    if read[itemID] ~= nil then
        return read[itemID]
    end
    if not READS then
        read[itemID] = false
        return false
    end
    local data
    if C_TooltipInfo and bag then
        data = Utils.Call(C_TooltipInfo.GetBagItem, bag, slot)
    elseif C_TooltipInfo then
        data = Utils.Call(C_TooltipInfo.GetInventoryItem, "player", slot)
    end
    return Read(itemID, data)
end

-- Looks at what's worn, in a job: first the words of what the list doesn't know, an item a step; then all of it at
-- once, so nobody sees a half of it.
function Synergy.Scan()
    for slot = FIRST_SLOT, LAST_SLOT do
        local itemID = Utils.Call(GetInventoryItemID, "player", slot)
        if Utils.IsUsableNumber(itemID) and not BS.ITEMS[itemID] and read[itemID] == nil then
            ReadTooltip(slot, itemID)
            BS.Queue.Rest()
        end
    end
    Synergy.waiting = false
    wipe(slots)
    wipe(worn)
    for _, entry in pairs(entries) do
        entry.on = false
    end
    for slot = FIRST_SLOT, LAST_SLOT do
        local itemID = Utils.Call(GetInventoryItemID, "player", slot)
        if Utils.IsUsableNumber(itemID) then
            slots[itemID] = slot
            local data = BS.ITEMS[itemID]
            if data == nil then
                data = read[itemID]
                Synergy.waiting = Synergy.waiting or data == nil
            end
            if data then
                Wear(itemID, data, itemID, slot)
            end
        end
    end
    for index, set in ipairs(BS.SETS) do
        local count, piece = 0, nil
        for _, itemID in ipairs(set.items) do
            if slots[itemID] then
                count, piece = count + 1, piece or itemID
            end
        end
        if count >= set.need then
            Wear("set" .. index, set, piece, slots[piece])
        end
    end
    -- what came off is asleep
    for _, entry in pairs(entries) do
        if not entry.on then
            entry.awake, entry.proven, entry.doubted, entry.beyond = false, false, false, false
        end
    end
end

-- Whether the game shows this buff on you. Where it keeps it secret (a fight, a battleground, a boss) it answers as if
-- there were none, so it's asked about that first; a client that can't say: every fight counts. Nil: untold.
local function HasAura(spellID)
    if not (spellID and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then
        return nil
    end
    local secret = C_Secrets and Utils.Call(C_Secrets.ShouldSpellAuraBeSecret, spellID)
    if secret == nil then
        secret = InCombatLockdown()
    end
    if secret then
        return nil
    end
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
    if not ok or Utils.IsSecret(aura) then
        return nil
    end
    return aura ~= nil
end

local function Fits(data)
    local now = BS.Place.now
    if data.place then
        return BS.Place.InGroup(data.place)
    end
    for word in data.when:gmatch("%a+") do
        if (word == "night" and now.night) or (word == "day" and not now.night) or (word == "water" and now.water > 0)
            or now.biomes[word] then
            return true
        end
    end
    return false
end

-- What wakes an entry: "place" (the biomes and named places), "time" (night or day) or "water".
local function Kind(entry)
    local when = entry.data.when
    return (when == "night" or when == "day") and "time" or when == "water" and "water" or "place"
end

-- --- in the bags --------------------------------------------------------------------------------

-- Gear in the bags that answers to a biome, the night or water: { key, item, data, bag = true }, one an item.
Synergy.bags = {}

local spare, looked = {}, {} -- the next look's list, and the items it has met
local packed = {} -- item to its entry, kept for good
local GEAR = { [2] = true, [4] = true } -- weapons and armor (trinkets and rings are armor)

local function IsGear(itemID)
    return GEAR[select(6, Utils.Call(C_Item.GetItemInfoInstant, itemID))] == true
end

local function BagCount()
    return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

-- An item of the bags: what it answers to, or false. Nil: its words aren't there yet.
local function Known(bag, slot, itemID)
    if BS.ITEMS[itemID] then
        return BS.ITEMS[itemID]
    end
    if read[itemID] == nil and not IsGear(itemID) then
        read[itemID] = false
    end
    if read[itemID] == nil then
        ReadTooltip(slot, itemID, bag)
        BS.Queue.Rest()
    end
    return read[itemID]
end

-- Looks through the bags: in a job, a bag a step (Core.lua). What's worn isn't counted twice. The last look stands
-- until this one is done.
function Synergy.ScanBags()
    wipe(spare)
    wipe(looked)
    local waiting = false
    if BiomeSynergyDB.bags ~= false and C_Container then
        for bag = 0, BagCount() do
            for slot = 1, Utils.Call(C_Container.GetContainerNumSlots, bag) or 0 do
                local itemID = Utils.Call(C_Container.GetContainerItemID, bag, slot)
                if Utils.IsUsableNumber(itemID) and not slots[itemID] and not looked[itemID] then
                    looked[itemID] = true
                    local data = Known(bag, slot, itemID)
                    waiting = waiting or data == nil
                    if data then
                        local entry = packed[itemID] or { key = "bag" .. itemID, item = itemID, bag = true }
                        entry.data = data
                        packed[itemID] = entry
                        spare[#spare + 1] = entry
                    end
                end
            end
            BS.Queue.Rest()
        end
    end
    Synergy.bags, spare = spare, Synergy.bags
    Synergy.bagsWaiting = waiting
end

-- What the bags hold for here, into `list`: "place", "time" or "water".
function Synergy.BagsHere(list, what)
    wipe(list)
    if BiomeSynergyDB.bags == false then
        return list
    end
    for _, entry in ipairs(Synergy.bags) do
        if Kind(entry) == what and not slots[entry.item] and Fits(entry.data) then
            entry.awake = true
            list[#list + 1] = entry
        end
    end
    return list
end

-- --- any item, worn or not -----------------------------------------------------------------------

local pieces = {} -- a set's piece to its set
for _, set in ipairs(BS.SETS) do
    for _, itemID in ipairs(set.items) do
        pieces[itemID] = set
    end
end

-- What an item answers to: by the lists, by its own words, or by the bonus of its set. Nil: to nothing, as far as we know.
-- `tip`: the game's data of its tooltip, for one the lists don't know.
function Synergy.Answers(itemID, tip)
    local data = BS.ITEMS[itemID] or read[itemID] or pieces[itemID]
    if not data and tip and READS and IsGear(itemID) then
        local known = read[itemID]
        data = Read(itemID, tip)
        if not data then
            read[itemID] = known -- (what it does may come a moment after the rest: a look that finds nothing is no answer)
        end
    end
    return data or nil
end

-- Whether it's awake here and now, or would be; and whether it's worn (a set: enough of it for its bonus).
function Synergy.State(itemID, data)
    for _, entry in ipairs(worn) do
        if entry.data == data and (data.items or entry.item == itemID) then
            return entry.awake, true
        end
    end
    return Fits(data), false
end

-- What would wake in another place, by its name (Place.Wakes): what's worn, then what the bags hold, into `list`.
function Synergy.There(list, name, home)
    wipe(list)
    for _, entry in ipairs(worn) do
        if BS.Place.Wakes(entry.data, name, home) then
            list[#list + 1] = entry
        end
    end
    if BiomeSynergyDB.bags ~= false then
        for _, entry in ipairs(Synergy.bags) do
            if not slots[entry.item] and BS.Place.Wakes(entry.data, name, home) then
                list[#list + 1] = entry
            end
        end
    end
    return list
end

-- Looks at everything worn again; `woke` and `slept` get what changed. A buff that's there is proof; one that isn't
-- proves nothing; while the game doesn't tell, what it proved before stands. `arriving`: the place has just changed.
-- The game takes the last place's buffs off you a moment later, so one that was there before proves nothing yet:
-- Core.lua looks again when that's settled.
function Synergy.Update(arriving)
    local woke, slept = Synergy.woke, Synergy.slept
    wipe(woke)
    wipe(slept)
    for _, entry in ipairs(worn) do
        local fits, seen = Fits(entry.data), HasAura(entry.data.aura)
        entry.doubted = arriving and seen and not fits and (entry.proven or entry.doubted) or false
        if entry.doubted then
            seen = false
        end
        if seen ~= nil or arriving then
            entry.proven, entry.beyond = seen == true, seen == true and not fits
        end
        local awake = fits or entry.beyond == true
        if awake ~= entry.awake then
            entry.awake = awake
            local list = awake and woke or slept
            list[#list + 1] = entry
        end
    end
    return woke, slept
end

-- Whether it's night: the game says so. For a client that doesn't: a worn night or day item's buff, seen on you, knows
-- it; else the clock. While such a buff is kept secret (a fight), it stays as it was: our hours are a guess, and
-- mustn't take turns with it.
function Synergy.Night()
    local night, told = BS.Place.IsNight()
    if told then
        return night
    end
    local untold = false
    for _, entry in ipairs(worn) do
        local when, aura = entry.data.when, entry.data.aura
        if aura and (when == "night" or when == "day") then
            local seen = HasAura(aura)
            if seen then
                return when == "night"
            end
            untold = untold or seen == nil
        end
    end
    if untold and BS.Place.now.night ~= nil then
        return BS.Place.now.night
    end
    return night
end

-- Whether anything worn answers to the time of day ("time") or to water ("water").
function Synergy.Wears(what)
    for _, entry in ipairs(worn) do
        if Kind(entry) == what then
            return true
        end
    end
    return false
end

-- Everything worn that `what` ("place", "time" or "water"; none: anything) keeps awake now, into `list`.
function Synergy.Here(list, what)
    wipe(list)
    for _, entry in ipairs(worn) do
        if entry.awake and (not what or Kind(entry) == what) then
            list[#list + 1] = entry
        end
    end
    return list
end

function Synergy.CountAwake()
    local count = 0
    for _, entry in ipairs(worn) do
        if entry.awake then
            count = count + 1
        end
    end
    return count
end

-- --- words ---------------------------------------------------------------------------------------

local function Number(kind, value, color)
    local text = BS.EFFECT_PERCENT[kind] and value .. "%" or tostring(value)
    return "|c" .. color .. (BS.EFFECT_PLAIN[kind] and "" or "+") .. text .. "|r"
end

-- An item's effect in words, its numbers in `color` ("ffrrggbb"). `part`, from 0 to 1, counts them up
-- from what it gives asleep to what it gives awake.
function Synergy.Effect(data, awake, color, part)
    local text = data.text or L[BS.EFFECTS[data.kind]]
    if not data.b then
        return text
    end
    local function Now(from, to)
        from = from or 0
        if not awake and from > 0 then
            return from
        elseif not awake then
            return to
        end
        return math.floor(from + (to - from) * (part or 1) + 0.5)
    end
    if data.b2 then
        return string.format(text, Number(data.kind, Now(data.a, data.b), color), Number(data.kind, Now(data.a2, data.b2), color))
    end
    return string.format(text, Number(data.kind, Now(data.a, data.b), color))
end

-- What an asleep item waits for: "Snowy", or the places it names.
function Synergy.Needs(data)
    local names = {}
    if data.place then
        for _, areaID in ipairs(BS.PLACES[data.place]) do
            local name = C_Map and Utils.Call(C_Map.GetAreaInfo, areaID)
            if Utils.IsUsableString(name) then
                names[#names + 1] = name
            end
        end
    else
        for word in data.when:gmatch("%a+") do
            names[#names + 1] = L[BS.Place.INFO[word].name]
        end
    end
    return table.concat(names, ", ")
end

-- The line under the place when gear wakes there: the world's voice, never a shout.
local LINES = {
    forest = "The wilds answer your gear",
    mountain = "The mountains lend their strength",
    snow = "The frost wakes your gear",
    desert = "The desert wind is with you",
    waste = "The wastes stir your gear",
    marsh = "The marsh breathes through your gear",
    haunted = "The restless dead lend their power",
    cave = "The deep stone hums in your gear",
    volcanic = "The fire below feeds your gear",
    city = "These walls stand with you",
    night = "The night wakes your gear",
    day = "Daylight warms your gear",
    water = "The water carries you",
}

function Synergy.Line(entry)
    for word in (entry.data.when or ""):gmatch("%a+") do
        if BS.Place.now.biomes[word] or word == "night" or word == "day" or word == "water" then
            return L[LINES[word]], BS.Place.INFO[word].color
        end
    end
    -- (awake by its buff, where the lists don't say so)
    local word = (entry.data.when or ""):match("%a+")
    if word then
        return L[LINES[word]], BS.Place.INFO[word].color
    end
    return L["This land remembers your gear"], BS.Place.Color()
end

-- A worn item's name, icon and quality color, from the game (what's worn is always loaded).
function Synergy.Item(entry)
    local link = entry.slot and Utils.Call(GetInventoryItemLink, "player", entry.slot)
    local name, _, quality = Utils.Call(C_Item and C_Item.GetItemInfo or GetItemInfo,
        Utils.IsUsableString(link) and link or entry.item)
    local icon = entry.slot and Utils.Call(GetInventoryItemTexture, "player", entry.slot)
        or C_Item and Utils.Call(C_Item.GetItemIconByID, entry.item)
    local color = ITEM_QUALITY_COLORS and Utils.IsUsableNumber(quality) and ITEM_QUALITY_COLORS[quality]
    if color then
        -- (the game's blue and purple are too deep for small words: a little of the way to white)
        return Utils.IsUsableString(name) and name or L["Your gear"], icon or 134400, 0.3 + color.r * 0.7,
            0.3 + color.g * 0.7, 0.3 + color.b * 0.7
    end
    return Utils.IsUsableString(name) and name or L["Your gear"], icon or 134400, 1, 1, 1
end
