-- Things that go wrong only sometimes: each case in a world of its own. All of them run, and every failure is listed
-- in EDGE.failed (python suite.py runs them beside addon_smoke.lua).
EDGE = { passed = 0, failed = {} }

local going -- the case's name

local function ok(what, good, got)
    if good then
        EDGE.passed = EDGE.passed + 1
    else
        EDGE.failed[#EDGE.failed + 1] = going .. ": " .. what .. (got ~= nil and " (got " .. tostring(got) .. ")" or "")
    end
end

local function case(name, run)
    going = name
    Mock.pace, Mock.width = nil, 1366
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
    local BS = Mock.Boot({ cinema = true, hideUI = true }, function() Mock.zone = "Tanaris" end)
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
    local BS = Mock.Boot({ hideUI = true }, function() Mock.zone = "Tanaris" end)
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
    local BS = Mock.Boot({ cinema = true, hideUI = true, cardTime = 14 }, function() Mock.zone = "Tanaris" end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(2)
    Mock.focus = UIParent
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
    local BS = Mock.Boot({ cinema = true, hideUI = true }, function() Mock.zone = "Tanaris" end)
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
    local BS = Mock.Boot({ cinema = true, hideUI = true }, function() Mock.zone = "Tanaris" end)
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
    local BS = Mock.Boot({ cinema = true, hideUI = true, placeAccent = false, accentColor = { r = 1, g = 0, b = 0 }, showMinimap = false,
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
