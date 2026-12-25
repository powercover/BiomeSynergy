-- Things that go wrong only sometimes: each case in a world of its own. All of them run, and every failure is listed
-- in EDGE.failed (python suite.py runs them beside addon_smoke.lua, in a few parts at a time: PART of PARTS).
EDGE = { passed = 0, failed = {} }

local going -- the case's name
local turn = 0

local function ok(what, good, got)
    if good then
        EDGE.passed = EDGE.passed + 1
    else
        EDGE.failed[#EDGE.failed + 1] = going .. ": " .. what .. (got ~= nil and " (got " .. tostring(got) .. ")" or "")
    end
end

local function case(name, run)
    turn = turn + 1
    if PARTS and turn % PARTS ~= PART then return end
    going = name
    Mock.pace, Mock.width, Mock.locale = nil, 1366, nil
    local fine, err = pcall(run)
    if not fine then
        EDGE.failed[#EDGE.failed + 1] = name .. ": " .. tostring(err)
    end
end

local function texts(frame, out)
    out = out or {}
    if frame.shown then
        for _, region in ipairs(frame.regions or {}) do
            if region.kind == "FontString" and region.shown and region.text ~= "" then out[#out + 1] = region.text end
        end
        for _, child in ipairs(frame.children or {}) do texts(child, out) end
    end
    return out
end

local function says(frame, text)
    return table.concat(texts(frame), "\n"):find(text, 1, true) ~= nil
end

local function quiet(BS)
    ok("no errors", #BS.errors == 0, BS.errors[1] and BS.errors[1].label .. ": " .. BS.errors[1].message)
end

-- How often the game is asked for each of `names` while `run` runs, by any texture.
local function counted(names, run)
    local Texture = getmetatable(UIParent:CreateTexture())
    local count, first = {}, {}
    for _, name in ipairs(names) do
        count[name], first[name] = 0, Texture[name]
        Texture[name] = function(...)
            count[name] = count[name] + 1
            return first[name](...)
        end
    end
    run()
    for _, name in ipairs(names) do Texture[name] = nil end
    for name, fn in pairs(first) do Texture[name] = rawget(Texture, name) or fn end
    return count
end

local SNOW_BAND = "Equip: +12 Attack Power. This effect is doubled in Snowy areas."

-- --- places --------------------------------------------------------------------------------------

case("a dungeon by its number, whatever its name", function()
    local BS = Mock.Boot(nil, function()
        Mock.zone, Mock.subzone = "Tanaris", ""
        Mock.areaNames[17179] = "Shimmering Cavern"
    end)
    Mock.Play(4)
    for _, place in ipairs({ { 109, "Sunken Temple", "marsh" }, { 34, "Stormwind Stockade", "cave" }, { 531, "Ahn'Qiraj Temple", "desert" },
        { 36, "Deadmines", "cave" } }) do
        Mock.Enter(place[1], "party", place[2])
        Mock.Play(3)
        ok(place[2] .. ", its biomes", BS.Place.now.biomes[place[3]] and #BS.Place.now.names > 1, table.concat(BS.Place.now.names, " "))
        ok(place[2] .. ", its card", BS.Card.IsUp() and says(BiomeSynergyCard, place[2]))
        Mock.Play(12)
    end
    -- a part of one with biomes of its own
    Mock.Enter(3052, "raid", "Barrow Deeps")
    Mock.Play(12)
    Mock.subzone = "Shimmering Cavern"
    Mock.Fire("ZONE_CHANGED_INDOORS")
    Mock.Play(1)
    ok("a part of one", BS.Place.now.biomes.snow and BS.Place.now.biomes.cave, table.concat(BS.Place.now.names, " "))
    Mock.Enter(1, nil, "Tanaris")
    Mock.Play(1)
    ok("outside again", BS.Place.now.biomes.desert and not BS.Place.now.biomes.cave, table.concat(BS.Place.now.names, " "))
    quiet(BS)
end)

case("no name for a moment between two places", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Tanaris", "" end)
    Mock.Play(4)
    Mock.zone = ""
    Mock.Fire("ZONE_CHANGED_NEW_AREA")
    Mock.Play(0.3)
    ok("the last place stands", BS.Place.now.zone == "Tanaris" and BS.Place.now.biomes.desert, BS.Place.now.zone)
    Mock.Travel("Winterspring")
    Mock.Play(2)
    ok("the next one has its card", BS.Card.IsUp() and says(BiomeSynergyCard, "Winterspring"))
    quiet(BS)
end)

case("behind a loading screen", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Tanaris", "" end)
    Mock.Play(4)
    Mock.sounds = {}
    Mock.Fire("LOADING_SCREEN_ENABLED")
    Mock.map, Mock.instance, Mock.zone = 409, "raid", "Molten Core"
    Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
    Mock.Fire("ZONE_CHANGED_NEW_AREA")
    Mock.Play(3)
    ok("the card waits", not BS.Card.IsUp() and #Mock.sounds == 0)
    Mock.gear = { [2] = 278611 }
    Mock.auras[1308511] = true
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 2)
    Mock.Play(2)
    ok("and so does what gear has to say", not BS.Card.IsUp() and #Mock.sounds == 0, #Mock.sounds)
    Mock.Fire("LOADING_SCREEN_DISABLED")
    Mock.Play(0.5)
    ok("and is seen from its first moment", BS.Card.IsUp() and says(BiomeSynergyCard, "Molten Core"))
    Mock.Play(12)
    Mock.Fire("LOADING_SCREEN_ENABLED")
    Mock.map, Mock.instance, Mock.zone = 1, nil, "Winterspring"
    Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
    Mock.Play(20)
    ok("an end that's never told doesn't hold it for good", BS.Place.now.zone == "Winterspring", BS.Place.now.zone)
    Mock.Play(12)
    -- in and right out again: the first one's patience isn't the second one's
    Mock.Enter(409, "raid", "Molten Core")
    Mock.Play(8)
    Mock.Fire("LOADING_SCREEN_ENABLED")
    Mock.map, Mock.instance, Mock.zone = 1, nil, "Tanaris"
    Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
    Mock.sounds = {}
    Mock.Play(4)
    ok("nothing plays behind the second", #Mock.sounds == 0, #Mock.sounds)
    Mock.Fire("LOADING_SCREEN_DISABLED")
    Mock.Play(1)
    ok("and then it does", says(BiomeSynergyCard, "Tanaris") and #Mock.sounds == 1)
    quiet(BS)
end)

-- --- gear ----------------------------------------------------------------------------------------

case("a buff that lingers from the last place", function()
    local BS = Mock.Boot(nil, function()
        Mock.zone, Mock.subzone = "Winterspring", ""
        Mock.gear, Mock.items = { [2] = 278611 }, { [278611] = { "Icefang", 4 } }
        Mock.auras[1308511] = true
    end)
    Mock.Play(4)
    local worn = BS.Synergy.worn[1]
    ok("awake, its buff seen", worn.awake and worn.proven)
    -- the game's server takes the buff away a moment after you've left
    Mock.Travel("Tanaris")
    Mock.Play(0.4)
    Mock.auras[1308511] = nil
    Mock.Play(2.4)
    ok("not on the new place's card", BS.Card.IsUp() and not says(BiomeSynergyCard, "Icefang"))
    Mock.Play(1.5)
    ok("it rests", not worn.awake and not worn.proven, tostring(worn.awake) .. " " .. tostring(worn.proven))
    Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
    ok("and waits for snow", says(BiomeSynergyMinimapPopup, "Waits for: Snowy"))
    Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
    Mock.Play(12)
    -- a place the lists don't know: there the buff stays, and that's proof
    Mock.auras[1308511] = true
    Mock.Travel("Winterspring")
    Mock.Play(12)
    Mock.Travel("Tanaris")
    Mock.Play(1.5)
    ok("not believed at once", not says(BiomeSynergyCard, "Icefang"))
    Mock.Play(3)
    ok("still there: awake, and on the card", worn.awake and says(BiomeSynergyCard, "Icefang"), worn.awake)
    quiet(BS)
end)

-- --- night and day -------------------------------------------------------------------------------

case("the game says when night falls", function()
    -- (not when a guide's clock does: here it's twenty to eight)
    local BS = Mock.Boot({ time = "always" }, function()
        Mock.zone, Mock.hour, Mock.minute = "Winterspring", 19, 30
        Mock.dusk, Mock.dawn = 19 * 60 + 40, 6 * 60
    end)
    Mock.Play(40, 10)
    ok("day still", BS.Place.now.night == false)
    Mock.Clock(19, 40)
    Mock.Play(0.5)
    ok("its card at once", BS.Place.now.night == true and BS.Card.IsUp() and says(BiomeSynergyCard, "Nightfall"))
    Mock.Play(12)
    -- the popup's countdown: by the hours the game was seen to turn at
    Mock.Clock(20, 40)
    Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
    ok("no hours made up", says(BiomeSynergyMinimapPopup, "Night, day breaks in 8h 50m") or says(BiomeSynergyMinimapPopup, "Night"))
    Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
    Mock.Clock(6, 0)
    Mock.Play(12)
    ok("daybreak too", BS.Place.now.night == false)
    Mock.Clock(18, 40)
    Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
    ok("and the next night's hour is known", says(BiomeSynergyMinimapPopup, "Day, night falls in 1h 0m"))
    Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
    BS.ResetSettings()
    ok("for good", BiomeSynergyDB.hours and BiomeSynergyDB.hours.night == 19 * 60 + 40 and BiomeSynergyDB.hours.day == 360)
    quiet(BS)
end)

case("hours that don't fit", function()
    local BS = Mock.Boot(nil, function()
        Mock.zone, Mock.hour, Mock.minute = "Winterspring", 20, 0
        Mock.dusk = 19 * 60
    end)
    Mock.Play(4)
    Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
    ok("the popup says night, and no more", BS.Place.now.night == true and says(BiomeSynergyMinimapPopup, "Night")
        and not says(BiomeSynergyMinimapPopup, "falls in") and not says(BiomeSynergyMinimapPopup, "breaks in"))
    quiet(BS)
end)

case("a step into another part as night falls", function()
    local BS = Mock.Boot({ time = "always" }, function() Mock.zone, Mock.hour, Mock.minute = "Winterspring", 20, 59 end)
    Mock.Play(4)
    Mock.hour, Mock.minute = 21, 0
    Mock.subzone = "Frostfire Hot Springs"
    Mock.Fire("ZONE_CHANGED")
    local shown = false
    for _ = 1, 13 do
        Mock.Play(1)
        shown = shown or says(BiomeSynergyCard, "Nightfall") and BS.Card.IsUp()
    end
    ok("the card isn't lost", shown and BS.Place.now.night == true)
    quiet(BS)
end)

case("a client without one of the events", function()
    -- (whichever comes first or last: the others are heard all the same)
    for _, event in ipairs({ "DIEL_CYCLE_CHANGED", "ENCOUNTER_START", "MIRROR_TIMER_START" }) do
        Mock.known[event] = nil
        local fine, BS = pcall(Mock.Boot, nil, function() Mock.zone = "Tanaris" end)
        Mock.known[event] = true
        local heard = 0
        for name in pairs(Mock.known) do
            if fine and next(Mock.events[name] or {}) then heard = heard + 1 end
        end
        -- (the two for buffs come only after a new place, and ADDON_LOADED has done its work)
        ok("the rest are heard without " .. event, fine and heard == 13, fine and heard or BS)
    end
end)

case("a moment without an answer", function()
    -- a night item worn by day, its buff on: what the game said last counts for more than any guess
    local BS = Mock.Boot(nil, function()
        Mock.zone, Mock.hour, Mock.gear = "Winterspring", 14, { [13] = 279488 }
        Mock.auras[1308021] = true
    end)
    Mock.Play(4)
    local tell = C_DateAndTime.IsDayTime
    C_DateAndTime.IsDayTime = function() return Mock.SECRET end
    Mock.Play(12)
    ok("no night falls by it", BS.Place.now.night == false and not BS.Card.IsUp(), BS.Place.now.night)
    C_DateAndTime.IsDayTime = tell
    Mock.Play(12)
    ok("nor day breaks", BS.Place.now.night == false and not BS.Card.IsUp())
    -- and a place without a name right after a loading screen is asked again, by itself
    Mock.Enter(1, nil, "")
    Mock.Play(1)
    Mock.zone, Mock.hour = "Tanaris", 23
    Mock.Play(1)
    ok("a name that comes without a word is found", BS.Place.now.zone == "Tanaris" and BS.Place.now.night == true, BS.Place.now.zone)
    quiet(BS)
end)

case("a dungeon with an hour of its own", function()
    local BS = Mock.Boot({ time = "always" }, function() Mock.zone = "Tanaris" end)
    Mock.Play(40, 10)
    Mock.day = false
    Mock.sounds = {}
    Mock.Enter(329, "party", "Stratholme")
    Mock.Fire("DIEL_CYCLE_CHANGED", false)
    Mock.Play(0.04, 60)
    ok("nothing comes before the place itself", not BS.Card.IsUp())
    local fell = false
    for _ = 1, 25 do
        Mock.Play(1, 10)
        fell = fell or says(BiomeSynergyCard, "Nightfall") and BS.Card.IsUp()
    end
    ok("it's night there", BS.Place.now.night == true)
    ok("and no night fell as you came in", not fell)
    ok("nor was one heard", not table.concat(Mock.sounds, " "):find("[Nn]ight"), table.concat(Mock.sounds, " "))
    ok("nor is its hour taken for the world's", not BiomeSynergyDB.hours)
    quiet(BS)
end)

case("a day item's buff, by night", function()
    local BS = Mock.Boot(nil, function()
        C_DateAndTime = nil -- (a client that doesn't say)
        Mock.gear, Mock.hour = { [13] = 278545 }, 22
        Mock.auras[1308024] = true
    end)
    Mock.Play(14, 10)
    ok("it's day, whatever the clock says", BS.Place.now.night == false, BS.Place.now.night)
    Mock.auras = {}
    Mock.Play(14, 10)
    ok("and night without it", BS.Place.now.night == true, BS.Place.now.night)
    quiet(BS)
end)

case("a fight hides the night's buff", function()
    -- (a client that doesn't say when it's night, and our hours are wrong: the buff knows, but not in a fight)
    local BS = Mock.Boot(nil, function()
        C_DateAndTime = nil
        Mock.zone, Mock.hour = "Winterspring", 14
        Mock.gear, Mock.auras[1308021] = { [8] = 279488 }, true
    end)
    Mock.Play(24, 10)
    ok("it's night, by its buff", BS.Place.now.night == true, BS.Place.now.night)
    Mock.Play(12)
    Mock.Fight()
    local shown = false
    for _ = 1, 25 do
        Mock.Play(1, 10)
        shown = shown or BS.Card.IsUp()
    end
    ok("a fight doesn't bring the day", BS.Place.now.night == true and not shown, BS.Place.now.night)
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.Play(12, 10)
    ok("nor its end another night", not BS.Card.IsUp())
    quiet(BS)
end)

case("buffs kept secret in a battleground", function()
    -- gear awake by its buff alone, in a place the lists don't know
    local BS = Mock.Boot(nil, function()
        Mock.zone, Mock.gear = "Tanaris", { [2] = 278611 }
        Mock.auras[1308511] = true
    end)
    Mock.Play(4)
    local worn = BS.Synergy.worn[1]
    ok("awake by its buff", worn.awake and worn.beyond)
    Mock.Fight()
    Mock.subzone = "Some Corner"
    Mock.Fire("ZONE_CHANGED")
    Mock.Play(3)
    ok("a fight's silence puts nothing to sleep, and shows no card", worn.awake and not BS.Card.IsUp(), worn.awake)
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.Play(1)
    Mock.Enter(489, "pvp", "Warsong Gulch")
    Mock.Play(5)
    ok("but another place does", not worn.awake)
    quiet(BS)
end)

case("a passing player's buff", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(1)
    Mock.Fire("UNIT_AURA", "player", { addedAuras = {
        { spellId = 801, name = "Stranger's Blessing", icon = 1, isFromPlayerOrPlayerPet = true },
        { spellId = 802, name = "Bitter Cold", icon = 1, isHarmful = true, isFromPlayerOrPlayerPet = false } } })
    Mock.Play(3)
    ok("isn't the place's gift", not says(BiomeSynergyCard, "Stranger's Blessing") and says(BiomeSynergyCard, "Bitter Cold"))
    quiet(BS)
end)

case("late words right after login", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.gear = "Winterspring", { [2] = 999301 } end)
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 2) -- (some logins tell of the gear you came with)
    Mock.Play(2)
    Mock.tips[999301] = { "Late Band", SNOW_BAND }
    local shown = false
    for _ = 1, 30 do
        Mock.Play(0.3)
        shown = shown or BS.Card.IsUp()
    end
    ok("known", BS.Synergy.worn[1] and BS.Synergy.worn[1].awake)
    ok("but no card: nothing was put on", not shown)
    Mock.gear = { [2] = 999302 }
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 2)
    Mock.Play(1)
    Mock.tips[999302] = { "Later Band", SNOW_BAND }
    Mock.Play(4)
    ok("what's put on has its card, once it's known", BS.Card.IsUp())
    quiet(BS)
end)

case("gear that goes to rest", function()
    local BS = Mock.Boot({ showAsleep = true }, function()
        Mock.zone, Mock.gear, Mock.items = "Winterspring", { [2] = 278611 }, { [278611] = { "Icefang", 4 } }
    end)
    Mock.Play(4)
    -- the card waits for a banner, longer than it takes to look at the gear again
    Mock.toast = {}
    Mock.Travel("Tanaris")
    Mock.Play(5)
    Mock.toast = nil
    Mock.Play(4)
    ok("is said so on a card that had to wait", says(BiomeSynergyCard, "Icefang") and says(BiomeSynergyCard, "At rest"))
    Mock.Play(12)
    -- and wakes where it stands, if its buff turns out to stay
    Mock.auras[1308511] = true
    Mock.Travel("Winterspring")
    Mock.Play(12)
    Mock.Travel("Tanaris")
    Mock.Play(5)
    local _, times = table.concat(texts(BiomeSynergyCard), "\n"):gsub("Icefang", "")
    ok("listed once", times == 1 and not says(BiomeSynergyCard, "At rest"), times)
    quiet(BS)
end)

case("words that come late, again and again", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    for turn = 1, 7 do
        local itemID = 999500 + turn
        Mock.gear = { [2] = itemID }
        Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 2)
        Mock.Play(1)
        Mock.tips[itemID] = { "Band " .. turn, SNOW_BAND }
        Mock.Play(4)
        local worn = BS.Synergy.worn[1]
        ok("worn, item " .. turn, worn and worn.item == itemID, worn and worn.item)
    end
    Mock.bags = { [0] = { [1] = 999600 } }
    Mock.Fire("BAG_UPDATE_DELAYED")
    Mock.Play(2)
    Mock.tips[999600] = { "Band in a Bag", SNOW_BAND }
    Mock.Play(5)
    ok("in a bag", BS.Synergy.bags[1] and BS.Synergy.bags[1].item == 999600, #BS.Synergy.bags)
    quiet(BS)
end)

case("a whole new set of gear nobody knows", function()
    -- (a clock of its own: each tooltip takes half a millisecond)
    local spent, most, before = 0, 0, 0
    local BS = Mock.Boot(nil, function()
        Mock.zone = "Winterspring"
        debugprofilestop = function() return spent end
    end)
    Mock.Play(4)
    local read = C_TooltipInfo.GetInventoryItem
    C_TooltipInfo.GetInventoryItem = function(...)
        spent = spent + 0.5
        return read(...)
    end
    for slot = 1, 16 do
        Mock.gear[slot] = 999700 + slot
        Mock.tips[999700 + slot] = { "Piece " .. slot, SNOW_BAND }
    end
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
    before = spent
    for _ = 1, 90 do
        local start = spent
        Mock.Frame(1 / 30)
        most = math.max(most, spent - start)
    end
    ok("read in small steps", most <= 2 and spent - before >= 8, most .. " ms in one frame")
    ok("all of it known", #BS.Synergy.worn == 16, #BS.Synergy.worn)
    quiet(BS)
end)

case("the bags, looked through in steps", function()
    local BS = Mock.Boot(nil, function()
        Mock.bags = { [0] = { [1] = 278611 }, [1] = { [1] = 7052 }, [2] = { [1] = 12930 } }
    end)
    Mock.Play(4)
    ok("three", #BS.Synergy.bags == 3, #BS.Synergy.bags)
    local rest = BS.Queue.Rest
    BS.Queue.Rest = coroutine.yield
    local look = coroutine.create(BS.Synergy.ScanBags)
    coroutine.resume(look)
    ok("the last look stands until the next is done", #BS.Synergy.bags == 3, #BS.Synergy.bags)
    BS.Queue.Rest = rest
end)

case("another language's client", function()
    local reads = 0
    local BS = Mock.Boot(nil, function()
        GetLocale = function() return "deDE" end
        Mock.gear = { [1] = 999801, [2] = 278611 }
        local read = C_TooltipInfo.GetInventoryItem
        C_TooltipInfo.GetInventoryItem = function(...)
            reads = reads + 1
            return read(...)
        end
    end)
    Mock.Play(12)
    ok("no tooltip is read for words it can't know", reads == 0, reads)
    quiet(BS)
end)

case("a night item put on by night", function()
    local BS = Mock.Boot(nil, function()
        Mock.zone, Mock.hour = "Winterspring", 23
        Mock.items = { [279488] = { "Moonless Treads", 3 } }
    end)
    Mock.Play(12)
    Mock.gear = { [8] = 279488 }
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 8)
    Mock.Play(4)
    ok("is on its card", BS.Card.IsUp() and says(BiomeSynergyCard, "Moonless Treads"))
    quiet(BS)
end)

case("out of the water before its card came", function()
    local BS = Mock.Boot({ water = "always" }, function() Mock.zone = "Winterspring" end)
    Mock.Play(4)
    Mock.toast = {}
    Mock.swim = true
    Mock.Play(2.5)
    Mock.swim = false
    Mock.Play(2)
    Mock.toast = nil
    Mock.Play(2)
    ok("no late word of the water", not (BS.Card.IsUp() and says(BiomeSynergyCard, "Into the water")))
    quiet(BS)
end)

case("a fight ends with the popup open", function()
    local BS = Mock.Boot(nil, function()
        Mock.zone = "Winterspring"
        Mock.gear = { [2] = 278611 }
    end)
    Mock.Play(4)
    Mock.Fight()
    Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
    Mock.Play(0.5)
    Mock.auras[1308511] = true
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.Play(0.5)
    ok("it says what can be seen again", says(BiomeSynergyMinimapPopup, "buff seen"))
    quiet(BS)
end)

-- --- the card --------------------------------------------------------------------------------------

local function Picture()
    return BiomeSynergyCard.children[1]
end

case("the button clicked in a fight", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Fight()
    BiomeSynergyMinimapButton:Click("LeftButton")
    Mock.Play(1)
    ok("outdoors: the place, as asked", BS.Card.IsUp())
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.Enter(409, "raid", "Molten Core")
    Mock.Play(14)
    Mock.Fight()
    BiomeSynergyMinimapButton:Click("LeftButton")
    SlashCmdList.BIOMESYNERGY("show")
    Mock.Play(1)
    ok("in a raid: nothing over the fight", not BS.Card.IsUp())
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.encounter = true
    BiomeSynergyMinimapButton:Click("LeftButton")
    Mock.Play(1)
    ok("nor over a boss the others fight", not BS.Card.IsUp())
    Mock.encounter = false
    BiomeSynergyMinimapButton:Click("LeftButton")
    Mock.Play(1)
    ok("and between fights, as asked", BS.Card.IsUp())
    quiet(BS)
end)

case("the first card of a session", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    local function ground(name)
        for _, texture in ipairs(Picture().regions) do
            if tostring(texture.file):find("Ground" .. name, 1, true) and texture.shown then return true end
        end
        return false
    end
    Mock.Play(0.4)
    ok("opens on the place you left", ground("Sand") and not ground("Snow"))
    Mock.Play(3)
    ok("and turns into the one you're in", ground("Snow") and not ground("Sand"))
    quiet(BS)
end)

case("the button clicked twice", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Winterspring" end)
    Mock.Play(4)
    BiomeSynergyMinimapButton:Click("LeftButton")
    Mock.Play(0.1)
    BiomeSynergyMinimapButton:Click("LeftButton")
    Mock.Play(2)
    ok("the picture is whole", math.abs(Picture().alpha - 0.9) < 0.01, Picture().alpha)
    quiet(BS)
end)

case("a new place as the card leaves", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Winterspring" end)
    Mock.Play(4)
    Mock.Travel("Tanaris")
    Mock.Play(7.5)
    ok("half gone", BiomeSynergyCard.alpha < 0.9 and BiomeSynergyCard.alpha > 0.1, BiomeSynergyCard.alpha)
    local last, most = BiomeSynergyCard.alpha * Picture().alpha, 0
    Mock.Fire("ZONE_CHANGED_NEW_AREA")
    Mock.Travel("Winterspring")
    for _ = 1, 40 do
        Mock.Frame(1 / 30)
        local seen = BiomeSynergyCard.alpha * Picture().alpha
        most, last = math.max(most, math.abs(seen - last)), seen
    end
    ok("no jump in the picture", most < 0.12, most)
    ok("and it's back", BS.Card.IsUp() and last > 0.85 and says(BiomeSynergyCard, "Winterspring"), last)
    quiet(BS)
end)

case("two long names in a row", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    for turn = 1, 3 do
        Mock.Travel("The Halls of a Name so Long that No Sign in Any Land Could Ever Hold All of It at Once, Part " .. turn)
        Mock.Play(1)
        ok("name " .. turn .. " fits", BiomeSynergyCard.title:GetStringWidth() <= 521, BiomeSynergyCard.title:GetStringWidth())
        Mock.Play(12)
    end
    quiet(BS)
end)

case("the popup in a place of many biomes", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris"; Mock.gear = { [9] = 278915 } end)
    Mock.Play(4)
    for _, place in ipairs({ { 230, "Blackrock Depths", 3 }, { 2974, "A Hold with a Name Longer than Most of Them", 4 }, { 229, "Blackrock Spire", 3 } }) do
        Mock.Enter(place[1], "party", place[2])
        Mock.Play(4)
        Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
        Mock.Play(0.5)
        ok(place[2] .. ": its biomes", #BS.Place.now.names == place[3], #BS.Place.now.names)
        local crowded = Mock.Crowded(BiomeSynergyMinimapPopup)
        ok(place[2] .. ": all of it fits", #crowded == 0, table.concat(crowded, "; "))
        Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
    end
    quiet(BS)
end)

case("where to find the addon, in About", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    BS.Settings.Toggle()
    Mock.Play(3)
    local boxes = {}
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "EditBox" and frame:IsVisible() then boxes[#boxes + 1] = frame.text end
    end
    ok("CurseForge and Wago", table.concat(boxes, " ") == "https://www.curseforge.com/wow/addons/biome-synergy "
        .. "https://addons.wago.io/addons/biome-synergy", table.concat(boxes, " "))
    ok("nothing is coming soon", not says(BiomeSynergySettings, "Coming soon"))
    quiet(BS)
end)

case("what's new, from the version in About", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    ok("never by itself", not BiomeSynergyNews)
    BS.Settings.Toggle()
    Mock.Play(3)
    local version = BiomeSynergySettings.version
    Mock.Run(version, "OnEnter")
    ok("the version says so", GameTooltip:IsVisible() and GameTooltip.says == "What's new", GameTooltip.says)
    Mock.Run(version, "OnLeave")
    ok("and stops saying so", not GameTooltip:IsVisible())
    version:Click("LeftButton")
    Mock.Play(12)
    ok("a click opens it", BiomeSynergyNews:IsVisible() and says(BiomeSynergyNews, "WHAT'S NEW  ·  " .. BS.News.VERSION))
    Mock.Escape()
    ok("Escape closes it, not the settings", not BiomeSynergyNews:IsVisible() and SettingsPanel:IsShown())
    Mock.Escape()
    ok("the next one closes the settings", not SettingsPanel:IsShown() and not GameMenuFrame:IsShown())
    SlashCmdList.BIOMESYNERGY("news")
    Mock.Play(1)
    ok("/biome news", BiomeSynergyNews:IsVisible())
    BiomeSynergyNews.button:Click("LeftButton")
    ok("its button closes it", not BiomeSynergyNews:IsVisible())
    Mock.Play(1)
    ok("its picture rests", not BiomeSynergyNews.scene.canvas.scripts.OnUpdate)
    for _, timer in ipairs(Mock.timers) do
        ok("no timer goes on", not timer.every or timer.cancelled or timer.every ~= 5)
    end
    quiet(BS)
end)

case("what's new and a fight", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    -- outdoors: it stays, and opens in a fight too
    SlashCmdList.BIOMESYNERGY("news")
    Mock.Fight()
    Mock.Play(1)
    ok("it stays outdoors", BiomeSynergyNews:IsVisible())
    Mock.Escape()
    ok("Escape in a fight, with the game's windows", not BiomeSynergyNews:IsVisible())
    SlashCmdList.BIOMESYNERGY("news")
    Mock.Play(1)
    ok("opened in a fight", BiomeSynergyNews:IsVisible())
    Mock.Escape()
    ok("closed in it", not BiomeSynergyNews:IsVisible() and not GameMenuFrame:IsShown())
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    -- in a raid: never over a fight
    Mock.Enter(409, "raid", "Molten Core")
    Mock.Play(14)
    SlashCmdList.BIOMESYNERGY("news")
    Mock.Play(1)
    ok("before the pull it may", BiomeSynergyNews:IsVisible())
    Mock.Fight()
    ok("gone at the pull", not BiomeSynergyNews:IsVisible())
    SlashCmdList.BIOMESYNERGY("news")
    Mock.Play(1)
    ok("and not in the fight", not BiomeSynergyNews:IsVisible())
    quiet(BS)
end)

-- The sun in a window's picture: how high its foot is over the picture's, its color, or nil when it isn't up.
local function Sun(frame)
    for _, region in ipairs(frame.regions or {}) do
        if region.file and region.file:find("\\Sun$") and region:IsVisible() then
            local _, foot = Mock.Rect(region)
            local _, ground = Mock.Rect(frame)
            return (foot - ground) / Mock.Scale(frame), region.cr, region.cb, region.alpha
        end
    end
    for _, child in ipairs(frame.children or {}) do
        if child.shown then
            local y, r, b, a = Sun(child)
            if y then return y, r, b, a end
        end
    end
end

case("the light of the hour", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end) -- (half past two)
    Mock.Play(14)
    local high = Sun(BiomeSynergyMinimapButton)
    ok("the sun is high at midday", BS.Place.now.glow == 0 and high, BS.Place.now.glow)
    Mock.hour, Mock.minute = 19, 45
    Mock.Play(12)
    ok("lower in the evening", BS.Place.now.glow == 0.25, BS.Place.now.glow)
    Mock.hour, Mock.minute = 20, 45
    Mock.Play(12)
    local low, _, blue = Sun(BiomeSynergyMinimapButton)
    ok("low before nightfall", BS.Place.now.glow == 1 and low < high - 3, low)
    ok("and golden", blue < 0.5, blue)
    Mock.Travel("Winterspring")
    Mock.Play(5)
    local _, _, there = Sun(BiomeSynergyCard)
    ok("on the card too", there and there < 0.5, there)
    Mock.Play(12)
    -- night: it goes down from where it stands
    low = Sun(BiomeSynergyMinimapButton)
    Mock.Clock(21, 0)
    local top, pale = low, 0
    for _ = 1, 120 do
        Mock.Frame(1 / 30)
        local y, _, b = Sun(BiomeSynergyMinimapButton)
        top, pale = math.max(top, y or 0), math.max(pale, b or 0)
    end
    ok("it sinks from there, never up first", top <= low + 0.6, top - low)
    ok("golden to the end", pale < 0.5, pale)
    ok("and is gone", BS.Place.now.night and not Sun(BiomeSynergyMinimapButton))
    -- day breaks: it comes up golden, and climbs
    Mock.Clock(5, 30)
    pale = 0
    for _ = 1, 120 do
        Mock.Frame(1 / 30)
        local _, _, b = Sun(BiomeSynergyMinimapButton)
        pale = math.max(pale, b or 0)
    end
    ok("golden from the first", BS.Place.now.glow == 1 and pale > 0 and pale < 0.5, pale)
    Mock.hour, Mock.minute = 9, 0
    Mock.Play(12)
    ok("high again", BS.Place.now.glow == 0 and math.abs(Sun(BiomeSynergyMinimapButton) - high) < 1.5, Sun(BiomeSynergyMinimapButton))
    -- no sky, no sun: nothing changes
    local cave = BS.Scene.New(UIParent, { width = 900, height = 120, mask = "Veil" })
    cave:SetLook({ cave = true }, false, 0, true, 1)
    local out = {}
    BS.Scene.Light(cave.look, out)
    ok("a cave stays as it is", cave.look.glow == 0 and out[4] < 0.3, out[4])
    -- a game whose night comes at another hour than ours: no evening light at the wrong time
    Mock.hour, Mock.minute, Mock.day = 22, 30, true
    Mock.Play(12)
    ok("no guessing", BS.Place.now.glow == 0, BS.Place.now.glow)
    quiet(BS)
end)

case("nightfall, hours after the last card", function()
    local BS = Mock.Boot({ time = "always" }, function() Mock.zone = "Tanaris" end) -- (half past two)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(14)
    Mock.hour, Mock.minute = 20, 55
    Mock.Play(12)
    Mock.Clock(21, 0)
    Mock.Play(0.4)
    local y, _, blue = Sun(BiomeSynergyCard)
    ok("its card opens on the evening, not on midday", y and y < 30 and blue < 0.5, y)
    quiet(BS)
end)

case("an update with new files, and only a reload", function()
    -- the game reads which files there are as it starts: until it's restarted, the new code runs without the new ones
    for _, file in ipairs({ "Cinema.lua", "News.lua" }) do
        Mock.without, Mock.locale = file, "ruRU"
        BiomeSynergyMinimapButton, BiomeSynergyCard = nil, nil
        local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
        Mock.without = nil
        Mock.Play(4)
        local function said() return table.concat(Mock.chat, "\n") end
        ok(file .. ": it says why", said():find("требует перезапуска игры", 1, true), said())
        local lines = #Mock.chat
        Mock.Travel("Winterspring")
        Mock.Fight()
        Mock.Play(6)
        ok(file .. ": once, and nothing else of ours runs", #Mock.chat == lines and not BiomeSynergyMinimapButton and not BiomeSynergyCard)
        SlashCmdList.BIOMESYNERGY("")
        BiomeSynergy_OnAddonCompartmentClick("BiomeSynergy", "LeftButton")
        BiomeSynergy_OnAddonCompartmentEnter("BiomeSynergy", UIParent)
        BiomeSynergy_OnAddonCompartmentLeave("BiomeSynergy", UIParent)
        ok(file .. ": and when it's asked for", #Mock.chat == lines + 2, #Mock.chat - lines)
        quiet(BS)
    end
    Mock.locale = nil
end)

case("capitals, in every language", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    for words, right in pairs({ ["Größe"] = "GRÖSSE", ["Éveillé à l'été"] = "ÉVEILLÉ À L'ÉTÉ", ["Tamaño"] = "TAMAÑO", ["Posição"] = "POSIÇÃO",
        ["Ещё ёлка, яблоко"] = "ЕЩЁ ЁЛКА, ЯБЛОКО", ["Її ґанок є"] = "ЇЇ ҐАНОК Є", ["크기"] = "크기", ["尺寸 a"] = "尺寸 A",
        ["|cffa8a8aeso|r"] = "|cffa8a8aeso|r" }) do
        ok(words, BS.Utils.Upper(words) == right, BS.Utils.Upper(words))
    end
    quiet(BS)
end)

case("whose land it is, in every language of the game", function()
    local BS
    local kinds = { sanctuary = "SANCTUARY_TERRITORY", contested = "CONTESTED_TERRITORY", combat = "COMBAT_ZONE", arena = "FREE_FOR_ALL_TERRITORY",
        hostile = "FACTION_CONTROLLED_TERRITORY", friendly = "FACTION_CONTROLLED_TERRITORY" }
    local seen = {}
    for language, words in pairs(Mock.GAME) do
        Mock.locale = language
        BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
        Mock.Play(4)
        for kind, name in pairs(kinds) do
            for _, side in ipairs({ "Alliance", "Horde" }) do
                Mock.pvp, Mock.faction = kind, side
                Mock.Travel(Mock.zone == "Tanaris" and "Winterspring" or "Tanaris")
                Mock.Play(4)
                -- as the game's own line, drawn by the client: without its brackets, in capitals (its Italian is English: ours isn't)
                local bare = Mock.Drawn(words[name]:format(words[side == "Horde" and "FACTION_HORDE" or "FACTION_ALLIANCE"]))
                bare = BS.Utils.Upper(bare:match("^%((.*)%)$") or bare:match("^\239\188\136(.*)\239\188\137$") or bare)
                local land = Mock.Drawn(BiomeSynergyCard.land.text)
                ok(language .. ", " .. kind .. ", " .. side, (land == bare) == (language ~= "itIT") and not land:find("[|%%()]"), land)
                seen[language .. kind .. side] = land
                Mock.Play(10)
            end
        end
        quiet(BS)
    end
    ok("the Horde's, in Russian", seen.ruRUhostileHorde == "ТЕРРИТОРИЯ ОРДЫ", seen.ruRUhostileHorde)
    ok("the Alliance's, in Russian", seen.ruRUhostileAlliance == "ТЕРРИТОРИЯ АЛЬЯНСА", seen.ruRUhostileAlliance)
    ok("in German", seen.deDEfriendlyAlliance == "TERRITORIUM DER ALLIANZ", seen.deDEfriendlyAlliance)
    ok("in Italian", seen.itIThostileHorde == "TERRITORIO DELL'ORDA", seen.itIThostileHorde)
    -- in the language chosen here, whatever the game speaks (it has no Ukrainian)
    for _, each in ipairs({ { "ukUA", "ruRU", "ТЕРИТОРІЯ ОРДИ" }, { "ukUA", "enUS", "ТЕРИТОРІЯ ОРДИ" }, { "deDE", "ruRU", "TERRITORIUM DER HORDE" },
        { "enUS", "ruRU", "HORDE TERRITORY" }, { "ruRU", "enUS", "ТЕРРИТОРИЯ ОРДЫ" } }) do
        Mock.locale = each[2]
        BS = Mock.Boot({ language = each[1] }, function() Mock.zone = "Tanaris" end)
        Mock.Play(4)
        Mock.pvp, Mock.faction = "hostile", "Horde"
        Mock.Travel("Winterspring")
        Mock.Play(4)
        ok(each[1] .. " in a game in " .. each[2], BiomeSynergyCard.land.text == each[3], BiomeSynergyCard.land.text)
    end
    -- a name we have no bent form of: the game's line as it is, for the client to bend
    Mock.locale = "ruRU"
    BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.pvp, Mock.faction = "friendly", "Прибрежный Картель"
    Mock.Travel("Winterspring")
    Mock.Play(4)
    ok("another side", BiomeSynergyCard.land.text == "Территория |3-7(Прибрежный Картель)", BiomeSynergyCard.land.text)
    Mock.locale = nil
end)

case("a new land after dark, the last card by day", function()
    local BS = Mock.Boot({ time = "never" }, function() Mock.zone = "Tanaris" end) -- (half past two)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(14)
    Mock.Clock(21, 0)
    Mock.Play(30)
    Mock.Travel("Tanaris")
    local seen
    for _ = 1, 30 do
        Mock.Frame(1 / 30)
        seen = seen or Sun(BiomeSynergyCard)
    end
    ok("no sun in it, not even at first", BS.Card.IsUp() and not seen, seen)
    Mock.Play(14)
    -- and by day again
    Mock.Clock(12, 0)
    Mock.Play(30)
    Mock.Travel("Winterspring")
    Mock.Play(0.4, 30)
    ok("the sun is there from the start", Sun(BiomeSynergyCard) ~= nil)
    -- the first card of a session opens on the place it's for
    BS = Mock.Boot({ atLogin = true }, function() Mock.zone = "Tanaris" end)
    local first
    for _ = 1, 120 do
        Mock.Frame(1 / 30)
        if BS.Card.IsUp() then
            first = first or table.concat(texts(BiomeSynergyCard), " ")
            break
        end
    end
    ok("a card at login", first ~= nil)
    quiet(BS)
end)

case("day again before the sun is down", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    local scene = BS.Scene.New(UIParent, { width = 800, height = 120, mask = "Pane" })
    scene.canvas:SetPoint("CENTER")
    local land = { desert = true }
    local function steps(seconds)
        local jump, was = 0, Sun(scene.canvas)
        for _ = 1, seconds * 60 do
            scene:Step(1 / 60)
            local y = Sun(scene.canvas)
            if y and was then jump = math.max(jump, math.abs(y - was)) end
            was = y
        end
        return jump
    end
    scene:SetLook(land, false, 0, true, 1)
    steps(1)
    scene:SetLook(land, true, 0, false, 1)
    steps(1.2)
    scene:SetLook(land, false, 0, false, 0)
    local jump = steps(4)
    ok("the sun turns round where it is", jump < 3, jump)
    quiet(BS)
end)

case("your gear on the world map", function()
    local BS = Mock.Boot(nil, function()
        Mock.zone = "Tanaris"
        Mock.items[278611], Mock.items[278915], Mock.items[278656] = { "Icefang Pendant", 4 }, { "Craghide Bracers", 2 }, { "Frostweave Loop", 3 }
        Mock.gear = { [2] = 278611, [9] = 278915 } -- (snow, mountains)
        Mock.bags = { [0] = { 278656 } } -- (snow)
    end)
    Mock.Play(14)
    -- the biomes' line and the gear's
    local function lines()
        for _, child in ipairs(Mock.label.children or {}) do
            local found = {}
            for _, region in ipairs(child.regions or {}) do
                if region.kind == "FontString" then found[#found + 1] = region end
            end
            if #found > 0 then return found[1], found[2] end
        end
    end
    local function point(zone, map)
        Mock.under_cursor, Mock.pin, Mock.under_words = zone, nil, nil
        Mock.OpenMap(map or 1415)
        Mock.Play(0.3)
        return lines()
    end
    local words, gear = point("Winterspring |cff40ff40(53-60)|r")
    ok("what's worn", gear.shown and gear.text:find("Icefang Pendant", 1, true) and gear.text:find("Craghide Bracers", 1, true), gear.text)
    ok("and what's in the bags", gear.text:find("Frostweave Loop", 1, true) and gear.text:find("in your bags", 1, true), gear.text)
    ok("under the biomes", select(2, gear:GetPoint()) == words)
    local room = WorldMapFrame:GetWidth()
    ok("inside the map", gear:GetStringWidth() * Mock.Scale(gear) <= room * 0.9, gear:GetStringWidth() * Mock.Scale(gear))
    words, gear = point("Alterac Mountains")
    ok("only what wakes there", gear.shown and gear.text:find("Craghide Bracers", 1, true), gear.text)
    words, gear = point("Duskwood")
    ok("nothing wakes there: no line", words.shown and not gear.shown, gear.text)
    words, gear = point("Nowhere at All")
    ok("a place without biomes", not words.shown and not gear.shown)
    -- a whole set: as many names as fit, and how many more
    for slot, item in pairs({ [1] = 278656, [3] = 278611, [5] = 278915, [7] = 278611, [8] = 278656 }) do Mock.gear[slot] = item end
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED")
    Mock.Play(3)
    words, gear = point("Winterspring")
    ok("more are counted", gear.text:find("+%d") ~= nil, gear.text)
    ok("and still inside", gear:GetStringWidth() * Mock.Scale(gear) <= room * 0.9, gear:GetStringWidth() * Mock.Scale(gear))
    BiomeSynergyDB.mapGear = false
    BS.MapText.Apply()
    words, gear = point("Winterspring")
    ok("turned off, the biomes stay", words.shown and not gear.shown)
    BiomeSynergyDB.mapGear, BiomeSynergyDB.bags = true, false
    BS.MapText.Apply()
    words, gear = point("Winterspring")
    ok("without the bags", gear.shown and not gear.text:find("in your bags", 1, true), gear.text)
    quiet(BS)
end)

case("gear changed while the world map was closed", function()
    local BS = Mock.Boot(nil, function()
        Mock.zone = "Tanaris"
        Mock.items[278611], Mock.items[278915] = { "Icefang Pendant", 4 }, { "Craghide Bracers", 2 }
        Mock.gear = { [2] = 278611 }
    end)
    Mock.Play(14)
    Mock.under_cursor = "Winterspring"
    Mock.OpenMap(1415)
    Mock.Play(0.3)
    ok("the pendant", says(Mock.label, "Icefang Pendant"))
    WorldMapFrame:Hide()
    Mock.gear = { [9] = 278915 }
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 2)
    Mock.Play(3)
    Mock.OpenMap(1415) -- (the pointer where it was)
    Mock.Play(0.3)
    ok("what's worn now", says(Mock.label, "Craghide Bracers") and not says(Mock.label, "Icefang Pendant"))
    -- and with the map open, the pointer still
    Mock.gear = { [2] = 278611 }
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 2)
    Mock.Play(3)
    ok("changed with the map open", says(Mock.label, "Icefang Pendant") and not says(Mock.label, "Craghide Bracers"))
    quiet(BS)
end)

case("EllesmereUI's fishing line on the world map", function()
    -- its line of levels has its place from the start, the fishing one only as it first says something
    local levels, fish
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.under_cursor = nil
    Mock.OpenMap(1415, function(label)
        local holder = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer)
        holder:SetAllPoints()
        levels, fish = holder:CreateFontString(nil, "OVERLAY"), holder:CreateFontString(nil, "OVERLAY")
        levels:SetFontObject(SubZoneTextFont)
        fish:SetFontObject(SubZoneTextFont)
        levels:SetPoint("TOP", label.Name, "BOTTOM", 0, -6)
        levels:Hide()
        fish:Hide()
        hooksecurefunc(label.Name, "SetText", function(_, name)
            levels:SetShown(name == "Winterspring")
            fish:SetShown(name == "Winterspring")
            levels:SetText("(55-60)")
            fish:SetText("Fishing 330")
            fish:ClearAllPoints()
            fish:SetPoint("TOP", levels, "BOTTOM", 0, -2)
        end)
    end)
    Mock.Play(1, 30)
    Mock.under_cursor = "Winterspring"
    Mock.Play(0.5, 30)
    local ours
    for _, child in ipairs(Mock.label.children) do
        for _, region in ipairs(child.regions or {}) do
            if region:IsVisible() and region.text:find("Snowy", 1, true) then ours = region end
        end
    end
    local _, _, _, top = Mock.Rect(ours)
    local _, foot = Mock.Rect(fish)
    ok("ours under it, the first time the map is opened", top <= foot, top - foot)
    Mock.under_cursor = nil
    quiet(BS)
end)

case("whose land it is", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    local function there(zone, kind, faction)
        Mock.pvp, Mock.faction = kind, faction
        Mock.Travel(zone)
        Mock.Play(4)
        local land = BiomeSynergyCard.land
        local words = land.used and land.alpha > 0.9 and land.text or ""
        Mock.Play(12)
        return words
    end
    local words = there("Winterspring", "contested")
    ok("contested, without the game's brackets", words == "CONTESTED TERRITORY", words)
    words = there("Mulgore", "hostile", "Horde")
    ok("a side's", words == "HORDE TERRITORY", words)
    words = there("Stormwind City", "sanctuary")
    ok("a sanctuary", words == "SANCTUARY", words)
    ok("a side without a name", there("Winterspring", "friendly", "") == "")
    ok("nobody's word", there("Mulgore", "none") == "")
    ok("a secret", there("Winterspring", Mock.SECRET) == "")
    -- (a side we have no words for: the game's own line, without its brackets, narrow or wide)
    words = there("Mulgore", "friendly", "Steamwheedle")
    ok("another side", words == "STEAMWHEEDLE TERRITORY", words)
    FACTION_CONTROLLED_TERRITORY = "\239\188\136%s\233\162\134\229\156\176\239\188\137"
    words = there("Winterspring", "friendly", "Steamwheedle")
    ok("in wide brackets", words == "STEAMWHEEDLE\233\162\134\229\156\176", words)
    FACTION_CONTROLLED_TERRITORY = nil
    ok("a client without the words", there("Mulgore", "friendly", "Steamwheedle") == "")
    ok("ours don't need them", there("Winterspring", "friendly", "Horde") == "HORDE TERRITORY")
    BiomeSynergyDB.time = "always"
    Mock.Clock(21, 0)
    Mock.Play(4)
    ok("night has no owner", BS.Card.IsUp() and says(BiomeSynergyCard, "Nightfall") and not BiomeSynergyCard.land.used)
    Mock.Play(12)
    BiomeSynergyDB.territory = false
    ok("turned off", there("Mulgore", "contested") == "")
    quiet(BS)
end)

-- --- scenic flights --------------------------------------------------------------------------------

local function Bars()
    for _, frame in ipairs(Mock.frames) do
        if frame.edges then return frame:IsVisible() end
    end
    return false
end

local function Alpha()
    return math.floor(UIParent:GetAlpha() * 100 + 0.5) / 100
end

-- In the air over Tanaris, and still for long enough that the interface has faded.
local function Aloft(settings)
    settings = settings or {}
    settings.flights = true
    local BS = Mock.Boot(settings, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.taxi = true
    Mock.Play(9, 30)
    return BS
end

case("a scenic flight", function()
    local BS = Mock.Boot({ flights = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    ok("nothing on the ground", Alpha() == 1 and not Bars())
    Mock.taxi = true
    Mock.Play(3, 30)
    ok("nothing at first", Alpha() == 1 and not Bars(), Alpha())
    Mock.Play(2.4, 30)
    ok("it comes softly, the bars with it", Alpha() < 1 and Alpha() > 0.25 and Bars(), Alpha())
    Mock.Play(3.6, 30)
    ok("the interface fades", Alpha() == 0.25 and Bars(), Alpha())
    -- before the interface, not behind it; and the card before them
    for _, frame in ipairs(Mock.frames) do
        if frame.edges then
            ok("the bars stand before the interface", frame.strata == "FULLSCREEN" and frame.ignoreAlpha == true, frame.strata)
            -- (2.39 to 1: on this screen 98 points above and below)
            local tall = frame.edges[1].solid:GetHeight() + frame.edges[1].melt:GetHeight()
            ok("as high as a wide film's", tall > 90 and tall < 104, tall)
        end
    end
    -- the lands on the way have their cards, and they stay bright
    Mock.Travel("Winterspring")
    Mock.Play(4, 30)
    ok("a card over it", BS.Card.IsUp() and BiomeSynergyCard.ignoreAlpha == true and says(BiomeSynergyCard, "Winterspring"))
    ok("and before the bars", BiomeSynergyCard:GetFrameStrata() == "FULLSCREEN_DIALOG", BiomeSynergyCard:GetFrameStrata())
    Mock.Play(14, 30)
    ok("still the flight after it", Alpha() == 0.25 and Bars() and not BS.Card.IsUp(), Alpha())
    -- down: all of it back
    Mock.taxi = false
    Mock.Play(3, 30)
    ok("landed: the interface is back", Alpha() == 1 and not Bars(), Alpha())
    Mock.Travel("Tanaris")
    Mock.Play(3, 30)
    ok("a card on the ground, under the windows", BS.Card.IsUp() and BiomeSynergyCard:GetFrameStrata() == "LOW", BiomeSynergyCard:GetFrameStrata())
    Mock.Play(14, 30)
    for _, frame in ipairs(Mock.frames) do
        ok("nothing runs on", not (frame.scripts.OnUpdate and frame:IsVisible()) or frame:GetParent() == BiomeSynergyMinimapButton
            or frame == BiomeSynergyMinimapButton or frame.scripts.OnUpdate == nil or frame.parent.parent == BiomeSynergyMinimapButton, frame.kind)
        ok("nobody listens to the keys", not (frame.keyboard and frame:IsVisible()))
    end
    quiet(BS)
end)

case("a flight, and you do something", function()
    local BS = Aloft()
    ok("faded", Alpha() == 0.25, Alpha())
    -- a mouse that only trembles on the desk
    for step = 1, 60 do
        Mock.cursor = { 300 + step % 3, 300 }
        Mock.Play(0.1, 30)
        if Alpha() ~= 0.25 then break end
    end
    ok("trembling is no move", Alpha() == 0.25, Alpha())
    -- the mouse
    Mock.cursor = { 340, 310 }
    Mock.Play(0.35, 30)
    ok("the mouse moved: back at once", Alpha() == 1, Alpha())
    Mock.Play(0.6, 30)
    ok("and the bars glide out: they'd stand before it", not Bars())
    Mock.Play(2.4, 30)
    ok("for a while", Alpha() == 1, Alpha())
    Mock.Play(4, 30)
    ok("then it fades again", Alpha() == 0.25, Alpha())
    -- the mouse left on the interface: as anywhere, unless there's a tooltip to read
    Mock.hover = Minimap
    Mock.cursor = { 900, 500 }
    Mock.Play(8, 30)
    ok("resting on the interface", Alpha() == 0.25, Alpha())
    GameTooltip:Show()
    Mock.cursor = { 960, 500 }
    Mock.Play(14, 30)
    ok("reading", Alpha() == 1, Alpha())
    Mock.Play(12, 30)
    ok("not for ever", Alpha() == 0.25, Alpha())
    GameTooltip:Hide()
    Mock.hover = WorldFrame
    -- a key
    Mock.Key("B")
    Mock.Play(0.35, 30)
    ok("a key: back at once", Alpha() == 1, Alpha())
    Mock.Play(8, 30)
    ok("and away", Alpha() == 0.25, Alpha())
    -- typing
    Mock.focus = ChatFrame1EditBox
    Mock.Play(0.7, 30)
    ok("typing: back at once", Alpha() == 1, Alpha())
    for letter = 1, 10 do
        ChatFrame1EditBox.text = ("x"):rep(letter)
        Mock.Play(5, 20)
    end
    ok("for as long as you type", Alpha() == 1, Alpha())
    Mock.Play(40, 20)
    ok("a box left open is nobody typing", Alpha() == 0.25, Alpha())
    ChatFrame1EditBox.text = "and on"
    Mock.Play(0.7, 30)
    ok("typing on: back", Alpha() == 1, Alpha())
    Mock.focus = nil
    Mock.Play(8, 30)
    ok("then away", Alpha() == 0.25, Alpha())
    -- a window open, whatever opened it
    for _, window in ipairs({ { "a window of the game's", function(on) CharacterFrame:SetShown(on) end }, { "a bag", function(on) ContainerFrameCombinedBags:SetShown(on) end },
        { "the settings", function(on) SettingsPanel:SetShown(on) end }, { "the game's menu", function(on) GameMenuFrame:SetShown(on) end } }) do
        window[2](true)
        Mock.Play(0.6, 30)
        ok(window[1] .. ": back at once", Alpha() == 1, Alpha())
        Mock.Play(14, 20)
        ok(window[1] .. ": a good while", Alpha() == 1, Alpha())
        Mock.Play(14, 20)
        ok(window[1] .. ": not for ever", Alpha() == 0.25, Alpha())
        Mock.cursor = { math.random(1300), math.random(700) }
        Mock.Play(0.6, 20)
        ok(window[1] .. ": back with the first move", Alpha() == 1, Alpha())
        window[2](false)
        Mock.Play(8, 30)
        ok(window[1] .. ": then away", Alpha() == 0.25, Alpha())
    end
    -- a window held with the mouse, however long and still
    Mock.hover = CharacterFrame
    Mock.Play(0.2, 30)
    Mock.buttons.LeftButton = true
    Mock.Play(0.35, 30)
    ok("something held: back at once", Alpha() == 1, Alpha())
    Mock.hover = WorldFrame
    Mock.Play(12, 30)
    ok("as long as it's held", Alpha() == 1, Alpha())
    Mock.buttons.LeftButton = nil
    Mock.Play(8, 30)
    ok("let go of", Alpha() == 0.25, Alpha())
    quiet(BS)
end)

case("a flight, and the game asks something of you", function()
    local BS = Aloft()
    for _, ask in ipairs({ { "an invite", function(on) Mock.dialog = on end }, { "a ready check", function(on) ReadyCheckFrame:SetShown(on) end },
        { "a roll for loot", function(on) GroupLootFrame1:SetShown(on) end }, { "a group's invite", function(on) LFGListInviteDialog:SetShown(on) end } }) do
        ask[2](true)
        Mock.Play(0.6, 30)
        ok(ask[1] .. ": the interface is back", Alpha() == 1, Alpha())
        Mock.Play(60, 10)
        ok(ask[1] .. ": time to answer", Alpha() == 1, Alpha())
        ask[2](false)
        Mock.Play(8, 30)
        ok(ask[1] .. ": then away", Alpha() == 0.25, Alpha())
    end
    quiet(BS)
    -- over a card, with the interface fading for it
    BS = Mock.Boot({ cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.Travel("Winterspring")
    Mock.Play(3, 30)
    ok("faded for the card", Alpha() == 0.25, Alpha())
    Mock.dialog = true
    Mock.Play(0.6, 30)
    ok("an invite over a card", Alpha() == 1, Alpha())
    quiet(BS)
end)

case("a flight, and answers kept secret", function()
    local BS = Aloft()
    -- (the client may keep to itself whether a frame shows)
    local shown = CharacterFrame.IsShown
    CharacterFrame.IsShown = function() return Mock.SECRET end
    Mock.dialog, Mock.bagOpen = Mock.SECRET, Mock.SECRET
    Mock.Play(8, 30)
    ok("it goes on", Alpha() == 0.25 and Bars(), Alpha())
    CharacterFrame.IsShown = shown
    -- a bag addon whose answer is an error
    IsAnyBagOpen = function() error("not my bags") end
    Mock.Play(4, 30)
    ok("and on", Alpha() == 0.25 and Bars(), Alpha())
    Mock.taxi = Mock.SECRET
    Mock.Play(3, 30)
    ok("nobody knows whether you fly: whole", Alpha() == 1, Alpha())
    quiet(BS)
end)

case("a flight through other things", function()
    -- the interface hidden (Alt+Z, a film of the game's), and you land meanwhile
    local BS = Aloft()
    UIParent:Hide()
    Mock.Play(3, 30)
    Mock.taxi = false
    Mock.Play(10, 30)
    UIParent:Show()
    Mock.Play(3, 30)
    ok("landed unseen: all of it is back", Alpha() == 1 and not Bars(), Alpha())
    quiet(BS)
    -- hidden and shown again in the air
    Mock.taxi = true
    Mock.Play(10, 30)
    Mock.AltZ()
    Mock.Play(5, 30)
    Mock.AltZ()
    Mock.Play(9, 30)
    ok("back from it, still flying", Alpha() == 0.25 and Bars(), Alpha())
    -- a loading screen in the air, and one that ends the flight
    Mock.Fire("LOADING_SCREEN_ENABLED")
    Mock.Play(4)
    Mock.Fire("LOADING_SCREEN_DISABLED")
    Mock.Play(9, 30)
    ok("through a loading screen", Alpha() == 0.25 and Bars(), Alpha())
    Mock.Fire("LOADING_SCREEN_ENABLED")
    Mock.taxi = false
    Mock.Play(4)
    Mock.Fire("LOADING_SCREEN_DISABLED")
    Mock.Play(3, 30)
    ok("down behind one", Alpha() == 1 and not Bars(), Alpha())
    quiet(BS)
    -- /reload in the air
    BS = Mock.Boot({ flights = true }, function() Mock.zone = "Tanaris"; Mock.taxi = true end)
    Mock.taxi = true
    Mock.Play(14, 30)
    ok("after a /reload it begins anew", Alpha() == 0.25 and Bars(), Alpha())
    Mock.taxi = false
    Mock.Play(3, 30)
    ok("and ends as ever", Alpha() == 1 and not Bars(), Alpha())
    -- from flight to flight without touching the ground for long
    for _ = 1, 6 do
        Mock.taxi = true
        Mock.Play(0.7, 30)
        Mock.taxi = false
        Mock.Play(0.7, 30)
    end
    Mock.Play(3, 30)
    ok("hop after hop", Alpha() == 1 and not Bars(), Alpha())
    quiet(BS)
end)

case("a whole wardrobe of such gear", function()
    local snow, all = {}, {}
    for _, size in ipairs({ 0, 5 }) do
        local BS = Mock.Boot({ fontSize = size }, function()
            Mock.zone = "Tanaris"
            Mock.gear, Mock.bags = {}, { [0] = {}, [1] = {} }
            wipe(snow)
            wipe(all)
        end)
        for id, data in pairs(BS.ITEMS) do
            if type(id) == "number" and data.when then
                all[#all + 1] = id
                if data.when:find("snow", 1, true) then snow[#snow + 1] = id end
            end
        end
        table.sort(all)
        table.sort(snow)
        for slot = 1, 19 do Mock.gear[slot] = all[slot] end
        for index = 1, 30 do Mock.bags[index % 2][math.ceil(index / 2)] = all[19 + index] end
        Mock.Fire("PLAYER_EQUIPMENT_CHANGED")
        Mock.Fire("BAG_UPDATE_DELAYED")
        Mock.Play(4)
        Mock.Travel("Winterspring")
        Mock.Play(4)
        Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
        Mock.Play(0.5)
        ok("the popup stays on the screen, letters " .. size, BiomeSynergyMinimapPopup:GetHeight() < 768 * 0.95, BiomeSynergyMinimapPopup:GetHeight())
        local crowded = Mock.Crowded(BiomeSynergyMinimapPopup)
        ok("and in order", #crowded == 0, table.concat(crowded, "; "))
        ok("what's awake comes first", says(BiomeSynergyMinimapPopup, "AWAKE HERE"))
        ok("the rest is counted", says(BiomeSynergyMinimapPopup, "+"))
        Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
        Mock.under_cursor = "Winterspring"
        Mock.OpenMap(1415)
        Mock.Play(0.5)
        quiet(BS)
    end
end)

case("a flight, and another addon at the interface", function()
    -- its own level before the flight comes back after it
    local BS = Mock.Boot({ flights = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    UIParent:SetAlpha(0.8)
    Mock.taxi = true
    Mock.Play(9, 30)
    ok("faded from there", Alpha() == 0.2, Alpha())
    Mock.taxi = false
    Mock.Play(3, 30)
    ok("and back to there", Alpha() == 0.8, Alpha())
    -- it takes the interface over in the air: it's its own from then on
    UIParent:SetAlpha(1)
    Mock.taxi = true
    Mock.Play(9, 30)
    UIParent:SetAlpha(0)
    Mock.Play(2, 30)
    Mock.taxi = false
    Mock.Play(4, 30)
    ok("taken over: left alone", Alpha() == 0, Alpha())
    UIParent:SetAlpha(1)
    Mock.Play(2, 30)
    ok("and given back by it", Alpha() == 1 and not Bars(), Alpha())
    quiet(BS)
end)

case("running into a new land", function()
    -- the two options as 1.0 and 1.1.0 saved them: the cinema is a flight's now, and on the ground a choice to make anew
    local BS = Mock.Boot({ cinema = true, hideUI = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.Travel("Winterspring")
    local least, bars = 1, false
    for step = 1, 300 do
        -- (running: the camera turned now and then, the pointer over the interface and away again)
        Mock.buttons.RightButton = step % 60 < 25 or nil
        Mock.hover = step % 40 < 18 and Minimap or WorldFrame
        Mock.cursor = { 300 + step % 97 * 7, 300 }
        Mock.Frame(1 / 30)
        least, bars = math.min(least, Alpha()), bars or Bars()
    end
    ok("nothing fades, no bars", least == 1 and not bars, least)
    Mock.buttons, Mock.hover = {}, WorldFrame
    Mock.taxi = true
    Mock.Play(12, 30)
    ok("a flight has them", Alpha() == 0.25 and Bars(), Alpha())
    quiet(BS)
end)

case("the cinema on the ground, chosen", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    -- how often the interface comes back and goes again while one card shows
    local function turns(act)
        Mock.Travel(Mock.zone == "Tanaris" and "Winterspring" or "Tanaris")
        local last, way, count = 1, -1, 0
        for step = 1, 420 do
            act(step)
            Mock.Frame(1 / 30)
            local now = UIParent:GetAlpha()
            local going = now > last + 0.001 and 1 or now < last - 0.001 and -1 or 0
            if going ~= 0 and going ~= way then count, way = count + 1, going end
            last = now
        end
        Mock.buttons, Mock.hover, Mock.focus = {}, WorldFrame, nil
        CharacterFrame:Hide()
        Mock.Play(3, 30)
        return count
    end
    ok("left alone: away once, and back once", turns(function() end) == 1)
    local count = turns(function(step) Mock.hover = step > 60 and step % 40 < 18 and Minimap or WorldFrame end)
    ok("the pointer comes and goes: it's back once, for good", count == 1, count)
    count = turns(function(step) if step == 90 then Mock.focus = ChatFrame1EditBox elseif step == 150 then Mock.focus = nil end end)
    ok("typed something: the same", count == 1, count)
    count = turns(function(step) Mock.buttons.RightButton = step % 30 < 15 or nil end)
    ok("turning the camera is nothing", count == 1, count)
    ok("whole in the end", Alpha() == 1 and not Bars(), Alpha())
    quiet(BS)
end)

case("in and out of the city, with the cinema on the ground", function()
    for _, both in ipairs({ true, false }) do
        local how = both and "bars and fading" or "bars alone"
        local BS = Mock.Boot({ cardBars = true, cardFade = both }, function() Mock.zone = "Tanaris" end)
        Mock.Play(14)
        local last, jump = 1, 0
        local function watch(seconds)
            for _ = 1, seconds * 60 do
                Mock.Frame(1 / 60)
                jump, last = math.max(jump, math.abs(UIParent:GetAlpha() - last)), UIParent:GetAlpha()
            end
        end
        -- the pointer lies on the interface, where it has lain all along: nobody asks for it
        Mock.hover = Minimap
        for trip = 1, 4 do
            Mock.Travel(trip % 2 == 1 and "Stormwind City" or "Tanaris")
            watch(3)
            ok(how .. ", trip " .. trip .. ": the bars are there", Bars(), Alpha())
            ok(how .. ", trip " .. trip .. ": the interface as chosen", Alpha() == (both and 0.25 or 1), Alpha())
            -- the pointer passes over the interface, and stays on it: the film goes on
            Mock.hover, Mock.cursor = WorldFrame, { 200 + trip * 40, 300 }
            watch(0.3)
            Mock.hover, Mock.cursor = Minimap, { 900 + trip * 20, 500 }
            watch(1)
            ok(how .. ", trip " .. trip .. ": a pointer passing is nothing", Bars() and Alpha() == (both and 0.25 or 1), Alpha())
            -- a click on it: back, and the bars glide out. Then the player turns round, this card still up
            if both then
                Mock.buttons.LeftButton = true
                watch(0.35)
                ok(how .. ", trip " .. trip .. ": a click, and it's back", Alpha() > 0.95, Alpha())
                ok(how .. ", trip " .. trip .. ": the bars still on their way out", Bars())
                Mock.buttons.LeftButton = nil
                watch(0.8)
                ok(how .. ", trip " .. trip .. ": and gone, for this card", Alpha() == 1 and not Bars(), Alpha())
            end
        end
        watch(14)
        ok(how .. ": nothing jumps", jump < 0.12, jump)
        ok(how .. ": whole in the end", Alpha() == 1 and not Bars(), Alpha())
        quiet(BS)
    end
end)

case("down with a card up, and the cinema on the ground too", function()
    -- you're at the mouse as you land: the card's own cinema doesn't begin behind the flight's
    local BS = Aloft({ cardBars = true, cardFade = true })
    Mock.Travel("Winterspring")
    Mock.Play(2, 30)
    Mock.cursor = { 640, 210 }
    Mock.Play(0.6, 30)
    ok("back, in the air", Alpha() == 1, Alpha())
    Mock.taxi = false
    local least = 1
    for step = 1, 200 do
        if step % 8 == 0 then Mock.cursor = { 640 + step, 210 } end
        Mock.Frame(1 / 30)
        least = math.min(least, Alpha())
    end
    ok("and it stays back on the ground", least == 1, least)
    Mock.Play(12, 30)
    -- the next land has its cinema as ever
    Mock.Travel("Tanaris")
    Mock.Play(3, 30)
    ok("the next card's cinema", Alpha() == 0.25 and Bars(), Alpha())
    quiet(BS)
    -- nobody at the mouse: it ends as you land, once, and the card stays
    BS = Aloft({ cardBars = true, cardFade = true })
    Mock.Travel("Winterspring")
    Mock.Play(2, 30)
    Mock.taxi = false
    local last, falls = Alpha(), 0
    for _ = 1, 120 do
        Mock.Frame(1 / 30)
        falls, last = falls + (Alpha() < last - 0.001 and 1 or 0), Alpha()
    end
    ok("landed: the interface is back, the card there still", Alpha() == 1 and not Bars() and BS.Card.IsUp(), Alpha())
    ok("and it doesn't fade again", falls == 0, falls)
    quiet(BS)
end)

case("a card in the air has no cinema of its own", function()
    for _, settings in ipairs({ { cardBars = true, cardFade = true }, { cardBars = true }, { cardFade = true } }) do
        local what = (settings.cardBars and "bars " or "") .. (settings.cardFade and "fading" or "")
        -- just off the ground, over the border
        local BS = Mock.Boot(settings, function() Mock.zone = "Tanaris" end)
        Mock.Play(14)
        Mock.taxi = true
        Mock.Play(1, 30)
        Mock.Travel("Winterspring")
        local bars, least = false, 1
        for _ = 1, 80 do
            Mock.Frame(1 / 30)
            bars, least = bars or Bars(), math.min(least, Alpha())
        end
        ok(what .. ": nothing before the flight's own begins", BS.Card.IsUp() and not bars and least == 1, least)
        Mock.Play(6, 30)
        ok(what .. ": then that", Alpha() == 0.25 and Bars(), Alpha())
        -- ended by Escape: for this flight, whatever lands come
        Mock.Key("ESCAPE")
        Mock.Play(3, 30)
        Mock.Travel("Tanaris")
        bars, least = false, 1
        for _ = 1, 200 do
            Mock.Frame(1 / 30)
            bars, least = bars or Bars(), math.min(least, Alpha())
        end
        ok(what .. ": over is over", BS.Card.IsUp() and not bars and least == 1, least)
        -- back on the ground the next land has its cinema
        Mock.taxi = false
        Mock.Play(12, 30)
        Mock.Travel("Winterspring")
        Mock.Play(3, 30)
        ok(what .. ": on the ground again", (Alpha() == 0.25) == (settings.cardFade == true) and Bars() == (settings.cardBars == true), Alpha())
        quiet(BS)
    end
    -- without scenic flights a land from the air is a land like any other
    local BS = Mock.Boot({ flights = false, cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.taxi = true
    Mock.Play(6, 30)
    Mock.Travel("Winterspring")
    Mock.Play(3, 30)
    ok("no scenic flights: as on foot", Alpha() == 0.25 and Bars(), Alpha())
    quiet(BS)
end)


case("the cinema on the ground, and what you did before", function()
    -- the pointer lay on the interface as the last card went; now you run into the next land, both buttons held in the world
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.hover = Minimap
    Mock.Travel("Winterspring")
    Mock.Play(14, 30)
    Mock.hover = WorldFrame
    Mock.Play(3, 30)
    Mock.buttons.LeftButton, Mock.buttons.RightButton, Mock.mouselook = true, true, true
    Mock.Play(1, 30)
    Mock.Travel("Tanaris")
    Mock.Play(3, 30)
    ok("running with both buttons: it plays", Alpha() == 0.25 and Bars(), Alpha())
    Mock.buttons, Mock.mouselook = {}, false
    Mock.Play(14, 30)
    -- the pointer parked on something since long ago, its tooltip up
    Mock.hover, Mock.cursor = Minimap, { 900, 500 }
    GameTooltip:Show()
    Mock.Play(20, 10)
    Mock.Travel("Winterspring")
    Mock.Play(4, 30)
    ok("a tooltip that was there before: it plays", Alpha() == 0.25 and Bars(), Alpha())
    GameTooltip:Hide()
    Mock.hover = WorldFrame
    Mock.Play(14, 30)
    -- a window opened with its key: it's to be seen
    for _, open in ipairs({ function() CharacterFrame:Show() end, function() ContainerFrameCombinedBags:Show() end, function() Mock.OpenMap(1452) end }) do
        Mock.Travel(Mock.zone == "Tanaris" and "Winterspring" or "Tanaris")
        Mock.Play(3, 30)
        ok("it plays", Alpha() == 0.25, Alpha())
        open()
        Mock.Play(1, 30)
        ok("a window opened: the interface is back", Alpha() == 1, Alpha())
        -- open since before the next card: no sign of you
        Mock.Play(14, 30)
        Mock.Travel(Mock.zone == "Tanaris" and "Winterspring" or "Tanaris")
        Mock.Play(3, 30)
        ok("open since before: it plays", Alpha() == 0.25, Alpha())
        CharacterFrame:Hide()
        ContainerFrameCombinedBags:Hide()
        if WorldMapFrame then WorldMapFrame:Hide() end
        Mock.Play(14, 30)
    end
    quiet(BS)
end)

case("a flight, and the pointer on what lets a press through", function()
    -- (an aura's icon, a reminder: the pointer is on it, the camera turns all the same)
    local BS = Aloft()
    Mock.hover = Minimap
    Mock.Play(6, 30)
    local most = 0
    for _, held in ipairs({ true, false }) do
        Mock.buttons.RightButton, Mock.mouselook = held or nil, held
        for _ = 1, 90 do
            Mock.Frame(1 / 30)
            most = math.max(most, Alpha())
        end
    end
    ok("the camera turned: nothing changes", most <= 0.26, most)
    -- our own popup is something to read
    Mock.hover, Mock.cursor = BiomeSynergyMinimapButton, { 1200, 600 }
    Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
    Mock.Play(12, 30)
    ok("time to read our popup", Alpha() == 1, Alpha())
    Mock.Play(14, 30)
    ok("not for ever", Alpha() == 0.25, Alpha())
    quiet(BS)
end)

case("the button put away in EllesmereUI's group", function()
    -- its minimap hides the buttons it gathers, and keeps one that's shown again out of sight (EUI_Minimap_Buttons.lua)
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    local button = BiomeSynergyMinimapButton
    local function seen() return button:IsVisible() and button:GetAlpha() > 0 end
    button:Hide()
    button:SetAlpha(0)
    hooksecurefunc(button, "Show", function(self) self:SetAlpha(0) end)
    BS.ApplySettings()
    ok("a setting changed: it stays away", not seen())
    BS.ResetSettings()
    ok("nor does a reset bring it out", not seen())
    -- its flyout opened: it's shown there, and ours to fade again
    button:Show()
    button:SetAlpha(1)
    BiomeSynergyDB.showMinimap = false
    BS.ApplySettings()
    ok("turned off", not button:IsShown())
    BiomeSynergyDB.showMinimap = true
    BS.ApplySettings()
    ok("and on", button:IsShown())
    quiet(BS)
end)

case("a flight, and EllesmereUI's own list of rolls", function()
    -- (it keeps the game's frames from ever coming, and shows this one while there's a roll)
    local BS = Aloft()
    CreateFrame("Frame", "EllesmereUILootRolls", UIParent):Hide()
    Mock.Play(1, 30)
    ok("no roll: it goes on", Alpha() == 0.25, Alpha())
    EllesmereUILootRolls:Show()
    Mock.Play(0.6, 30)
    ok("a roll: the interface is back", Alpha() == 1, Alpha())
    EllesmereUILootRolls:Hide()
    Mock.Play(8, 30)
    ok("then away", Alpha() == 0.25, Alpha())
    quiet(BS)
end)

case("a flight that any input ends", function()
    local function ends(what, act)
        local BS = Aloft({ flightEnds = true })
        ok(what .. ": faded before", Alpha() == 0.25 and Bars(), Alpha())
        act()
        Mock.Play(1.6, 30)
        ok(what .. ": it's over", Alpha() == 1 and not Bars(), Alpha())
        Mock.buttons, Mock.mouselook, Mock.focus = {}, false, nil
        Mock.Play(12, 30)
        ok(what .. ": for this flight", Alpha() == 1 and not Bars(), Alpha())
        Mock.taxi = false
        Mock.Play(3, 30)
        Mock.taxi = true
        Mock.Play(9, 30)
        ok(what .. ": the next one has it again", Alpha() == 0.25 and Bars(), Alpha())
        quiet(BS)
    end
    ends("the mouse", function() Mock.cursor = { 777, 111 } end)
    ends("the camera, turned", function() Mock.mouselook, Mock.buttons.RightButton = true, true end)
    ends("the camera, with the left button", function() Mock.buttons.LeftButton = true end)
    ends("the camera, zoomed", function() CameraZoomOut(1) end)
    ends("the camera, with a stick", function() ok("the stick does its own work", Mock.Stick("Right", 0.8, 0) == false) end)
    ends("a key", function() Mock.Key("W") end)
    ends("a gamepad's button", function() Mock.Pad("PAD1") end)
    ends("typing", function() Mock.focus = ChatFrame1EditBox end)
    ends("a window", function() CharacterFrame:Show() end)
    -- what the game does is no input of yours; nor is a stick at rest, or a trembling mouse
    local BS = Aloft({ flightEnds = true })
    Mock.dialog = true
    Mock.Play(1, 30)
    ok("an invite only brings it back", Alpha() == 1, Alpha())
    Mock.dialog = false
    Mock.Play(9, 30)
    ok("and the flight goes on", Alpha() == 0.25 and Bars(), Alpha())
    Mock.Stick("Right", 0.05, 0)
    Mock.cursor = { Mock.cursor[1] + 1, Mock.cursor[2] }
    Mock.Play(2, 30)
    ok("a breath on the stick is none", Alpha() == 0.25, Alpha())
    -- still settling in as the flight begins: that only puts it off
    Mock.taxi = false
    Mock.Play(4, 30)
    Mock.taxi = true
    for step = 1, 12 do
        Mock.cursor = { 100 + step * 20, 300 }
        Mock.Play(0.25, 30)
    end
    Mock.Play(9, 30)
    ok("before it has begun nothing ends it", Alpha() == 0.25 and Bars(), Alpha())
    quiet(BS)
    -- without the option the camera ends nothing
    BS = Aloft()
    CameraZoomIn(1)
    Mock.mouselook = true
    Mock.Play(2, 30)
    ok("the option off: the camera is free", Alpha() == 0.25 and Bars(), Alpha())
    quiet(BS)
end)

case("a flight with EllesmereUI", function()
    -- its bags put the game's own away inside a hidden frame. Opened once, those stay "open" for good
    local BS = Aloft()
    local away = CreateFrame("Frame", nil, UIParent)
    away:Hide()
    ContainerFrameCombinedBags:SetParent(away)
    ContainerFrameCombinedBags:Show()
    ok("the game says a bag is open", IsAnyBagOpen() == true)
    Mock.cursor = { 700, 200 }
    Mock.Play(0.6, 30)
    ok("a move: back", Alpha() == 1, Alpha())
    Mock.Play(7, 30)
    ok("and away some seconds later", Alpha() == 0.25, Alpha())
    quiet(BS)
    -- a window that was open before the flight, and stays: a meter, a console
    BS = Mock.Boot({ flights = true }, function() Mock.zone = "Tanaris" end)
    CreateFrame("Frame", "SomeConsole", UIParent)
    table.insert(UISpecialFrames, "SomeConsole")
    Mock.Play(14)
    Mock.taxi = true
    Mock.Play(9, 30)
    ok("open all along: no sign of you", Alpha() == 0.25, Alpha())
    ok("but Escape is its own", Mock.Key("ESCAPE") == false)
    SomeConsole:Hide()
    Mock.Play(9, 30)
    SomeConsole:Show()
    Mock.Play(0.8, 30)
    ok("closed and opened again: that's you", Alpha() == 1, Alpha())
    quiet(BS)
end)

case("a flight, the second reviewer's list", function()
    local BS = Aloft()
    -- a tab still shown inside a closed window is no open window (the kit's TokenFrame is one, all along)
    ok("a tab in a closed window", TokenFrame:IsShown() and not TokenFrame:IsVisible() and Alpha() == 0.25, Alpha())
    -- the game's own menus, and the gamepad's wheel
    for _, thing in ipairs({ { "a menu", function(on) Mock.menuOpen = on end }, { "the gamepad's wheel", function(on) GamepadRadial:SetShown(on) end },
        { "the gamepad's own mode", function(on) GamepadHudMode:SetShown(on) end },
        { "its bars' editor", function(on) GamepadActionBarEditFrame:SetShown(on) end },
        { "its roll for loot", function(on) GamepadGroupLootRollFrame:SetShown(on) end } }) do
        thing[2](true)
        Mock.Play(0.6, 30)
        ok(thing[1] .. ": the interface is back", Alpha() == 1, Alpha())
        ok(thing[1] .. ": Escape is its own", Mock.Key("ESCAPE") == false)
        Mock.Play(14, 20)
        ok(thing[1] .. ": a good while", Alpha() == 1, Alpha())
        thing[2](false)
        Mock.Play(8, 30)
        ok(thing[1] .. ": then away", Alpha() == 0.25, Alpha())
    end
    -- a button of the gamepad: heard, and passed on
    ok("a gamepad's button does its own work", Mock.Pad("PAD1") == false)
    Mock.Play(0.35, 30)
    ok("and the interface is back", Alpha() == 1, Alpha())
    Mock.Play(8, 30)
    ok("then away again", Alpha() == 0.25, Alpha())
    -- its stick turns the camera (the game says it's looking around): nothing changes
    Mock.mouselook = true
    for step = 1, 40 do
        Mock.cursor = { 500 + step * 5, 300 }
        Mock.Play(0.05, 30)
    end
    ok("the stick only looks around", Alpha() == 0.25, Alpha())
    Mock.mouselook = false
    Mock.Play(1, 30)
    -- a right-click on the interface, the pointer having rested there since long ago
    Mock.hover = Minimap
    Mock.Play(1, 30)
    Mock.buttons.RightButton = true
    Mock.Play(0.35, 30)
    ok("a right-click on it", Alpha() == 1, Alpha())
    Mock.buttons.RightButton, Mock.hover, Mock.cursor = nil, WorldFrame, { 500, 400 }
    Mock.Play(9, 30)
    ok("then away", Alpha() == 0.25, Alpha())
    -- the camera: the game lets go of the pointer in the very moment a button goes down
    for _, button in ipairs({ "RightButton", "LeftButton" }) do
        Mock.buttons[button], Mock.hover = true, UIParent
        local most = 0
        for _ = 1, 60 do
            Mock.Frame(1 / 30)
            most = math.max(most, Alpha())
        end
        Mock.buttons[button], Mock.hover = nil, WorldFrame
        for _ = 1, 30 do
            Mock.Frame(1 / 30)
            most = math.max(most, Alpha())
        end
        ok(button .. " on the world, the pointer let go of: no flash", most <= 0.26, most)
    end
    -- something that only listens to the keyboard is nothing typed
    Mock.focus = CharacterFrame
    Mock.Play(3, 30)
    ok("no box, no typing", Alpha() == 0.25, Alpha())
    Mock.focus = nil
    quiet(BS)
    -- never in a dungeon, a raid or a battleground, whatever carries you there
    Mock.Enter(409, "raid", "Molten Core")
    Mock.Play(4, 30)
    ok("carried into a raid: whole, no bars", Alpha() == 1 and not Bars(), Alpha())
    Mock.Fight()
    Mock.Play(3, 30)
    ok("nor over its fight", Alpha() == 1 and not Bars(), Alpha())
    quiet(BS)
    -- the addresses in About follow the smallest text size
    BS = Mock.Boot({ fontSize = -5 }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    BS.Settings.Toggle()
    Mock.Play(3)
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "EditBox" and frame:IsVisible() and frame ~= ChatFrame1EditBox then
            ok("small letters", frame.font.height <= 6, frame.font.height)
        end
    end
    quiet(BS)
end)

case("a flight, and you look around", function()
    local BS = Aloft()
    local most = 0
    local function watch(seconds)
        for _ = 1, seconds * 30 do
            Mock.Frame(1 / 30)
            most = math.max(most, Alpha())
        end
    end
    -- the camera turned with either button, the game losing the pointer meanwhile
    for _, button in ipairs({ "RightButton", "LeftButton" }) do
        Mock.buttons[button], Mock.mouselook = true, button == "RightButton"
        for step = 1, 40 do
            Mock.cursor = { 400 + step, 300 }
            watch(0.05)
        end
        Mock.buttons[button], Mock.mouselook = nil, false
        Mock.cursor = { 300, 300 }
        watch(2)
        ok(button .. ": the interface stays away", most <= 0.26, most)
    end
    quiet(BS)
end)

case("a flight, and Escape", function()
    local BS = Aloft()
    Mock.Escape()
    Mock.Play(2.5, 30)
    ok("it ends", Alpha() == 1 and not Bars(), Alpha())
    ok("and the menu stays shut", not GameMenuFrame:IsShown())
    Mock.Play(12, 30)
    ok("for this flight", Alpha() == 1 and not Bars(), Alpha())
    Mock.Escape()
    ok("the next Escape is the menu's", GameMenuFrame:IsShown())
    GameMenuFrame:Hide()
    Mock.taxi = false
    Mock.Play(5)
    Mock.taxi = true
    Mock.Play(10, 30)
    ok("the next flight has it again", Alpha() == 0.25 and Bars(), Alpha())
    -- with a question of the game's up it's the question's
    Mock.dialog = true
    Mock.Play(0.6, 30)
    ok("Escape goes to the question", Mock.Key("ESCAPE") == false)
    Mock.dialog = false
    Mock.Play(9, 30)
    ok("and the flight goes on after it", Alpha() == 0.25 and Bars(), Alpha())
    -- with a window open Escape is the window's
    CharacterFrame:Show()
    table.insert(UISpecialFrames, "CharacterFrame")
    Mock.Play(0.6, 30)
    Mock.Escape()
    ok("it closes the window", not CharacterFrame:IsShown())
    Mock.Play(9, 30)
    ok("and the flight goes on", Alpha() == 0.25 and Bars(), Alpha())
    quiet(BS)
end)

-- (what tests/kit/cinema_fuzz.py found: each of these the shortest story that broke a rule)
case("the card's layer after a flight", function()
    local BS = Aloft()
    local function layer() return BS.Card.IsUp() and BiomeSynergyCard:GetFrameStrata() end
    Mock.Key("C")
    CharacterFrame:Show()
    Mock.Play(1.5, 30)
    Mock.Travel("Winterspring")
    Mock.Play(1, 30)
    ok("the bars gone: under the window you opened", not Bars() and layer() == "LOW", layer())
    CharacterFrame:Hide()
    Mock.taxi = false
    Mock.Play(14, 30)
    for _, zone in ipairs({ "Duskwood", "Tanaris" }) do
        Mock.Travel(zone)
        Mock.Play(1, 30)
        ok("on the ground, " .. zone, layer() == "LOW", layer())
        Mock.Play(14, 30)
    end
    quiet(BS)
end)

case("a flight that began in a fight", function()
    local BS = Mock.Boot({ flights = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.taxi = true
    Mock.Fight()
    Mock.Play(1, 30)
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.Play(9, 30)
    ok("faded once it's over", Alpha() == 0.25, Alpha())
    Mock.Key("W")
    Mock.Play(0.5, 30)
    ok("a key is heard", Alpha() == 1, Alpha())
    Mock.Play(8, 30)
    ok("Escape too", Mock.Key("ESCAPE") == true)
    Mock.Play(2, 30)
    ok("and ends it", Alpha() == 1 and not Bars(), Alpha())
    quiet(BS)
end)

case("a second question in a flight", function()
    local BS = Aloft()
    Mock.dialog = true
    Mock.Play(127, 10)
    ok("left open for two minutes: the flight goes on", Alpha() == 0.25, Alpha())
    ReadyCheckFrame:Show()
    Mock.Play(0.7, 30)
    ok("a ready check over it is seen", Alpha() == 1, Alpha())
    quiet(BS)
end)

case("carried from a flight into a battleground", function()
    local BS = Aloft()
    Mock.Enter(489, "pvp", "Warsong Gulch")
    Mock.taxi = false
    Mock.Play(0.4, 30)
    ok("whole", Alpha() == 1, Alpha())
    quiet(BS)
end)

case("what the pointer did before the card", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    local function film(what)
        Mock.Travel(Mock.zone == "Tanaris" and "Winterspring" or "Tanaris")
        Mock.Play(3, 30)
        ok(what, Alpha() == 0.25 and Bars(), Alpha())
        Mock.Play(12, 30)
    end
    -- a tooltip under the pointer, where it has rested since long before
    Mock.hover, Mock.cursor = Minimap, { 900, 500 }
    GameTooltip:Show()
    Mock.Play(3)
    film("a tooltip read before it came")
    GameTooltip:Hide()
    film("the pointer on the interface")
    -- since then on the world, running with both buttons held into the next land
    Mock.hover = WorldFrame
    Mock.Play(1)
    Mock.buttons = { LeftButton = true, RightButton = true }
    film("running with the buttons held")
    Mock.buttons = {}
    quiet(BS)
end)

case("a window opened while a card's cinema plays", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    ContainerFrameCombinedBags:Show()
    Mock.Travel("Winterspring")
    Mock.Play(3, 30)
    ok("one open all along is nothing", Alpha() == 0.25 and Bars(), Alpha())
    CharacterFrame:Show()
    Mock.Play(1.2, 30)
    ok("one opened: back, the bars gone", Alpha() == 1 and not Bars(), Alpha())
    CharacterFrame:Hide()
    Mock.Play(1, 30)
    ok("for this card", Alpha() == 1 and not Bars(), Alpha())
    ContainerFrameCombinedBags:Hide()
    quiet(BS)
end)

case("a deed in the air, with a card's cinema on", function()
    local function goes(what, settings, act)
        settings.cardFade = true
        local BS = Aloft(settings)
        Mock.Travel("Winterspring")
        Mock.Play(2, 30)
        Mock.Key("W")
        Mock.Play(0.7, 30)
        ok(what .. ": back", Alpha() == 1, Alpha())
        act()
        local least, last, jump = 1, Alpha(), 0
        for _ = 1, 60 * 2 do
            Mock.Frame(1 / 60)
            least, jump, last = math.min(least, Alpha()), math.max(jump, math.abs(UIParent:GetAlpha() - last)), UIParent:GetAlpha()
        end
        ok(what .. ": and it doesn't go again", BS.Card.IsUp() and least == 1, least)
        quiet(BS)
    end
    goes("any input ends it", { flightEnds = true }, function() end)
    goes("landing", {}, function() Mock.taxi = false end)
    -- taking off with a card up
    local BS = Mock.Boot({ cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(2, 30)
    Mock.taxi = true
    Mock.Play(0.8, 30)
    Mock.Key("W")
    Mock.Play(0.7, 30)
    ok("just off the ground: back at once", Alpha() == 1, Alpha())
    quiet(BS)
end)

case("looking around before a flight's cinema begins", function()
    local BS = Mock.Boot({ flightEnds = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.taxi = true
    Mock.Play(3, 30)
    Mock.buttons.RightButton, Mock.mouselook = true, true
    Mock.Play(3, 30)
    Mock.buttons, Mock.mouselook = {}, false
    Mock.Play(8, 30)
    ok("only puts it off", Alpha() == 0.25 and Bars(), Alpha())
    CameraZoomIn(1)
    Mock.Play(1, 30)
    ok("begun, it ends it", Alpha() == 1, Alpha())
    quiet(BS)
end)

case("a card's cinema ended, then a fight", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true, cinemaCombat = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(2, 30)
    Mock.focus = ChatFrame1EditBox
    Mock.Play(1.5, 30)
    ok("typing ended it", Alpha() == 1 and not Bars(), Alpha())
    Mock.Fight()
    Mock.Play(0.5, 30)
    ok("the bars don't come back with the fight", not Bars())
    Mock.focus, Mock.combat = nil, false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.Play(14)
    -- a fight nobody saw, behind Alt+Z
    Mock.Travel("Tanaris")
    Mock.Play(2, 30)
    Mock.AltZ()
    Mock.Fight()
    Mock.Play(2, 30)
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.AltZ()
    Mock.Play(0.5, 30)
    ok("nor the fading, after one behind Alt+Z", Alpha() == 1, Alpha())
    quiet(BS)
end)

case("bars and a fight just off the ground", function()
    -- the card came on the ground, with its bars; the flight has just begun
    local BS = Mock.Boot({ cardBars = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.Travel("Winterspring")
    Mock.Play(1, 30)
    Mock.taxi = true
    Mock.Play(0.7, 30)
    ok("the card's bars", Bars())
    Mock.Fight()
    Mock.Frame(1 / 30)
    ok("gone at once", not Bars())
    quiet(BS)
end)

case("a card's bars in a flight that any input ended", function()
    -- the card came on the ground, and is still up: over is over, for its bars too
    local BS = Mock.Boot({ cardBars = true, flightEnds = true, cardTime = 14 }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.Travel("Winterspring")
    Mock.Play(1, 30)
    Mock.taxi = true
    Mock.Play(7.5, 30)
    ok("the flight's cinema", Alpha() == 0.25 and Bars(), Alpha())
    Mock.Key("W")
    Mock.Play(1.5, 30)
    local bars = false
    for _ = 1, 60 do
        Mock.Frame(1 / 30)
        bars = bars or Bars()
    end
    ok("ended, bars and all, the card there still", Alpha() == 1 and not bars and BS.Card.IsUp(), Alpha())
    quiet(BS)
end)

case("Escape on the ground, and off you go", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.Travel("Winterspring")
    Mock.Play(3, 30)
    Mock.Escape()
    Mock.taxi = true
    Mock.Play(1.6, 30)
    ok("the card's cinema is over", Alpha() == 1 and not Bars(), Alpha())
    Mock.Play(1.5, 30)
    ok("the flight's waits, as always", Alpha() == 1 and not Bars(), Alpha())
    Mock.Play(6, 30)
    ok("then it comes", Alpha() == 0.25 and Bars(), Alpha())
    quiet(BS)
end)

case("never left faded, whatever comes in the same moment", function()
    -- off the ground with a card's cinema on, and the next card in that very frame (the minimap button, a border)
    for _, wait in ipairs({ 0.2, 0.5, 1.5 }) do
        local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
        Mock.Play(14)
        Mock.Travel("Winterspring")
        Mock.Play(wait, 60)
        Mock.taxi = true
        BS.Cinema.Fly(true)
        BS.ShowPlace()
        Mock.Play(12, 60)
        ok("aloft, " .. wait, Alpha() == 0.25 and Bars(), Alpha())
        Mock.taxi = false
        Mock.Play(12, 60)
        ok("its own level again, " .. wait, Alpha() == 1 and not Bars() and not BS.Cinema.IsAlone(), Alpha())
        quiet(BS)
    end
    -- ended by the first key, just off the ground, and the next land a moment later
    for step = 1, 12 do
        local BS = Mock.Boot({ cardFade = true, flightEnds = true }, function() Mock.zone = "Tanaris" end)
        Mock.Play(14)
        Mock.Travel("Winterspring")
        Mock.Play(1.2, 60)
        Mock.taxi = true
        BS.Cinema.Fly(true)
        Mock.Play(0.1, 60)
        Mock.Key("W")
        Mock.Play(step * 0.03, 60)
        BS.ShowPlace()
        Mock.Play(14, 60)
        ok("ended by a key, a card " .. step * 0.03 .. " later", Alpha() == 1 and not Bars(), Alpha())
        Mock.taxi = false
        Mock.Play(3, 60)
        ok("and on the ground", Alpha() == 1 and not BS.Cinema.IsAlone(), Alpha())
        quiet(BS)
    end
    -- edit mode as you land, over a card that has just come
    for _, wait in ipairs({ 0.1, 0.4, 0.9 }) do
        local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
        Mock.Play(14)
        Mock.taxi = true
        Mock.Play(9, 60)
        Mock.taxi = false
        BS.Cinema.Fly(false)
        Mock.Play(wait, 60)
        BS.ShowPlace()
        Mock.Play(0.05, 60)
        BS.Edit.Start()
        Mock.Play(4, 60)
        ok("edit mode, " .. wait .. " after landing", Alpha() == 1 and not Bars(), Alpha())
        BS.Edit.Stop()
        Mock.Play(10, 60)
        ok("and after it", Alpha() == 1 and not BS.Cinema.IsAlone(), Alpha())
        quiet(BS)
    end
    -- the loop fails in the middle of such a flight
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.Travel("Winterspring")
    Mock.Play(1.5, 60)
    Mock.taxi = true
    Mock.Play(1.2, 60)
    local cursor = GetCursorPosition
    GetCursorPosition = function() error("a client that fails") end
    Mock.Play(0.5, 60)
    GetCursorPosition = cursor
    Mock.Play(14, 60)
    ok("given back after an error", Alpha() == 1 and not Bars(), Alpha())
    Mock.taxi = false
    Mock.Play(3, 60)
    BiomeSynergyDB.cardFade = false
    Mock.Travel("Tanaris")
    Mock.Play(3, 60)
    ok("nor does the next card fade it", Alpha() == 1, Alpha())
end)

case("back from Alt+Z in a flight", function()
    local BS = Aloft()
    Mock.AltZ()
    Mock.Play(3, 30)
    Mock.AltZ()
    Mock.Play(0.5, 30)
    ok("you pressed a key: whole", Alpha() == 1, Alpha())
    Mock.Play(7, 30)
    ok("and then the flight goes on", Alpha() == 0.25 and Bars(), Alpha())
    quiet(BS)
end)

case("another addon's level, set in the air", function()
    local BS = Aloft()
    UIParent:SetAlpha(0.5)
    Mock.Key("W")
    Mock.Play(2, 60)
    Mock.taxi = false
    Mock.Play(4, 30)
    ok("stays its own", Alpha() == 0.5, Alpha())
    UIParent:SetAlpha(1)
    quiet(BS)
end)

case("a flight that ends in some other way", function()
    -- the option turned off in the air
    local BS = Aloft()
    BiomeSynergyDB.flights = false
    Mock.Play(3, 30)
    ok("turned off", Alpha() == 1 and not Bars(), Alpha())
    -- a fight, whatever started it: at once
    BiomeSynergyDB.flights = true
    Mock.Play(10, 30)
    ok("faded again", Alpha() == 0.25, Alpha())
    Mock.Fight()
    ok("a fight: at once", Alpha() == 1, Alpha())
    Mock.Play(12, 30)
    ok("and for all of it", Alpha() == 1, Alpha())
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.taxi = false
    Mock.Play(4, 30)
    quiet(BS)
    -- something of ours fails in the air: the interface comes back, and that's the end of it
    BS = Aloft()
    local fine = GetCursorPosition
    GetCursorPosition = function() error("no pointer") end
    Mock.Play(0.2, 30)
    ok("given back", Alpha() == 1 and not Bars(), Alpha())
    Mock.Play(10, 30)
    ok("one error, not one a second", #BS.errors == 1 and BS.errors[1].count == 1, #BS.errors .. " x" .. (BS.errors[1] and BS.errors[1].count or 0))
    GetCursorPosition = fine
    -- on at first; turned off, a flight is a flight
    for _, on in ipairs({ true, false }) do
        BS = Mock.Boot(not on and { flights = false } or nil, function() Mock.zone = "Tanaris" end)
        Mock.Play(4)
        Mock.taxi = true
        Mock.Play(12, 30)
        ok(on and "on at first" or "turned off", (Alpha() == 0.25) == on and Bars() == on, Alpha())
        quiet(BS)
    end
end)

case("a flight with the card's own cinema on", function()
    local BS = Aloft({ cardBars = true, cardFade = true })
    local last, jump = UIParent:GetAlpha(), 0
    local function watch(seconds)
        for _ = 1, seconds * 60 do
            Mock.Frame(1 / 60)
            jump, last = math.max(jump, math.abs(UIParent:GetAlpha() - last)), UIParent:GetAlpha()
        end
    end
    Mock.Travel("Winterspring")
    watch(4)
    Mock.taxi = false -- (landing with a card up)
    watch(16)
    ok("never a flash", jump < 0.12, jump)
    ok("and whole in the end", Alpha() == 1 and not Bars(), Alpha())
    Mock.Travel("Tanaris")
    watch(3)
    Mock.taxi = true -- (off again with a card up)
    watch(20)
    ok("nor on the way up", jump < 0.12, jump)
    ok("faded", Alpha() == 0.25, Alpha())
    Mock.taxi = false
    watch(1.2)
    ok("on the way back as you land", Alpha() > 0.4, Alpha())
    watch(3)
    ok("nor on the way down", jump < 0.12 and Alpha() == 1 and not Bars(), jump)
    quiet(BS)
end)

case("a frame of a flight", function()
    local BS = Aloft({ showMinimap = false, miniText = false, card = false })
    Mock.Play(1, 60)
    collectgarbage()
    collectgarbage("stop")
    Mock.Frame(1 / 60)
    local littered, calls = 0, Mock.calls
    for _ = 1, 100 do
        local before = collectgarbage("count")
        Mock.Frame(1 / 60)
        if collectgarbage("count") > before then littered = littered + 1 end
    end
    collectgarbage("restart")
    ok("makes no garbage", littered <= 4, littered) -- (the beat's own, twice a second)
    ok("and moves nothing", Mock.calls - calls < 40, Mock.calls - calls)
    quiet(BS)
end)

case("a card made narrow", function()
    local BS = Mock.Boot({ cardWidth = 0.6 }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    for _, place in ipairs({ { 230, "Blackrock Depths" }, { 2974, "A Hold with a Name Longer than Most of Them" } }) do
        Mock.Enter(place[1], "party", place[2])
        Mock.Play(4)
        local card = BiomeSynergyCard
        ok(place[2] .. ", on the picture", card.title:GetStringWidth() <= card:GetWidth() * 0.75, card.title:GetStringWidth())
        ok(place[2] .. ": its biomes too", card.words:GetStringWidth() <= card:GetWidth() * 0.75, card.words:GetStringWidth())
        Mock.Play(12)
    end
    -- made narrow while it shows (the settings' slider)
    BiomeSynergyDB.cardWidth = 1
    Mock.Enter(230, "party", "Blackrock Depths")
    Mock.Play(4)
    BiomeSynergyDB.cardWidth = 0.6
    BS.Card.Place()
    ok("made narrow meanwhile", BiomeSynergyCard.words:GetStringWidth() <= BiomeSynergyCard:GetWidth() * 0.75, BiomeSynergyCard.words:GetStringWidth())
    quiet(BS)
end)

case("a banner of the game's is up", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.toast = {}
    Mock.Travel("Winterspring")
    Mock.Play(2)
    ok("the card waits", not BS.Card.IsUp())
    ok("the place is known all the same", BS.Place.now.biomes.snow)
    Mock.toast = nil
    Mock.Play(1.5)
    ok("then comes", BS.Card.IsUp() and says(BiomeSynergyCard, "Winterspring"))
    Mock.Play(12)
    Mock.toast = {}
    Mock.Travel("Tanaris")
    Mock.Play(1)
    Mock.Travel("Duskwood")
    Mock.Play(1)
    Mock.toast = nil
    Mock.Play(1.5)
    ok("only the last place's", says(BiomeSynergyCard, "Duskwood"))
    Mock.Play(12)
    Mock.toast = {}
    Mock.Travel("Tanaris")
    Mock.Play(1)
    Mock.instance = "raid"
    Mock.Fight()
    Mock.toast = nil
    Mock.Play(3)
    ok("not into a fight in a raid", not BS.Card.IsUp())
    quiet(BS)
end)

case("the interface hidden with Alt+Z", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    UIParent:Hide()
    Mock.sounds = {}
    Mock.Travel("Winterspring")
    Mock.Play(2)
    ok("no sound for a card nobody sees", #Mock.sounds == 0, #Mock.sounds)
    UIParent:Show()
    Mock.Play(1)
    ok("seen and heard once it's back", BS.Card.IsUp() and #Mock.sounds == 1, #Mock.sounds)
    Mock.Play(12)
    UIParent:Hide()
    Mock.Travel("Tanaris")
    Mock.Play(60, 10)
    UIParent:Show()
    Mock.Play(0.5)
    ok("but not a minute later", not BiomeSynergyCard:IsShown())
    quiet(BS)
end)

case("Alt+Z and Esc while the cinema plays", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(2)
    table.insert(UISpecialFrames, "SomeWindow")
    local order = table.concat(UISpecialFrames, " ")
    for round, unseen in ipairs({ false, true }) do
        Mock.AltZ()
        Mock.Play(0.5)
        Mock.AltZ(unseen)
        Mock.Play(1)
        ok("Alt+Z doesn't end the card " .. round, BS.Card.IsUp() and BiomeSynergyCard.alpha == 1, BiomeSynergyCard.alpha)
        Mock.Escape()
        Mock.Play(2)
        ok("Esc does, without the menu " .. round, not BS.Card.IsUp() and not GameMenuFrame:IsShown())
        ok("the game's own list is as it was", table.concat(UISpecialFrames, " ") == order, table.concat(UISpecialFrames, " "))
        ok("the interface is back " .. round, UIParent:GetAlpha() == 1, UIParent:GetAlpha())
        Mock.Escape()
        ok("then Esc is the game's " .. round, GameMenuFrame:IsShown())
        Mock.Escape()
        Mock.Play(2)
        Mock.Travel("Tanaris")
        Mock.Play(2)
    end
    quiet(BS)
end)

case("the interface fading without the bars", function()
    local BS = Mock.Boot({ cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    local last, most, least = 1, 0, 1
    for _ = 1, 60 * 14 do
        Mock.Frame(1 / 60)
        local seen = UIParent:GetAlpha()
        most, least, last = math.max(most, math.abs(seen - last)), math.min(least, seen), seen
    end
    ok("down to a quarter and back, without a jump", most < 0.06 and least < 0.26 and last == 1, most .. " in a frame, " .. least .. ", " .. last)
    -- pointing at the interface as the card leaves
    Mock.Travel("Tanaris")
    Mock.Play(5)
    Mock.hover = UIParent
    Mock.Play(10)
    ok("the card follows the interface again after", not BS.Card.IsUp() and not BiomeSynergyCard.ignoreAlpha and UIParent:GetAlpha() == 1)
    quiet(BS)
end)

-- The interface and the bars, frame by frame while `during` goes on: the largest jump of either, towards less screen.
local function Snaps(seconds)
    local most, alpha, tall = 0, UIParent:GetAlpha(), 0
    local bars
    for _, frame in ipairs(Mock.frames) do
        if frame.strata == "BACKGROUND" and frame.parent == UIParent and frame.level == 0 then bars = frame end
    end
    local function Tall() return bars and bars:IsShown() and bars.regions[1].h or 0 end
    tall = Tall()
    for _ = 1, seconds * 60 do
        Mock.Frame(1 / 60)
        most = math.max(most, alpha - UIParent:GetAlpha(), (Tall() - tall) / 100)
        alpha, tall = UIParent:GetAlpha(), Tall()
    end
    return most
end

case("typing, and a short fight, while the cinema plays", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true, cardTime = 14 }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(2)
    Mock.focus = ChatFrame1EditBox
    Mock.Play(1)
    Mock.focus = nil
    ok("typing over: nothing snaps back", Snaps(2) < 0.06 and UIParent:GetAlpha() == 1, UIParent:GetAlpha())
    Mock.Play(16)
    Mock.Travel("Tanaris")
    Mock.Play(2)
    Mock.Fight()
    Mock.Play(2)
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    ok("nor after a short fight", Snaps(2) < 0.06 and UIParent:GetAlpha() == 1, UIParent:GetAlpha())
    Mock.Play(16)
    -- a boss out in the world, pulled by others
    Mock.Travel("Winterspring")
    Mock.Play(2)
    Mock.encounter = true
    Mock.Fire("ENCOUNTER_START", 1, "World Boss", 1, 40)
    Mock.Play(1)
    ok("a boss without you: the interface stays", UIParent:GetAlpha() == 1, UIParent:GetAlpha())
    Mock.encounter = false
    Mock.Play(16)
    Mock.Travel("Tanaris")
    Mock.Play(2)
    ok("the next card is a film again", math.abs(UIParent:GetAlpha() - 0.25) < 0.01, UIParent:GetAlpha())
    quiet(BS)
end)

case("edit mode done, with the cinema on", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(14)
    BS.Edit.Start()
    Mock.Play(1)
    BS.Edit.Stop()
    ok("the card leaves without a flash", Snaps(2) < 0.06, UIParent:GetAlpha())
    quiet(BS)
end)

case("the game's own zone text", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(14)
    ok("keeps its layer", ZoneTextFrame:GetFrameStrata() == "LOW" and SubZoneTextFrame:GetFrameStrata() == "LOW", ZoneTextFrame:GetFrameStrata())
    quiet(BS)
end)

case("snow, a wood, and the mountains again", function()
    local BS = Mock.Boot({ showMinimap = false, card = false })
    Mock.Play(2)
    for _, set in ipairs({ "strip", "mini" }) do
        local scene = BS.Scene.New(UIParent, { width = 900, height = 120, mask = "Veil", parts = set })
        local function To(look, seconds)
            scene:SetLook(look, false, 0)
            for _ = 1, seconds * 30 do scene:Step(1 / 30) end
        end
        scene:SetLook({ mountain = true, snow = true }, false, 0, true)
        To({ forest = true }, 0.8)
        To({ mountain = true }, 12)
        local left
        for _, part in ipairs(scene.parts) do
            if part.shown and not part.def.want(scene.look) then left = part.def.file end
        end
        ok(set .. ": the snow has gone", not left, left)
    end
    quiet(BS)
end)

case("an error in a frame", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(0.5)
    BiomeSynergyCard.title.SetAlpha = function() error("on purpose") end
    Mock.Play(3)
    ok("noted, once", #BS.errors == 1 and BS.errors[1].count == 1, BS.errors[1] and BS.errors[1].count)
    ok("the card is gone and the interface back", not BiomeSynergyCard:IsShown() and UIParent:GetAlpha() == 1, UIParent:GetAlpha())
    BiomeSynergyCard.title.SetAlpha = nil
    Mock.Travel("Tanaris")
    Mock.Play(2)
    ok("the next card is fine", BS.Card.IsUp() and says(BiomeSynergyCard, "Tanaris"))
    Mock.Play(12)
    -- in the button's picture: it stands still, and nothing is told every frame
    wipe(BS.errors)
    local canvas = BiomeSynergyMinimapButton.children[1]
    for _, texture in ipairs(canvas.regions) do
        texture.SetAlpha = function() error("on purpose too") end
    end
    Mock.Play(3)
    ok("the button's picture too", #BS.errors <= 1 and (not BS.errors[1] or BS.errors[1].count == 1), BS.errors[1] and BS.errors[1].count)
end)

-- --- what it costs ---------------------------------------------------------------------------------

-- Every texture that shows has its picture.
local function Whole(canvas)
    for _, texture in ipairs(canvas.regions) do
        if texture.shown and texture.file == nil then return false end
    end
    return true
end

local function Held(canvas)
    local count = 0
    for _, texture in ipairs(canvas.regions or {}) do
        if texture.file ~= nil then count = count + 1 end
    end
    return count
end

case("pictures nobody has looked at for minutes", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    ok("ready for the first card", Held(Picture()) > 5, Held(Picture()))
    for _, zone in ipairs({ "Winterspring", "Duskwood", "Burning Steppes" }) do
        Mock.Travel(zone)
        Mock.Play(12)
    end
    ok("kept from card to card", Held(Picture()) > 40, Held(Picture()))
    Mock.Play(320, 2)
    ok("let go after five minutes", Held(Picture()) == 0, Held(Picture()))
    ok("not the button's: it's always there", Held(BiomeSynergyMinimapButton.children[1]) > 5 and Whole(BiomeSynergyMinimapButton.children[1]))
    -- back with the next card, before anything of it shows; in the water too
    local whole = true
    Mock.swim = true
    BiomeSynergyDB.water = "always"
    for _, zone in ipairs({ "Tanaris", "Winterspring" }) do
        Mock.Travel(zone)
        for _ = 1, 30 * 13 do
            Mock.Frame(1 / 30)
            whole = whole and (not BiomeSynergyCard:IsShown() or Whole(Picture()))
        end
    end
    ok("back with the next card", whole and Held(Picture()) > 20, Held(Picture()))
    BiomeSynergyDB.calm = true
    Mock.Play(320, 2)
    BS.Card.Rebuild()
    BiomeSynergyDB.calm = false
    BS.Card.Rebuild()
    Mock.Travel("Tanaris")
    Mock.Play(3)
    ok("and whatever was changed meanwhile", Whole(Picture()))
    quiet(BS)
end)

case("any place into any other, with pictures let go in between", function()
    local BS = Mock.Boot({ showMinimap = false, card = false })
    Mock.Play(2)
    math.randomseed(11)
    local whole, empty = true, true
    for _, set in ipairs({ "strip", "mini" }) do
        local scene = BS.Scene.New(UIParent, { width = 900, height = 120, mask = "Veil", parts = set, density = 0.3, small = set == "mini" })
        for _ = 1, 40 do
            local look = { [BS.Place.BIOMES[math.random(#BS.Place.BIOMES)]] = true, [BS.Place.BIOMES[math.random(#BS.Place.BIOMES)]] = true }
            scene:SetLook(look, math.random() < 0.4, math.random(0, 2), math.random() < 0.3)
            for _ = 1, math.random(1, 20) do
                scene:Step(0.1)
                whole = whole and Whole(scene.canvas)
            end
            if math.random() < 0.4 then
                scene:Idle()
                Mock.Play(301, 1)
                empty = empty and Held(scene.canvas) == 0
            end
        end
    end
    ok("nothing shows without its picture", whole)
    ok("and nothing's kept when it's let go", empty)
    quiet(BS)
end)

case("the settings closed while they're still being made", function()
    local BS = Mock.Boot({ showMinimap = false, card = false }, function() Mock.zone = "Winterspring" end)
    Mock.Play(4)
    local function loaded()
        local count = 0
        for _, frame in ipairs(Mock.frames) do
            for _, region in ipairs(frame.regions or {}) do
                if type(region.file) == "string" and region.file:find("BiomeSynergy\\Media\\", 1, true) and region.mask then count = count + 1 end
            end
        end
        return count
    end
    Mock.pace = 12 -- (a slow computer: the page takes many frames)
    BS.Settings.Toggle()
    for _ = 1, 400 do
        Mock.Frame(1 / 60)
        if loaded() > 4 then break end
    end
    ok("some of its pictures are there", loaded() > 4, loaded())
    SettingsPanel:Hide()
    Mock.pace = nil
    Mock.Play(400, 5)
    ok("gone again after minutes", loaded() == 0, loaded())
    quiet(BS)
end)

case("the settings closed for minutes", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Winterspring" end)
    Mock.Play(4)
    BS.Settings.Toggle()
    Mock.Play(4)
    local canvases = {}
    for _, frame in ipairs(Mock.frames) do
        if frame.regions and #frame.regions > 5 and frame:IsVisible() and frame.parent ~= BiomeSynergyMinimapButton
            and frame.regions[1].mask then
            canvases[#canvases + 1] = frame
        end
    end
    ok("two live pictures", #canvases == 2, #canvases)
    SettingsPanel:Hide()
    Mock.Play(310, 2)
    ok("let go", Held(canvases[1]) == 0 and Held(canvases[2]) == 0, Held(canvases[1]) .. " " .. Held(canvases[2]))
    BS.Settings.Toggle()
    Mock.Play(1)
    local links = BS.Settings.Parts()
    links[#links]:Click("LeftButton")
    Mock.Play(1)
    ok("and back", Whole(canvases[1]) and Whole(canvases[2]) and Held(canvases[2]) > 3, Held(canvases[2]))
    quiet(BS)
end)

-- In how many of the next frames something is made that has to be thrown away, and how much at most. (Lua's own lists
-- grow again once in a while, after the collector has shrunk them: in one frame. The addon's garbage would be in every one.)
local function littered(frames)
    collectgarbage()
    collectgarbage("stop")
    Mock.Frame(1 / 60)
    local count, most = 0, 0
    for _ = 1, frames do
        local before = collectgarbage("count")
        Mock.Frame(1 / 60)
        local made = (collectgarbage("count") - before) * 1024
        if made > 0 then count, most = count + 1, math.max(most, made) end
    end
    collectgarbage("restart")
    return count, most
end

case("the cinema makes no garbage", function()
    local BS = Mock.Boot({ cardBars = true, cardFade = true, placeAccent = false, accentColor = { r = 1, g = 0, b = 0 }, showMinimap = false,
        miniText = false }, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    Mock.Travel("Winterspring")
    Mock.Play(0.15, 60)
    BS.Queue.Finish() -- (the pictures are made once)
    local count, most = littered(18) -- (until just before the picture turns into the new place, which happens once)
    ok("as it comes in", count <= 1, count .. " of 18 frames, " .. most .. " bytes at most")
    -- (and garbage would be seen: one small table a frame)
    local frame = Mock.Frame
    Mock.Frame = function(...)
        local waste = { 1 }
        return frame(...), waste
    end
    count = littered(18)
    Mock.Frame = frame
    ok("the check sees garbage", count == 18, count)
end)

case("the card up in snow", function()
    local BS = Mock.Boot({ showMinimap = false }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(5)
    local names = { "SetPoint", "SetAlpha", "SetVertexOffset" }
    local slow = counted(names, function() Mock.Play(1, 60) end)
    ok("opacity only when it changes", slow.SetAlpha / 60 < 20, slow.SetAlpha / 60)
    ok("trees bent only when it shows", slow.SetVertexOffset / 60 < 12, slow.SetVertexOffset / 60)
    local fast = counted(names, function() Mock.Play(1, 240) end)
    ok("a faster screen costs no more", fast.SetPoint < slow.SetPoint * 1.3, fast.SetPoint .. " a second, not " .. slow.SetPoint)
    quiet(BS)
end)

case("calmer pictures, on and off", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    local made
    for turn = 1, 6 do
        BiomeSynergyDB.calm = turn % 2 == 1
        BS.Card.Rebuild()
        Mock.Travel(turn % 2 == 1 and "Winterspring" or "Tanaris")
        Mock.Play(12)
        if turn == 2 then
            made = Mock.made.Texture
        end
    end
    ok("nothing is made again", Mock.made.Texture == made, Mock.made.Texture - made)
    quiet(BS)
end)

case("the minimap's name", function()
    local asked = 0
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    local get = GetMinimapZoneText
    Mock.Play(4)
    GetMinimapZoneText = function()
        asked = asked + 1
        return get()
    end
    Mock.swim = true
    Mock.Play(3)
    Mock.hour = 22
    Mock.Play(14, 10)
    ok("isn't looked for as you swim or night falls", BS.Place.now.water == 1 and BS.Place.now.night and asked == 0, asked)
    quiet(BS)
    -- a client without the minimap's own words for it
    BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    get, GetMinimapZoneText = GetMinimapZoneText, nil
    Mock.Play(4)
    GetMinimapZoneText = get
    ok("found without the game's words for it", BS.MiniText.Frame().anchors.TOP.to == MinimapZoneText)
    quiet(BS)
end)

-- --- the button, edit mode, the settings ---------------------------------------------------------------

case("the button dragged as the interface goes away", function()
    local BS = Mock.Boot()
    Mock.Play(4)
    Mock.cursor = { 1200, 700 }
    Mock.Run(BiomeSynergyMinimapButton, "OnDragStart")
    Mock.Frame(0.03)
    local angle = BiomeSynergyDB.minimapAngle
    UIParent:Hide()
    UIParent:Show()
    Mock.cursor = { 900, 300 }
    Mock.Play(0.2)
    ok("it lets go", BiomeSynergyDB.minimapAngle == angle, BiomeSynergyDB.minimapAngle)
    quiet(BS)
end)

case("a fight starts in edit mode, come to from the settings", function()
    local BS = Mock.Boot()
    Mock.Play(4)
    BS.Settings.Toggle()
    Mock.Play(4)
    BS.Edit.Start("settings")
    Mock.Play(0.5)
    Mock.Fight()
    Mock.Play(0.5)
    ok("nothing opens in it", not SettingsPanel:IsShown() and not BiomeSynergyEditBar:IsShown() and not BS.Edit.IsOn())
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    quiet(BS)
end)

case("edit mode from the settings, ended by something else", function()
    local BS = Mock.Boot()
    Mock.Play(4)
    for name, how in pairs({ tour = function() SlashCmdList.BIOMESYNERGY("tour") end, ["Alt+Z"] = Mock.AltZ,
        ["a loading screen"] = function() Mock.Enter(1, nil, "Tanaris") end }) do
        BS.Settings.Toggle()
        Mock.Play(4)
        BS.Edit.Start("settings")
        Mock.Play(0.5)
        how()
        Mock.Play(0.5)
        ok(name .. ": the settings don't come uninvited", not SettingsPanel:IsShown() and not BS.Edit.IsOn())
        UIParent:Show()
        BS.Tour.Stop()
        Mock.Play(14)
    end
    BS.Settings.Toggle()
    Mock.Play(4)
    BS.Edit.Start("settings")
    Mock.Play(0.5)
    BS.Edit.Stop()
    ok("but after Done they do", SettingsPanel:IsShown())
    quiet(BS)
end)

case("the one question, closed by the game", function()
    Mock.addons = { { "BiomeSynergy", "Biome Synergy", "Cinematic zone cards" }, { "Zonewise", "Zonewise", "Herbs and ores" } }
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(14)
    ok("asked", BiomeSynergyChoice and BiomeSynergyChoice:IsShown())
    Mock.Enter(1, nil, "Winterspring", 2)
    Mock.Play(1)
    ok("a loading screen is no answer", not BiomeSynergyDB.asked)
    Mock.Play(20)
    ok("asked again after it", BiomeSynergyChoice:IsShown())
    for round, unseen in ipairs({ false, true }) do
        Mock.AltZ()
        Mock.Play(12)
        ok("nor is Alt+Z " .. round, not BiomeSynergyDB.asked and not BiomeSynergyChoice:IsShown())
        Mock.AltZ(unseen)
        Mock.Play(0.5)
        ok("nor the way back " .. round, not BiomeSynergyDB.asked)
        Mock.Play(12)
        ok("asked again after that " .. round, BiomeSynergyChoice:IsShown())
    end
    BiomeSynergyChoice:Hide()
    Mock.Play(1)
    ok("closed by you, it is one", BiomeSynergyDB.asked and BiomeSynergyDB.asked.cards == "both")
    Mock.Play(12)
    ok("and never asked again", not BiomeSynergyChoice:IsShown())
    Mock.addons = {}
    quiet(BS)
end)

case("edit mode's words and colors", function()
    local BS = Mock.Boot({ language = "deDE" }, function() Mock.zone = "Winterspring" end)
    Mock.Play(4)
    BS.Edit.Start()
    Mock.Play(0.2)
    ok("in the chosen language", not says(BiomeSynergyCard, "ZONE CARD"))
    BS.Edit.Stop()
    Mock.Play(3)
    Mock.Travel("Burning Steppes")
    Mock.Play(14)
    BS.Edit.Start()
    Mock.Play(0.2)
    local mark
    for _, region in ipairs({ BiomeSynergyEditBar:GetRegions() }) do
        if region.layer == "ARTWORK" and region.w == 2 then
            mark = region
        end
    end
    local color = BS.Place.Color()
    ok("in the place's color now", mark and mark.cr == color[1] and mark.cg == color[2], mark and mark.cr)
    BS.Edit.Stop()
    quiet(BS)
end)

case("the bags' option, without the card", function()
    local BS = Mock.Boot({ card = false }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    BS.Settings.Toggle()
    Mock.Play(4)
    local found
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "Button" and says(frame, "Also gear in your bags") then found = found or frame end
    end
    ok("the popup and the map show them too", found and found:GetAlpha() == 1, found and found:GetAlpha())
    quiet(BS)
end)

case("our name on the game's Escape list", function()
    local function listed()
        for _, name in ipairs(UISpecialFrames) do
            if name == "BiomeSynergyCinema" then return true end
        end
        return false
    end
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(12)
    ok("not without the cinema on the ground", not listed())
    BiomeSynergyDB.cardBars = true
    Mock.Travel("Tanaris")
    Mock.Play(3)
    ok("with it", listed())
    Mock.Escape()
    Mock.Play(2)
    ok("and Escape skips it", not BS.Card.IsUp())
    quiet(BS)
end)

case("a settings file full of nonsense", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Tanaris" end)
    local keys = { "cardX", "cardY", "miniX", "miniY", "minimapAngle", "hours", "accentColor", "asked", "report" }
    for key in pairs(BiomeSynergyDB) do keys[#keys + 1] = key end
    for name, value in pairs({ words = "abc", negative = -3, huge = 1e9, yes = true, no = false, empty = {}, nested = { r = "x", night = "x", day = {} } }) do
        local saved = {}
        for _, key in ipairs(keys) do saved[key] = value end
        -- (whatever switches the most on)
        for _, key in ipairs({ "card", "showMinimap", "minimapPopup", "mapText", "mapGear", "miniText", "flights", "cardFade", "cardBars" }) do saved[key] = true end
        BS = Mock.Boot(saved, function() Mock.zone = "Tanaris"; Mock.gear = { [2] = 278611 } end)
        Mock.Play(6)
        Mock.Travel("Winterspring")
        Mock.Play(4)
        ok(name .. ": there's a card", BS.Card.IsUp())
        Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
        Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
        Mock.under_cursor = "Winterspring"
        Mock.OpenMap(1415)
        Mock.Play(12)
        WorldMapFrame:Hide()
        Mock.taxi = true
        Mock.Play(12)
        ok(name .. ": there's a flight", UIParent:GetAlpha() < 0.8, UIParent:GetAlpha())
        Mock.taxi = false
        Mock.Play(4)
        BS.Settings.Toggle()
        Mock.Play(4)
        SettingsPanel:Hide()
        BS.Edit.Start()
        Mock.Play(1)
        BS.Edit.Stop()
        Mock.Play(3)
        for index = 1, math.min(2, #BS.errors) do
            ok(name .. ": no errors", false, BS.errors[index].label .. ": " .. BS.errors[index].message)
        end
    end
end)

case("every setting back to its default", function()
    local BS = Mock.Boot({ asked = { cards = "both" }, fontSize = 5, placeAccent = false, accentColor = { r = 1, g = 0, b = 0 } },
        function() Mock.zone = "Winterspring" end)
    Mock.Play(4)
    BS.Settings.Toggle()
    Mock.Play(4)
    local links, sections = BS.Settings.Parts()
    local far = sections[6]
    ok("red at first", links[1].bar.cr == 1 and links[1].bar.cg == 0, links[1].bar.cg)
    BS.ResetSettings()
    Mock.Play(0.2)
    ok("what you answered once is kept", BiomeSynergyDB.asked and BiomeSynergyDB.asked.cards == "both")
    ok("the page is laid out for the letters' size", sections[6] < far, sections[6] .. " after " .. far)
    ok("and painted in the place's color", links[1].bar.cg > 0.1, links[1].bar.cg)
    quiet(BS)
end)

case("the settings, opened the first time", function()
    local BS = Mock.Boot(nil, function() Mock.zone = "Winterspring" end)
    Mock.Play(4)
    BS.Settings.Toggle()
    Mock.Play(4)
    local turns = false
    for _, timer in ipairs(Mock.timers) do
        turns = turns or timer.every == 5 and not timer.cancelled
    end
    ok("the emblem goes from place to place", turns)
    SettingsPanel:Hide()
    turns = false
    for _, timer in ipairs(Mock.timers) do
        turns = turns or timer.every == 5 and not timer.cancelled
    end
    ok("and rests when they're closed", not turns)
    quiet(BS)
end)

-- --- an item's tooltip ---------------------------------------------------------------------------

-- Our line in a tooltip of the game's: its words at the left and at the right, and which line it is. Nil: there's none.
local function ours(tip)
    tip = tip or GameTooltip
    for index = 1, tip.count do
        local left = tip.left[index].text
        if left:find("|T[^|]*BiomeSynergy") then
            return (left:gsub("|T.-|t ", "")), tip.right[index].text, index
        end
    end
end

-- The panel of places, when it can be seen; and how much of the screen two frames share.
local function panel()
    local frame = BiomeSynergyItemPlaces
    return frame and frame:IsVisible() and frame:GetEffectiveAlpha() > 0.9 and frame or nil
end

-- The places set into a tooltip itself: their text; nil: there are none.
local function inside(tip)
    for _, child in ipairs(tip.children or {}) do
        for _, region in ipairs(child.regions or {}) do
            if region.kind == "FontString" and region:IsVisible() and region.text:find("|cffd8ba77", 1, true) then return region.text end
        end
    end
end

local function shared(one, two)
    local l, b, r, t = Mock.Rect(one)
    local l2, b2, r2, t2 = Mock.Rect(two)
    return math.max(0, math.min(r, r2) - math.max(l, l2)) * math.max(0, math.min(t, t2) - math.max(b, b2))
end

local FOREST, SNOW, CITY = 19120, 278611, 14557

case("an item's tooltip, nothing held", function()
    local BS = Mock.Boot(nil, function()
        Mock.gear = { [2] = SNOW }
        Mock.zone, Mock.subzone = "Winterspring", ""
    end)
    local function tells(what, item, left, right)
        Mock.Over(item)
        local l, r, index = ours()
        ok(what, l == left and r == (right or ""), tostring(l) .. " / " .. tostring(r))
        ok(what .. ": it's the last line", index == GameTooltip.count, index)
    end
    local function hint(item)
        return "Hold Shift, Ctrl or Alt: " .. BS.ItemTip.Count(BS.ItemTip.Places(BS.Synergy.Answers(item)).count)
    end
    Mock.Over(FOREST)
    ok("before anything is ready: no word", ours() == nil)
    Mock.Play(4)
    tells("worn, and awake", SNOW, "Awake here", hint(SNOW))
    tells("not worn: it would wake", FOREST, "Wakes here", hint(FOREST))
    tells("at rest here", CITY, "Resting here", hint(CITY))
    tells("a set's piece", 286978, "Resting here", hint(286978))
    tells("a place of its own", 284266, "Wakes here", "Hold Shift, Ctrl or Alt: 1 place")
    tells("a night item by day", 278203, "Wakes at night", "in 6h 30m")
    tells("a day item by day", 278545, "Wakes by day", "Day, night falls in 6h 30m")
    tells("a water item on land", 278930, "Wakes in the water", "resting now")
    -- what's worn, by its hour and in the water
    Mock.gear = { [2] = SNOW, [8] = 279488, [6] = 278930 }
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 8)
    Mock.Play(2)
    tells("worn for the night, by day", 279488, "Wakes at night", "in 6h 30m")
    Mock.Clock(22)
    Mock.swim = true
    Mock.Play(3)
    tells("worn for the night, at night", 279488, "Awake now", "Night, day breaks in 7h 30m")
    tells("a night item at night", 278203, "Wakes at night", "Night, day breaks in 7h 30m")
    tells("a day item at night", 278545, "Wakes by day", "in 7h 30m")
    tells("worn for the water, in it", 278930, "Awake now")
    tells("a water item, in it", 7052, "Wakes in the water")
    ok("awake in its color, at rest in gray", GameTooltip.left[GameTooltip.count].cb > 0.8, GameTooltip.left[GameTooltip.count].cb)
    -- (the hours don't fit what the game says: no countdown then)
    Mock.Clock(12)
    Mock.day = false
    Mock.Fire("DIEL_CYCLE_CHANGED", false)
    Mock.Play(1)
    tells("hours that don't fit", 278545, "Wakes by day", "resting now")
    -- another place, and the same tooltip made anew by the game
    Mock.day, Mock.swim = nil, false
    Mock.Travel("Tanaris")
    Mock.Play(4)
    Mock.Over(FOREST)
    Mock.Travel("Winterspring")
    Mock.Play(3)
    ok("it follows the place", ours() == "Wakes here", ours())
    -- what the game sets beside it
    Mock.worn = SNOW
    Mock.Over(FOREST)
    Mock.Hold("LSHIFT")
    Mock.Play(0.3)
    local left, right = ours(ShoppingTooltip1)
    ok("the one beside it says its own, without a word of keys", left == "Awake here" and right == "", tostring(left) .. " / " .. tostring(right))
    quiet(BS)
    -- (the game may have no name for the place yet as you log in)
    BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "", "" end)
    Mock.Play(4)
    Mock.Over(FOREST)
    ok("in a place without a name yet: no word", ours() == nil, ours())
    Mock.Travel("Winterspring")
    Mock.Play(4)
    ok("and then there is", ours() == "Wakes here", ours())
    quiet(BS)
end)

case("items nobody listed", function()
    local BS = Mock.Boot(nil, function()
        Mock.zone, Mock.subzone = "Winterspring", ""
        Mock.kinds = { [900003] = 0 }
        Mock.tips = { [900001] = { "Band", SNOW_BAND }, [900002] = { "Band", "Equip: +12 Attack Power." }, [900003] = { "Scroll",
            "Use: +12 Attack Power. This effect is doubled in Snowy areas." }, [900004] = {} }
    end)
    Mock.Play(4)
    Mock.Over(900001)
    ok("read as you point at it", ours() == "Wakes here", ours())
    for item, what in pairs({ [900002] = "a plain ring", [900003] = "a scroll", [900004] = "one without words yet" }) do
        Mock.Over(item)
        ok(what .. ": no word of ours", ours() == nil, ours())
    end
    Mock.tips[900004] = { "Band", SNOW_BAND }
    Mock.Over(900004)
    ok("its words have come", ours() == "Wakes here", ours())
    Mock.tips[900005] = { "Band", "Soulbound" }
    Mock.Over(900005)
    ok("what it does isn't there yet, only the rest", ours() == nil)
    Mock.tips[900005] = { "Band", "Soulbound", SNOW_BAND }
    Mock.Over(900005)
    ok("now it is", ours() == "Wakes here", ours())
    Mock.bags = { [0] = { 900005 } }
    Mock.Fire("BAG_UPDATE_DELAYED")
    Mock.Play(2)
    ok("and the bags know of it", #BS.Synergy.bags == 1, #BS.Synergy.bags)
    -- hidden tooltips that other addons read items with
    local scanner = CreateFrame("GameTooltip", "SomeScanner", UIParent)
    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    scanner:SetHyperlink("item:" .. FOREST)
    ok("another addon's hidden tooltip is left alone", ours(scanner) == nil and scanner.count == 1, scanner.count)
    quiet(BS)
    Mock.locale = "deDE"
    BS = Mock.Boot(nil, function()
        Mock.zone, Mock.subzone = "Winterspring", ""
        Mock.tips = { [900001] = { "Band", SNOW_BAND } }
    end)
    Mock.Play(4)
    Mock.Over(900001)
    ok("another language's words aren't read", ours() == nil)
    Mock.Over(FOREST)
    ok("but the list is known there", ours() ~= nil)
    quiet(BS)
end)

case("a key held over an item", function()
    local BS = Mock.Boot(nil, function()
        Mock.named = true
        Mock.zone, Mock.subzone = "Winterspring", ""
    end)
    Mock.Play(4)
    for _, key in ipairs({ "LSHIFT", "RCTRL", "LALT" }) do
        Mock.Over(FOREST)
        Mock.Play(0.5)
        ok(key .. ": nothing before", panel() == nil)
        Mock.Hold(key)
        Mock.Play(0.5)
        ok(key .. ": the places", panel() and says(panel(), "Forest and Grassland") and says(panel(), "Elwynn Forest"))
        Mock.Release(key)
        Mock.Frame(0.016)
        ok(key .. ": gone at once with the key", panel() == nil)
    end
    Mock.Hold("LCTRL")
    Mock.Play(0.2)
    local up = panel()
    ok("at once, with a key that compares nothing", up ~= nil)
    ok("the place you're in has its color", says(up, "|cff9ec175Winterspring|r"))
    ok("a part of a raid, a dungeon's level", says(up, "The Barrow Deeps |cff80808a(in part)|r") and says(up, "Shadowfang Keep |cff80808a18|r"))
    ok("how many", says(up, BS.ItemTip.Count(BS.ItemTip.Places(BS.ITEMS[FOREST]).count)))
    -- over everything there is, and never in the pointer's way
    ok("in the highest layer", up:GetFrameStrata() == "TOOLTIP", up:GetFrameStrata())
    for _, frame in ipairs(Mock.frames) do
        local mine = frame
        while mine and mine ~= up do mine = mine.parent end
        if not mine and frame:IsVisible() and frame:GetFrameStrata() == "TOOLTIP" and frame:GetFrameLevel() >= up:GetFrameLevel() then
            ok("nothing stands over it", false, frame:GetFrameLevel())
        end
    end
    ok("clicks go through it", up.mouse == false)
    -- from item to item with the key down: a moment without a tooltip in between is no reason to go
    Mock.Away()
    Mock.Frame(0.04)
    ok("a gap between two items", panel() ~= nil)
    Mock.Over(CITY)
    Mock.Play(0.1)
    ok("the next item's places", panel() and says(panel(), "Strongholds and Cities") and not says(panel(), "Forest and Grassland"))
    ok("a town with its zone", says(panel(), "Everlook |cff80808a(Winterspring)|r"))
    Mock.Over(SNOW)
    Mock.Play(0.1)
    ok("a shorter list, and no rows left of the longer", says(panel(), "Dun Morogh") and not says(panel(), "Booty Bay") and not says(panel(), "Undercity"))
    Mock.Over(18706)
    Mock.Play(0.1)
    ok("places only it names", panel() and says(panel(), "Where it wakes") and says(panel(), "The Maul |cff80808a(Feralas)|r"))
    Mock.Over(278203)
    Mock.Play(0.3)
    ok("a night item has no places", panel() == nil)
    Mock.Over(1)
    Mock.Play(0.3)
    ok("nor has just any item", panel() == nil and ours() == nil)
    Mock.Over(FOREST)
    Mock.Play(0.3)
    ok("the key was down before the pointer came", panel() ~= nil)
    Mock.Away()
    Mock.Play(0.3)
    ok("the pointer left", panel() == nil)
    -- (away to another window with Alt+Tab: the game may never tell of the key going up)
    Mock.Over(FOREST)
    Mock.Play(0.3)
    Mock.held = {}
    Mock.Frame(0.03)
    ok("a key whose going up wasn't told", panel() == nil)
    Mock.Away()
    Mock.Play(2)
    local busy = 0
    for _, frame in ipairs(Mock.frames) do
        if frame.scripts.OnUpdate and frame:IsVisible() and frame ~= GameTooltip and frame.parent ~= BiomeSynergyMinimapButton then busy = busy + 1 end
    end
    ok("nothing of it runs without a tooltip", busy == 0, busy)
    -- another addon puts the tooltip away by hanging it on something hidden (EllesmereUI)
    local away = CreateFrame("Frame", nil, UIParent)
    away:Hide()
    Mock.Over(FOREST, nil, nil, true)
    GameTooltip:SetParent(away)
    Mock.Hold("LCTRL")
    Mock.Play(0.5)
    ok("a tooltip put away", panel() == nil)
    GameTooltip:SetParent(UIParent)
    GameTooltip:SetFrameStrata("TOOLTIP")
    Mock.Run(GameTooltip, "OnShow") -- (the game says so as it can be seen again)
    Mock.Play(0.2, 60)
    ok("and brought back, the key still down", panel() ~= nil)
    quiet(BS)
end)

case("where the panel stands", function()
    local BS = Mock.Boot(nil, function()
        Mock.named = true
        Mock.zone, Mock.subzone = "Winterspring", ""
    end)
    Mock.Play(4)
    local function inside(what)
        local l, b, r, t = Mock.Rect(panel())
        ok(what .. ": on the screen", l >= 0 and b >= 0 and r <= Mock.width and t <= Mock.height, table.concat({ l, b, r, t }, " "))
    end
    -- the game sets what you wear beside the item a moment after Shift goes down (here it's the taller one): the panel comes to
    -- its place once, and stays
    Mock.worn = SNOW
    Mock.tips[SNOW] = { "Neck", "Unique", "+14 Stamina", "+9 Intellect", "+9 Spirit", "Durability", "Requires Level 57", "Sell Price" }
    Mock.Over(FOREST, 700, 420)
    Mock.Hold("LSHIFT")
    local first, moves = nil, 0
    for _ = 1, 40 do
        Mock.Frame(0.02)
        if BiomeSynergyItemPlaces and BiomeSynergyItemPlaces:IsVisible() and BiomeSynergyItemPlaces.alpha > 0 then
            local l, _, _, t = Mock.Rect(BiomeSynergyItemPlaces)
            local at = l .. " " .. t
            moves = moves + (first and first ~= at and 1 or 0)
            first = first or at
        end
    end
    ok("with Shift: there", panel() ~= nil and ShoppingTooltip1:IsVisible())
    ok("with Shift: it doesn't jump", moves == 0, moves)
    ok("with Shift: clear of both tooltips", shared(panel(), GameTooltip) == 0 and shared(panel(), ShoppingTooltip1) == 0)
    local function steady(seconds)
        local changes, at = 0, nil
        for _ = 1, seconds * 60 do
            Mock.Frame(1 / 60)
            local l, _, _, t = Mock.Rect(BiomeSynergyItemPlaces)
            local now = BiomeSynergyItemPlaces:IsVisible() and l .. " " .. t or "gone"
            changes = changes + (at and at ~= now and 1 or 0)
            at = now
        end
        return changes
    end
    local changes = steady(2)
    ok("the game takes the comparison away and brings it back all the time: the panel stays", changes == 0, changes)
    Mock.Over(CITY, 700, 420)
    changes = steady(1)
    ok("to the next item with Shift down: one move at most", changes <= 1 and says(panel(), "Strongholds and Cities"), changes)
    Mock.Over(FOREST, 700, 420)
    Mock.Play(0.3)
    Mock.Release("LSHIFT")
    -- (in a tooltip the game doesn't make anew nothing will come beside it: no wait)
    Mock.Over(FOREST, 700, 420, true)
    ShoppingTooltip1:Hide()
    Mock.Hold("LSHIFT")
    Mock.Play(0.15, 60)
    ok("with Shift in a list of another addon: no wait", panel() ~= nil)
    Mock.Release("LSHIFT")
    Mock.tips[SNOW] = nil
    Mock.Over(FOREST, 200, 60)
    Mock.Hold("LSHIFT")
    Mock.Play(0.5)
    local _, floor = Mock.Rect(panel())
    ok("over them, where there's no room below", select(4, Mock.Rect(GameTooltip)) < floor)
    ok("and not on the word over the one you wear", shared(panel(), ShoppingTooltip1.CompareHeader) == 0)
    Mock.Release("LSHIFT")
    Mock.worn = nil
    Mock.Over(FOREST, 700, 420)
    Mock.Hold("LSHIFT")
    Mock.Play(0.45)
    ok("with Shift and nothing to compare", panel() ~= nil)
    Mock.Release("LSHIFT")
    -- a tooltip that goes with the pointer
    Mock.Over(FOREST, 300, 300, true)
    Mock.Hold("LCTRL")
    Mock.Play(0.3)
    local was = Mock.Rect(panel())
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 360)
    Mock.Play(0.1)
    ok("it goes with its tooltip", Mock.Rect(panel()) - was > 100, Mock.Rect(panel()) - was)
    Mock.Release("LCTRL")
    -- rows wider than a button: loot, a quest's rewards
    local over = 0
    math.randomseed(11)
    for _ = 1, 60 do
        local wide, high = ({ 157, 147, 134 })[math.random(3)], math.random(30, 46)
        local row = Mock.Over(({ SNOW, 18706, 284266 })[math.random(3)], math.random(0, 1366 - wide), math.random(0, 768 - high), true, wide, high)
        Mock.Hold("LALT")
        Mock.Play(0.2)
        over = over + (shared(panel(), row) > 0 and 1 or 0)
        Mock.Release("LALT")
        row:Hide()
    end
    ok("a row of loot stays in sight", over == 0, over .. " of 60")
    -- a tooltip on any side of its item, as addons set theirs
    over = 0
    for _ = 1, 120 do
        local button = Mock.Over(({ SNOW, 18706, CITY })[math.random(3)], math.random(0, 1320), math.random(0, 720), true)
        local at = ({ { "TOPLEFT", "BOTTOMRIGHT" }, { "TOPRIGHT", "BOTTOMLEFT" }, { "BOTTOM", "TOP" }, { "TOP", "BOTTOM" }, { "LEFT", "RIGHT" } })[math.random(5)]
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint(at[1], button, at[2])
        GameTooltip:Lay()
        Mock.Hold("LALT")
        Mock.Play(0.2)
        over = over + (shared(panel(), button) > 0 and 1 or 0)
        Mock.Release("LALT")
        button:Hide()
    end
    ok("an item stays in sight, on whatever side its tooltip is", over == 0, over .. " of 120")
    -- another resolution, and the tooltip where it was
    Mock.width, Mock.height = 2400, 1300
    UIParent:SetSize(2400, 1300)
    Mock.Over(CITY, 1500, 560, true)
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1000, 340)
    Mock.Hold("LCTRL")
    Mock.Play(0.3)
    inside("on a big screen")
    Mock.Release("LCTRL")
    Mock.width, Mock.height = 1366, 768
    UIParent:SetSize(1366, 768)
    Mock.Hold("LCTRL")
    Mock.Play(0.3)
    inside("on a smaller one")
    Mock.Release("LCTRL")
    -- anywhere, on screens of any size, with tooltips at any scale (on the smallest there isn't always room beside a tooltip)
    math.randomseed(5)
    local covers, hides = 0, 0
    for _ = 1, 250 do
        Mock.width, Mock.height = 1024 + math.random(0, 6) * 300, 768 + math.random(0, 3) * 150
        UIParent:SetSize(Mock.width, Mock.height)
        GameTooltip:SetScale(({ 0.8, 1, 1, 1.25 })[math.random(4)])
        Mock.worn = math.random() < 0.3 and SNOW or nil
        local button = Mock.Over(({ FOREST, SNOW, CITY, 18706 })[math.random(4)], math.random(0, Mock.width - 40), math.random(0, Mock.height - 40))
        Mock.held = {}
        Mock.Hold(Mock.worn and "LSHIFT" or "LALT")
        Mock.Play(0.5)
        inside("anywhere")
        if Mock.width > 1024 then
            covers = covers + (shared(panel(), GameTooltip) > 0 and 1 or 0)
            hides = hides + (shared(panel(), button) > 0 and 1 or 0)
        end
        Mock.Release("LSHIFT")
        Mock.Release("LALT")
        button:Hide()
    end
    ok("never on its own tooltip", covers == 0, covers .. " of 250")
    ok("never on the item", hides == 0, hides .. " of 250")
    Mock.width, Mock.height = 1366, 768
    quiet(BS)
end)

case("a fight, and an item's tooltip", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    Mock.Play(4)
    Mock.Over(FOREST)
    Mock.Hold("LSHIFT")
    Mock.Play(0.5)
    ok("before it", panel() ~= nil)
    Mock.Fight()
    Mock.Frame(0.02)
    ok("the panel leaves as it starts", panel() == nil)
    Mock.Play(0.5)
    local left, right = ours()
    ok("the tooltip says how it is, and no word of keys", left == "Wakes here" and right == "", tostring(left) .. " / " .. tostring(right))
    Mock.Release("LSHIFT")
    Mock.Hold("LSHIFT")
    Mock.Play(0.5)
    ok("a key is the fight's then", panel() == nil)
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.Play(0.5)
    ok("and after it, the places again", panel() ~= nil)
    Mock.Release("LSHIFT")
    -- a boss your group is on, though you aren't
    Mock.Enter(409, "raid", "Molten Core")
    Mock.Play(12)
    Mock.Over(FOREST)
    Mock.Hold("LCTRL")
    Mock.Play(0.3)
    ok("in a raid, nobody fighting", panel() ~= nil)
    Mock.encounter = true
    Mock.Fire("ENCOUNTER_START", 1, "Boss", 1, 5)
    Mock.Play(0.3)
    ok("a boss without you", panel() == nil)
    BiomeSynergyDB.itemPlaces = "tooltip"
    Mock.Over(FOREST)
    Mock.Play(0.1)
    ok("nor a list in the tooltip", inside(GameTooltip) == nil and select(2, ours()) == "")
    quiet(BS)
end)

case("a key held, whatever else is going on", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    Mock.Play(4)
    for _, how in ipairs({ "panel", "tooltip" }) do
        BiomeSynergyDB.itemPlaces = how
        BS.ItemTip.Apply()
        Mock.focus = ChatFrame1EditBox -- (a search box, or the chat)
        Mock.Over(FOREST, nil, nil, true)
        Mock.Hold("LCTRL")
        Mock.Play(0.2, 60)
        ok(how .. ": with a box of text in use", how == "panel" and panel() ~= nil or how == "tooltip" and inside(GameTooltip) ~= nil)
        Mock.Release("LCTRL")
        Mock.Frame(0.016)
        ok(how .. ": gone with the key", panel() == nil and inside(GameTooltip) == nil)
        Mock.focus = nil
        local function there() return how == "panel" and panel() ~= nil or how == "tooltip" and inside(GameTooltip) ~= nil end
        -- (whatever the reason the game says nothing of a key)
        Mock.held.LSHIFT = true
        Mock.Play(0.2, 60)
        ok(how .. ": a key nobody was told of", there())
        Mock.held.LSHIFT = nil
        Mock.Frame(0.016)
        ok(how .. ": and gone with it", not there())
        -- (the pointer rests on the item for a minute, then a key)
        Mock.Play(60, 20)
        Mock.held.LCTRL = true
        Mock.Play(0.2, 60)
        ok(how .. ": after a long rest", there())
        Mock.held.LCTRL = nil
        Mock.Frame(0.016)
        -- (the game can't say yet which item it is, and a moment later it can)
        GameTooltip.GetPrimaryTooltipData = function() return nil end
        Mock.held.LCTRL = true
        Mock.Play(0.5, 60)
        ok(how .. ": not known yet which item", not there())
        GameTooltip.GetPrimaryTooltipData = nil
        Mock.Play(0.2, 60)
        ok(how .. ": and now it is", there())
        Mock.held.LCTRL = nil
        Mock.Frame(0.016)
        -- (a fight comes and goes over it)
        Mock.Fight()
        Mock.Play(1, 60)
        Mock.combat = false
        Mock.Fire("PLAYER_REGEN_ENABLED")
        Mock.held.LCTRL = true
        Mock.Play(0.2, 60)
        ok(how .. ": after a fight, on the same item", there())
        Mock.held.LCTRL = nil
        Mock.Frame(0.016)
    end
    quiet(BS)
end)

case("the places inside the tooltip", function()
    local BS = Mock.Boot({ itemPlaces = "tooltip" }, function()
        Mock.named = true
        Mock.zone, Mock.subzone = "Winterspring", ""
    end)
    Mock.Play(4)
    -- in every tooltip the same: a bag's, that the game makes anew by itself; one it doesn't (another addon's Dungeon Journal);
    -- a link's window, with the pointer somewhere else
    local ways = {
        ["a bag"] = function(item) Mock.Over(item) return GameTooltip end,
        ["a list of another addon"] = function(item) Mock.Over(item, nil, nil, true) return GameTooltip end,
        ["a link's window"] = function(item) Mock.Away() Mock.Link(item) return ItemRefTooltip end,
    }
    for where, open in pairs(ways) do
        local tip = open(FOREST)
        Mock.Play(0.5)
        local lines, wide, high = tip.count, tip:GetWidth(), tip:GetHeight()
        ok(where .. ": nothing before", inside(tip) == nil)
        for _, key in ipairs({ "LSHIFT", "LCTRL", "RALT" }) do
            Mock.Hold(key)
            Mock.Frame(0.016)
            ok(where .. ", " .. key .. ": there in the next frame", inside(tip) and inside(tip):find("Raids", 1, true) and inside(tip):find("Elwynn Forest", 1, true))
            local missing, crowded = 0, nil
            for _ = 1, 60 do
                Mock.Frame(0.016)
                missing = missing + (inside(tip) and tip:GetHeight() > high + 50 and 0 or 1)
                crowded = crowded or Mock.Crowded(tip)[1]
            end
            ok(where .. ", " .. key .. ": it never blinks while the key is down", missing == 0, missing .. " of 60 frames")
            ok(where .. ", " .. key .. ": everything in its place", crowded == nil, crowded)
            ok(where .. ", " .. key .. ": as wide as it was, and no lines of ours in it", tip:GetWidth() == wide and tip.count == lines, tip:GetWidth() - wide)
            Mock.Release(key)
            Mock.Frame(0.016)
            ok(where .. ", " .. key .. ": gone at once with the key", inside(tip) == nil and math.abs(tip:GetHeight() - high) < 0.01, tip:GetHeight() - high)
            Mock.Play(0.3)
            ok(where .. ", " .. key .. ": and stays gone", inside(tip) == nil and math.abs(tip:GetHeight() - high) < 0.01, tip:GetHeight() - high)
        end
        ok(where .. ": the game's own padding is as it was", select(1, tip:GetPadding()) == (tip == ItemRefTooltip and 16 or 0) and select(2, tip:GetPadding()) == 0)
        -- another item, with the key down
        Mock.Hold("LALT")
        Mock.Play(0.1)
        open(CITY)
        Mock.Frame(0.016)
        ok(where .. ": another item's places", inside(tip) and inside(tip):find("Orgrimmar", 1, true) and not inside(tip):find("Elwynn", 1, true))
        open(278203)
        Mock.Frame(0.016)
        ok(where .. ": a night item has none", inside(tip) == nil and select(2, tip:GetPadding()) == 0)
        Mock.Release("LALT")
        tip:Hide()
    end
    ok("no panel in all this", BiomeSynergyItemPlaces == nil)
    -- (the game makes a bag's tooltip anew five times a second, and clears its padding: whoever looks right then sees them too)
    Mock.Over(FOREST)
    local low = GameTooltip:GetHeight()
    Mock.Hold("LSHIFT")
    Mock.Play(0.1)
    GameTooltip.owner:UpdateTooltip()
    ok("the very moment a tooltip is made anew", inside(GameTooltip) ~= nil and GameTooltip:GetHeight() > low + 50, GameTooltip:GetHeight() - low)
    -- (and a game that hasn't measured the tooltip yet as it says it shows)
    local words, show = inside(GameTooltip), GameTooltip.Show
    function GameTooltip:Show()
        self.GetWidth = function() return 0 end
        show(self)
        self.GetWidth = nil
    end
    local written = Mock.texts
    GameTooltip.owner:UpdateTooltip()
    ok("not measured yet: they stay as they were", inside(GameTooltip) == words and GameTooltip:GetHeight() > low + 50 and Mock.texts - written < 40,
        Mock.texts - written)
    Mock.Away()
    Mock.Over(CITY)
    ok("not measured yet, and another item: not a word in a wrong shape", inside(GameTooltip) == nil)
    Mock.Frame(0.016)
    ok("but in the next frame", inside(GameTooltip) and inside(GameTooltip):find("Orgrimmar", 1, true))
    GameTooltip.Show = show
    Mock.Release("LSHIFT")
    -- (an addon that shows the tooltip while the others still put their lines in: it's narrower then than it will be)
    Mock.tips[FOREST] = { "Trinket", "Equip: +14 Attack Power. Tripled in woods." }
    table.insert(Mock.tooltipCalls, 1, function(tip)
        tip:AddLine("Item ID: 1")
        tip:Show()
    end)
    Mock.Over(FOREST)
    Mock.Hold("LSHIFT")
    Mock.Play(0.1)
    words, low = inside(GameTooltip), GameTooltip:GetHeight()
    GameTooltip.owner:UpdateTooltip()
    ok("shown too early by another addon: the list keeps its shape", inside(GameTooltip) == words and GameTooltip:GetHeight() == low, GameTooltip:GetHeight() - low)
    table.remove(Mock.tooltipCalls, 1)
    Mock.tips[FOREST] = nil
    -- (an addon that shows a tooltip again as it hears of its new size: the Dungeon Journal's strip of a set's pieces)
    Mock.Release("LSHIFT")
    Mock.Over(FOREST, nil, nil, true)
    low = GameTooltip:GetHeight()
    local listens = true
    GameTooltip:HookScript("OnSizeChanged", function(self) if listens then self:Show() end end)
    Mock.Hold("LSHIFT")
    Mock.Play(0.1)
    local grown = GameTooltip:GetHeight()
    Mock.Play(0.5)
    ok("shown again as it grows: grown once", inside(GameTooltip) and grown > low + 50 and GameTooltip:GetHeight() == grown and Mock.Crowded(GameTooltip)[1] == nil,
        GameTooltip:GetHeight() - low)
    Mock.Release("LSHIFT")
    Mock.Frame(0.016)
    ok("and back to what it was", math.abs(GameTooltip:GetHeight() - low) < 0.01, GameTooltip:GetHeight() - low)
    listens = false
    -- (its padding cleared while it shows, by the game or by an addon)
    Mock.Hold("LSHIFT")
    Mock.Play(0.1)
    GameTooltip:ClearPadding()
    Mock.Frame(0.016)
    ok("cleared under our hands: put back", GameTooltip:GetHeight() == grown and Mock.Crowded(GameTooltip)[1] == nil, GameTooltip:GetHeight() - low)
    Mock.Release("LSHIFT")
    -- (the same tooltip, and you've gone to another place meanwhile)
    Mock.Travel("Elwynn Forest")
    Mock.Play(3)
    Mock.Hold("LSHIFT")
    Mock.Play(0.1)
    ok("another place: it's the one in color now", inside(GameTooltip):find("Elwynn Forest|r", 1, true) and not inside(GameTooltip):find("Winterspring|r", 1, true))
    Mock.Release("LSHIFT")
    Mock.Travel("Winterspring")
    Mock.Play(3)
    Mock.Over(FOREST)
    Mock.Hold("LSHIFT")
    Mock.Play(0.1)
    -- (from an item to a nameplate: in a tooltip that hangs on one the game refuses whatever an addon asks of its frames)
    local block
    for _, child in ipairs(GameTooltip.children) do block = child.text and child or block end
    GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    for _, what in ipairs({ "Hide", "Show", "SetPoint", "SetFrameLevel", "IsVisible", "IsShown" }) do
        block[what] = function() error("forbidden") end
    end
    GameTooltip:SetText("Some nameplate")
    GameTooltip:Show()
    Mock.Play(0.3)
    for _, what in ipairs({ "Hide", "Show", "SetPoint", "SetFrameLevel", "IsVisible", "IsShown" }) do block[what] = nil end
    ok("a nameplate's tooltip: nothing of ours in it", inside(GameTooltip) == nil)
    Mock.Over(FOREST)
    Mock.Frame(0.016)
    ok("and back on an item it still works", inside(GameTooltip) ~= nil)
    Mock.Release("LSHIFT")
    -- a link's window open, and the pointer on an item: each has its own
    Mock.Link(CITY)
    Mock.Over(FOREST)
    Mock.Hold("LSHIFT")
    Mock.Play(0.1)
    ok("two tooltips, each with its own", inside(ItemRefTooltip):find("Orgrimmar", 1, true) and inside(GameTooltip):find("Elwynn", 1, true))
    Mock.Fight()
    Mock.Frame(0.016)
    ok("a fight takes both away", inside(ItemRefTooltip) == nil and inside(GameTooltip) == nil and select(2, ItemRefTooltip:GetPadding()) == 0)
    Mock.combat = false
    Mock.Fire("PLAYER_REGEN_ENABLED")
    Mock.Release("LSHIFT")
    -- (padding that isn't ours stays: the game has things of its own at a tooltip's foot)
    Mock.Over(FOREST, nil, nil, true)
    GameTooltip:SetPadding(0, 30)
    local high = GameTooltip:GetHeight()
    Mock.Hold("LCTRL")
    Mock.Play(0.1)
    ok("over what stands at its foot already", inside(GameTooltip) and GameTooltip:GetHeight() > high + 50)
    Mock.Release("LCTRL")
    Mock.Frame(0.016)
    ok("which keeps its room", select(2, GameTooltip:GetPadding()) == 30 and math.abs(GameTooltip:GetHeight() - high) < 0.01, select(2, GameTooltip:GetPadding()))
    -- a tooltip that keeps its padding to itself, or lets nobody change it
    local get, set = GameTooltip.GetPadding, GameTooltip.SetPadding
    Mock.Over(FOREST, nil, nil, true)
    GameTooltip.SetPadding = function() error("forbidden") end
    Mock.Hold("LCTRL")
    Mock.Play(0.1)
    ok("one that can't be grown", inside(GameTooltip) == nil)
    Mock.Release("LCTRL")
    GameTooltip.SetPadding, GameTooltip.GetPadding = set, function() return Mock.SECRET, Mock.SECRET, Mock.SECRET, Mock.SECRET end
    Mock.Hold("LCTRL")
    Mock.Play(0.1)
    ok("one whose padding is a secret", inside(GameTooltip) == nil)
    GameTooltip.GetPadding = get
    quiet(BS)
end)

case("nothing in tooltips, if so chosen", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    Mock.Play(4)
    BS.Settings.Toggle()
    Mock.Play(4)
    local chosen = {}
    for _, frame in ipairs(Mock.frames) do
        for _, button in ipairs(frame.buttons or {}) do
            if button.spec.sketch then chosen[button.spec.sketch] = button end
        end
    end
    ok("our panel at first", chosen.tipPanel.mark.shown and not chosen.tipOff.mark.shown and BiomeSynergyDB.itemPlaces == "panel")
    Mock.Over(FOREST)
    Mock.Hold("LSHIFT")
    Mock.Play(0.5)
    ok("over the game's Options too", panel() ~= nil)
    chosen.tipOff:Click()
    Mock.Frame(0.016)
    ok("switched off with a key down", panel() == nil and BiomeSynergyDB.itemPlaces == "off")
    Mock.Play(0.5)
    ok("the tooltip is the game's own", ours() == nil and panel() == nil)
    local busy = 0
    for _, frame in ipairs(Mock.frames) do
        if frame.scripts.OnUpdate and not frame.kind:find("Tooltip") and not frame.parent and frame:IsVisible() then busy = busy + 1 end
    end
    ok("and nothing of it runs", busy == 0, busy)
    chosen.tipInside:Click()
    Mock.Play(0.5)
    ok("inside the tooltip", inside(GameTooltip) ~= nil and panel() == nil)
    BS.ResetSettings()
    Mock.Play(0.5)
    ok("back to its default", BiomeSynergyDB.itemPlaces == "panel" and panel() ~= nil)
    quiet(BS)
end)

case("a link's window", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    Mock.Play(4)
    Mock.Link(CITY)
    local left, right = ours(ItemRefTooltip)
    ok("it says how it is", left == "Resting here" and right:find("^Hold Shift, Ctrl or Alt: ") ~= nil, left)
    Mock.Hold("LSHIFT")
    Mock.Play(0.17, 60)
    ok("a key, wherever the pointer is", panel() and says(panel(), "Strongholds and Cities"))
    ok("beside it, not on it", shared(panel(), ItemRefTooltip) == 0)
    Mock.Release("LSHIFT")
    Mock.Frame(0.016)
    ok("gone with the key", panel() == nil)
    -- with the pointer on it the game compares there too, a moment after Shift goes down
    Mock.worn, Mock.hover = SNOW, ItemRefTooltip
    ItemRefTooltip.due = 0.15
    Mock.Hold("LSHIFT")
    local first, moves = nil, 0
    for _ = 1, 40 do
        Mock.Frame(0.016)
        if BiomeSynergyItemPlaces:IsVisible() and BiomeSynergyItemPlaces.alpha > 0 then
            local l, _, _, t = Mock.Rect(BiomeSynergyItemPlaces)
            moves = moves + (first and first ~= l .. " " .. t and 1 or 0)
            first = first or l .. " " .. t
        end
    end
    ok("with the pointer on it: there, and it doesn't jump", panel() ~= nil and moves == 0 and ItemRefShoppingTooltip1:IsVisible(), moves)
    ok("and clear of what's compared", shared(panel(), ItemRefShoppingTooltip1) == 0)
    Mock.Release("LSHIFT")
    Mock.worn = nil
    Mock.Over(FOREST)
    Mock.Hold("LCTRL")
    Mock.Play(0.2)
    ok("the pointer on an item, the window still open: the item's", panel() and says(panel(), "Forest and Grassland"))
    ok("by the item's tooltip", shared(panel(), GameTooltip) == 0)
    Mock.Away()
    Mock.Play(0.2)
    ok("the pointer gone: the window's again", panel() and says(panel(), "Strongholds and Cities"))
    ItemRefTooltip:Hide()
    Mock.Play(0.2)
    ok("the window closed", panel() == nil)
    quiet(BS)
end)

case("a tooltip the game keeps to itself", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    Mock.Play(4)
    Mock.secretItem = true
    Mock.Over(FOREST)
    Mock.Hold("LCTRL")
    Mock.Play(0.5)
    ok("which item it is", ours() == nil and panel() == nil)
    Mock.secretItem = false
    Mock.Over(FOREST)
    GameTooltip.secretRect = true
    Mock.Play(0.5)
    ok("where it is", ours() ~= nil and panel() == nil)
    GameTooltip.secretRect = nil
    Mock.Release("LCTRL")
    Mock.Hold("LCTRL")
    Mock.Play(0.5)
    ok("told again", panel() ~= nil)
    -- (a secret answer can't even be tested, in the game: whoever asks takes it for a no)
    local function Secret() return Mock.SECRET end
    Mock.Release("LCTRL")
    ShoppingTooltip1.IsVisible, ShoppingTooltip1.CompareHeader.IsShown = Secret, Secret
    Mock.Hold("LCTRL")
    Mock.Play(0.5)
    ok("whether another stands beside it", panel() ~= nil)
    ShoppingTooltip1.IsVisible, ShoppingTooltip1.CompareHeader.IsShown = nil, nil
    GameTooltip.IsVisible = Secret
    Mock.Play(0.5)
    ok("whether it's there at all", panel() == nil)
    GameTooltip.IsVisible = nil
    Mock.Away()
    Mock.Link(CITY)
    ItemRefTooltip.IsVisible = Secret
    Mock.Play(0.5)
    ok("whether a link's window is open", panel() == nil)
    ItemRefTooltip.IsVisible = nil
    quiet(BS)
    -- a client without the game's way to add lines: nothing of it, and nothing broken
    BS = Mock.Boot(nil, function()
        TooltipDataProcessor = nil
        Mock.zone, Mock.subzone = "Winterspring", ""
    end)
    Mock.Play(4)
    Mock.Over(FOREST)
    Mock.Hold("LCTRL")
    Mock.Play(0.5)
    ok("a client without it", ours() == nil and panel() == nil)
    quiet(BS)
end)

case("a mistake in the panel", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    Mock.Play(4)
    BS.Scene.New = function() error("broken") end
    Mock.Over(FOREST)
    for _ = 1, 3 do
        Mock.Hold("LCTRL")
        Mock.Play(1)
        Mock.Release("LCTRL")
    end
    ok("said once, and that's it", #BS.errors == 1 and BS.errors[1].count == 1, #BS.errors .. " " .. (BS.errors[1] and BS.errors[1].count or 0))
    ok("the tooltip goes on", ours() == "Wakes here", ours())
end)

case("every item, and where it wakes", function()
    Mock.locale = "enUS"
    for _, language in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
        Mock.locale = language
        local BS = Mock.Boot(nil, function() Mock.named = true Mock.zone, Mock.subzone = Mock.NAMES[language][618], "" end)
        Mock.Play(4)
        local answers, seen = {}, {}
        for _, data in pairs(BS.ITEMS) do answers[data.place or data.when] = data end
        for _, data in ipairs(BS.SETS) do answers[data.when] = data end
        for key, data in pairs(answers) do
            local list = BS.ItemTip.Places(data)
            local count = 0
            for _, group in ipairs(list) do
                local names = {}
                ok(language .. ", " .. key .. ": a heading", type(group.heading) == "string" and group.heading ~= "")
                for _, place in ipairs(group) do
                    count = count + 1
                    seen[place.id] = true
                    if names[place.name] or place.name:find("[%(%)]") or place.name:find("^Area %d") then
                        ok(language .. ", " .. key .. ": a name twice, or none", false, place.name)
                    end
                    names[place.name] = true
                end
            end
            local waits = key == "night" or key == "day" or key == "water"
            ok(language .. ", " .. key .. ": as many as it says", count == list.count and (waits and count == 0 or not waits and count > 0), count)
        end
        -- (between the names stands the game's own mark: Chinese has its own)
        local mark = ({ zhCN = "\227\128\129", zhTW = "\239\188\140" })[language]
        Mock.Over(FOREST)
        Mock.Hold("LCTRL")
        Mock.Play(0.3)
        local words = table.concat(texts(panel()), "\n")
        ok(language .. ": the mark between names", words:find(mark or ",  ", 1, true) ~= nil and (not mark or not words:find(", ", 1, true)))
        Mock.Release("LCTRL")
        if language == "enUS" then
            -- (some that a player would miss at once)
            local function has(when, name, more)
                for _, group in ipairs(BS.ItemTip.Places({ when = when })) do
                    for _, place in ipairs(group) do
                        if place.name == name then return more == nil or place.level == more or place.home == more or place.part == more end
                    end
                end
                return false
            end
            ok("snow in Winterspring, Dun Morogh, Alterac Valley", has("snow", "Winterspring") and has("snow", "Dun Morogh") and has("snow", "Alterac Valley"))
            ok("the city of Orgrimmar, and Booty Bay in its vale", has("city", "Orgrimmar") and has("city", "Booty Bay", "Stranglethorn Vale"))
            ok("but not the vale itself", not has("city", "Stranglethorn Vale"))
            ok("nor a town where its whole zone wakes it", has("forest", "Winterspring") and not has("forest", "Everlook") and not has("city forest", "Everlook"))
            ok("the Deadmines, from 16", has("cave", "The Deadmines", 16))
            ok("fire in Molten Core and Blackrock Depths", has("volcanic", "Molten Core") and has("volcanic", "Blackrock Depths", 48))
            ok("a part of a raid", has("snow", "Hyjal Summit", true) and has("forest", "Hyjal Summit", false))
            ok("lands nobody can enter aren't there", not has("haunted", "Gilneas") and not has("haunted", "Ruins of Gilneas"))
            for key, group in pairs(BS.WORLD) do
                for _, area in ipairs(group) do
                    ok("a place of the world with no biome at all", BS.AREAS[area] ~= nil or key == "kalimdor", area)
                end
            end
        end
        quiet(BS)
    end
end)

case("how many places, in every language", function()
    local ONE, FEW, MANY = 1, 2, 3
    local forms = { [1] = ONE, [2] = FEW, [3] = FEW, [4] = FEW, [5] = MANY, [10] = MANY, [11] = MANY, [12] = MANY, [14] = MANY, [20] = MANY,
        [21] = ONE, [23] = FEW, [25] = MANY, [44] = FEW, [101] = ONE, [104] = FEW, [111] = MANY, [112] = MANY }
    for language, words in pairs({ enUS = { "place", "places", "places" }, ruRU = { "место", "места", "мест" }, ukUA = { "місце", "місця", "місць" },
        deDE = { "Ort", "Orte", "Orte" } }) do
        local BS = Mock.Boot({ language = language })
        for count, form in pairs(forms) do
            if language == "enUS" or language == "deDE" then form = count == 1 and ONE or MANY end
            ok(language .. ", " .. count, BS.ItemTip.Count(count) == count .. " " .. words[form], BS.ItemTip.Count(count))
        end
    end
end)

case("the panel makes no garbage", function()
    local BS = Mock.Boot(nil, function() Mock.zone, Mock.subzone = "Winterspring", "" end)
    Mock.Play(4)
    BiomeSynergyMinimapButton:Hide()
    Mock.Over(FOREST, 700, 300, true) -- (one the game doesn't make anew: that makes garbage of its own)
    Mock.Hold("LCTRL")
    Mock.Play(2, 60)
    ok("it's up", panel() ~= nil)
    for _, frame in ipairs({ GameTooltip, GameTooltip.owner, UIParent }) do -- (the mock's own way to find an edge makes tables)
        local left, bottom, width, height = frame:GetRect()
        function frame:GetRect() return left, bottom, width, height end
    end
    local wide, high = panel():GetWidth(), panel():GetHeight()
    function BiomeSynergyItemPlaces:GetWidth() return wide end
    function BiomeSynergyItemPlaces:GetHeight() return high end
    local count, most = littered(120)
    -- (once in ten seconds the addon looks at the hour)
    ok("a second frame like the first", count <= 1, count .. " of 120 frames, " .. most .. " bytes at most")
    quiet(BS)
end)
