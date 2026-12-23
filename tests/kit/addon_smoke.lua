-- The addon's own test: it boots on mock_wow.lua and is played as a player would. python suite.py
local passed = 0
MEDIA_SOUNDS = {}
local function check(what, ok, got)
    if not ok then error("FAIL: " .. what .. (got ~= nil and " (got " .. tostring(got) .. ")" or ""), 2) end
    passed = passed + 1
end
local function clean(BS)
    check("no errors caught", #BS.errors == 0, BS.errors[1] and BS.errors[1].label .. ": " .. BS.errors[1].message)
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

-- login: quiet, as the player knows where they are
local BS = Mock.Boot(nil, function() Mock.gear = { [13] = 19120 } end)
Mock.Play(4)
check("no card at login", not BS.Card.IsUp() and BS.Place.now.biomes.forest and #Mock.sounds == 0)
check("the card's layer is the game's zone text's", BiomeSynergyCard.strata == "LOW")
Mock.Travel("Duskwood")
Mock.Play(3)
check("but on the way", BS.Card.IsUp() and says(BiomeSynergyCard, "Duskwood"))
Mock.Play(12)
EventRegistry:TriggerEvent("EditMode.Enter")
Mock.Play(1)
check("edit mode: the card as it shows", BS.Card.IsUp() and says(BiomeSynergyCard, "Drag it") and BiomeSynergyCard.mouse and BiomeSynergyCard.strata == "DIALOG")
check("the game's has its own bar", not BiomeSynergyEditBar:IsShown())
Mock.Play(20)
check("it waits there", BS.Card.IsUp())
EventRegistry:TriggerEvent("EditMode.Exit")
Mock.Play(3)
check("and goes when edit mode closes", not BS.Card.IsUp() and BiomeSynergyCard.strata == "LOW")
clean(BS)

-- with the card at login, as before
BS = Mock.Boot({ atLogin = true }, function()
    Mock.gear = { [2] = 278611, [13] = 19120, [8] = 279488, [6] = 7052 }
    Mock.items = { [278611] = { "Icefang", 4 }, [19120] = { "Rune", 3 } }
end)
Mock.Play(4)
check("card shown at login", BS.Card.IsUp())
check("zone named", says(BiomeSynergyCard, "Elwynn Forest"))
check("biome named", says(BiomeSynergyCard, "Forest and Grassland"))
check("item and full number", says(BiomeSynergyCard, "Rune") and says(BiomeSynergyCard, "+42|r Attack Power"))
check("the asleep one isn't there", not says(BiomeSynergyCard, "Icefang"))
check("game's text put away", ZoneTextFrame.parent ~= UIParent and SubZoneTextFrame.parent ~= UIParent)
check("the place's sound, then the gear's", #Mock.sounds == 2 and Mock.sounds[1]:find("Forest.ogg", 1, true) and Mock.sounds[2]:find("Chime.ogg", 1, true),
    table.concat(Mock.sounds, " "))
check("the picture by default", BiomeSynergyDB.cardAlpha == 0.9)
Mock.Play(8)
check("card gone", not BS.Card.IsUp() and not BiomeSynergyCard.shown)
check("small places named by the game again", SubZoneTextFrame.parent == UIParent)

-- a part of the zone without a biome of its own: nothing
Mock.subzone = "Lion's Pride Inn"
Mock.Fire("ZONE_CHANGED")
Mock.Play(1)
check("no card for a small place", not BS.Card.IsUp())

-- to the snow
Mock.Travel("Winterspring")
Mock.Fire("ZONE_CHANGED")
Mock.Play(4)
check("snow wakes its item", says(BiomeSynergyCard, "Icefang") and says(BiomeSynergyCard, "The frost wakes your gear"))
check("biomes joined", BS.Place.now.biomes.snow and BS.Place.now.biomes.mountain)
Mock.Travel("Winterspring", "Everlook")
Mock.Play(4)
check("a town of its own", says(BiomeSynergyCard, "Everlook") and BS.Place.now.biomes.city and BS.Place.now.biomes.snow)
Mock.Play(12)

-- the clock, with night gear on
Mock.hour, Mock.minute = 21, 0
Mock.Play(13, 10)
check("nightfall shown", BS.Card.IsUp() and BS.Place.now.night)
check("night item", says(BiomeSynergyCard, "The night wakes your gear"))
Mock.Play(14)
check("until day", BS.Place.UntilTurn() == 510, BS.Place.UntilTurn())
Mock.hour, Mock.minute = 3, 0
check("after midnight", BS.Place.UntilTurn() == 150 and BS.Place.IsNight(), BS.Place.UntilTurn())
Mock.hour = 14
Mock.Play(12, 10)
check("by day", BS.Place.UntilTurn() == 420, BS.Place.UntilTurn())
Mock.Play(12)

-- swimming: a hop doesn't count, a swim does
Mock.swim = true
Mock.Play(0.6)
Mock.swim = false
Mock.Play(3)
check("a hop isn't a swim", not BS.Card.IsUp() and BS.Place.now.water == 0)
Mock.swim = true
Mock.Play(2.5)
check("a swim is", says(BiomeSynergyCard, "Into the water") and BS.Place.now.water == 1)
Mock.under = true
Mock.Play(2)
check("under water", BS.Place.now.water == 2)
Mock.swim, Mock.under = false, false
Mock.Play(14)
-- in a fight in a dungeon: the gear knows, no card
Mock.combat, Mock.instance = true, "party"
Mock.swim = true
Mock.Play(2.5)
check("in a fight in a dungeon: the water counts, quietly", BS.Place.now.water == 1 and not BS.Card.IsUp())
Mock.combat, Mock.instance = false, nil
Mock.swim = false
Mock.Play(14)
-- lava swims as water does: in a volcanic place, water only once it takes your breath
local home = Mock.zone
Mock.Travel("Burning Steppes")
Mock.Play(14)
Mock.swim = true
Mock.Play(3)
check("lava isn't water", BS.Place.now.water == 0 and not says(BiomeSynergyCard, "Into the water"), BS.Place.now.water)
Mock.under = true
Mock.Fire("MIRROR_TIMER_START", "BREATH", 30000, 30000, -1, false, "Breath")
Mock.Play(2)
check("water there takes your breath", BS.Place.now.water == 2)
Mock.swim, Mock.under = false, false
Mock.Play(3)
Mock.swim = true
Mock.Play(3)
check("and the next swim starts over", BS.Place.now.water == 0)
Mock.swim = false
Mock.Play(14)
Mock.Travel(home)
Mock.Play(14)
clean(BS)

-- without matching gear, conditions stay quiet
Mock.gear = { [13] = 19120 }
Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 6)
Mock.Play(1)
Mock.swim = true
Mock.Play(3)
check("no gear, no water card", not BS.Card.IsUp() and BS.Place.now.water == 1)
Mock.swim = false
Mock.hour = 22
Mock.Play(13, 10)
check("no gear, no night card", not BS.Card.IsUp() and BS.Place.now.night)
BiomeSynergyDB.time = "always"
Mock.hour = 12
Mock.Play(12, 10)
check("always: a card", BS.Card.IsUp())
Mock.Play(12)

-- putting on gear that's awake here
Mock.gear = { [13] = 19120, [2] = 278611 }
Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 2)
Mock.Play(3)
check("put on: shown", says(BiomeSynergyCard, "Icefang"))
Mock.Play(12)

-- a fight outdoors: the card, as asked at first; in a dungeon or a raid never; off: never
Mock.combat = true
Mock.Travel("Duskwood")
Mock.Play(2)
check("a fight outdoors: the card", BS.Card.IsUp())
Mock.Play(14)
for _, kind in ipairs({ "party", "raid" }) do
    Mock.instance = kind
    Mock.Travel(kind == "party" and "Tanaris" or "Duskwood")
    Mock.Play(2)
    check("a fight in a " .. kind .. ": quiet", not BS.Card.IsUp())
end
Mock.instance = nil
BiomeSynergyDB.fights = false
Mock.Travel("Tanaris")
Mock.Play(2)
check("turned off: quiet outdoors too", not BS.Card.IsUp())
Mock.Travel("Duskwood")
Mock.Play(2)
check("but the place is known", BS.Place.now.biomes.haunted)
BiomeSynergyDB.fights = true
Mock.combat = false
Mock.Fire("PLAYER_REGEN_ENABLED")
Mock.Play(14)
-- a card on the screen as a fight starts: it leaves at once in a dungeon or a raid, stays outdoors
Mock.instance = "raid"
Mock.Travel("Tanaris")
Mock.Play(2)
check("a card in a raid between pulls", BS.Card.IsUp())
Mock.Fight()
Mock.Play(1.3)
check("the pull sends it away", not BiomeSynergyCard:IsShown())
Mock.combat = false
Mock.Fire("PLAYER_REGEN_ENABLED")
-- a boss your group is on while you aren't in the fight yourself (dead, not there yet)
Mock.Travel("Duskwood")
Mock.Play(2)
check("between pulls again", BS.Card.IsUp())
Mock.encounter = true
Mock.Fire("ENCOUNTER_START", 1, "Boss", 1, 40)
Mock.Play(1.3)
check("a boss without you: it leaves too", not BiomeSynergyCard:IsShown())
Mock.Travel("Tanaris")
Mock.Play(2)
check("and none comes", not BS.Card.IsUp())
Mock.encounter, Mock.instance = false, nil
Mock.Travel("Duskwood")
Mock.Play(2)
Mock.Fight()
Mock.Play(1.3)
check("outdoors it stays", BS.Card.IsUp())
Mock.combat = false
Mock.Fire("PLAYER_REGEN_ENABLED")
Mock.Play(14)
clean(BS)

-- the place's own buffs and debuffs; not casts, not other players', not secrets
Mock.Travel("Tanaris")
Mock.Play(1)
Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 555)
Mock.Fire("UNIT_AURA", "player", { addedAuras = {
    { spellId = 700, name = "Scorching Sun", icon = 1, isHarmful = true }, { spellId = 555, name = "My Own Buff", icon = 1, sourceUnit = "player" },
    { spellId = 701, name = "Friend's Gift", icon = 1, sourceUnit = "party1" }, { spellId = Mock.SECRET, name = Mock.SECRET, icon = 1 } } })
Mock.Play(3)
check("debuff shown", says(BiomeSynergyCard, "Scorching Sun"))
check("own cast and a friend's aren't", not says(BiomeSynergyCard, "My Own Buff") and not says(BiomeSynergyCard, "Friend's Gift"))
Mock.Play(12)
check("auras let go", next(Mock.events.UNIT_AURA or {}) == nil)

-- a buff seen on you wakes its item, whatever the tables say
Mock.auras[1308511] = true
Mock.Travel("Badlands")
Mock.Play(3)
check("proof", says(BiomeSynergyCard, "Icefang"))
Mock.auras = {}
Mock.Play(12)

-- names the game keeps secret, and none at all
Mock.zone = Mock.SECRET
Mock.Fire("ZONE_CHANGED_NEW_AREA")
Mock.Play(1)
Mock.zone = nil
Mock.Fire("ZONE_CHANGED_NEW_AREA")
Mock.Play(1)
clean(BS)

-- every biome into every other, with changes in mid-flight, night and water thrown in
local keys = {}
for _, biome in ipairs(BS.Place.BIOMES) do keys[#keys + 1] = biome end
for _, set in ipairs({ "strip", "mini" }) do
    local scene = BS.Scene.New(UIParent, { width = 900, height = 120, mask = "Veil", parts = set, density = 0.3 })
    scene:SetLook({}, false, 0, true)
    math.randomseed(7)
    for round = 1, 260 do
        local look = { [keys[math.random(#keys)]] = true }
        if math.random() < 0.6 then look[keys[math.random(#keys)]] = true end
        scene:SetLook(look, math.random() < 0.4, math.random() < 0.3 and math.random(2) or 0, math.random() < 0.05)
        for _ = 1, math.random(1, 25) do scene:Step(0.1) end
    end
    scene:SetLook({ forest = true }, false, 0)
    for _ = 1, 100 do scene:Step(0.1) end
    for _, part in ipairs(scene.parts) do
        local want = part.def.want(scene.look) and true or false
        check(part.def.file .. " at rest in " .. set, part.shown == want and (not want or (part.ox == 0 and part.oy == 0 and part.oa == 1)))
        check(part.def.file .. " texture as told", not part.texture or part.texture.shown == want)
    end
    check("dry again", not scene.water.shown)
end

-- what a frame costs: no garbage, few calls
local scene = BS.Scene.New(UIParent, { width = 900, height = 120, mask = "Veil" })
scene:SetLook({ mountain = true, snow = true, forest = true }, true, 1, true)
for _ = 1, 100 do scene:Step(0.033) end
collectgarbage()
collectgarbage("stop")
local before, calls = collectgarbage("count"), Mock.calls
for _ = 1, 1000 do scene:Step(0.0166) end
local garbage, asked = (collectgarbage("count") - before) * 1024 / 1000, (Mock.calls - calls) / 1000
collectgarbage("restart")
-- (Lua's own lists may grow by 2 KB once meanwhile; the smallest table every frame would be 40 bytes a frame)
check("no garbage in a frame", garbage < 4, garbage)
print(string.format("a frame of snow, night and water: %.2f bytes of garbage, %.0f moves", garbage, asked))
local clock = os.clock()
for _ = 1, 2000 do scene:Step(0.0166) end
print(string.format("Lua time a frame: %.3f ms (with the mock's own checks)", (os.clock() - clock) / 2000 * 1000))

-- hidden, nothing runs: no OnUpdate but the button's own
BS.Card.Hide()
Mock.Play(4)
local running = 0
for _, frame in ipairs(Mock.frames) do
    if frame.scripts.OnUpdate and frame:IsVisible() then running = running + 1 end
end
check("only the button moves", running == 1, running)
BiomeSynergyDB.minimapMotion = "never"
BS.ApplySettings()
running = 0
for _, frame in ipairs(Mock.frames) do
    if frame.scripts.OnUpdate and frame:IsVisible() then running = running + 1 end
end
check("and nothing at all when it's still", running == 0, running)
BiomeSynergyDB.minimapMotion = "always"

-- the button, its popup and its clicks
Mock.zone = "Winterspring"
Mock.Fire("ZONE_CHANGED_NEW_AREA")
Mock.Play(14)
Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
Mock.Play(1)
check("popup", BiomeSynergyMinimapPopup.shown and says(BiomeSynergyMinimapPopup, "Winterspring") and says(BiomeSynergyMinimapPopup, "Waits for: Forest") == false)
Mock.Travel("Tanaris")
Mock.Play(1)
check("popup follows the place", says(BiomeSynergyMinimapPopup, "Tanaris") and says(BiomeSynergyMinimapPopup, "Waits for: Snowy"))
Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
check("popup gone", not BiomeSynergyMinimapPopup.shown)
Mock.Play(14)
BiomeSynergyMinimapButton:Click("LeftButton")
Mock.Play(2)
check("click: the place again", BS.Card.IsUp())
Mock.Run(BiomeSynergyMinimapButton, "OnDragStart")
Mock.Frame(0.1)
Mock.Run(BiomeSynergyMinimapButton, "OnDragStop")
BiomeSynergyMinimapButton:Click("RightButton")
check("no click after a drag", not SettingsPanel.shown)
Mock.Play(1)
BiomeSynergyMinimapButton:Click("RightButton")
Mock.Play(1)
check("settings", SettingsPanel.shown and says(BiomeSynergySettings, "Zone card"))
-- in a fight the game won't let an addon open or close its Options: no error, they open after it
SettingsPanel:Hide()
Mock.combat = true
local printed = #Mock.chat
BiomeSynergyMinimapButton:Click("RightButton")
BiomeSynergyMinimapButton:Click("RightButton")
SlashCmdList.BIOMESYNERGY("")
check("in a fight: nothing blocked", #BS.errors == 0 and not SettingsPanel.shown, BS.errors[1] and BS.errors[1].message)
check("one line says so", #Mock.chat == printed + 1, #Mock.chat - printed)
Mock.combat = false
Mock.Fire("PLAYER_REGEN_ENABLED")
check("open after it", SettingsPanel.shown)
Mock.combat = true
BiomeSynergyMinimapButton:Click("RightButton")
check("open in a fight: it stays (Esc closes it)", SettingsPanel.shown and #BS.errors == 0)
Mock.combat = false
-- held by a minimap button addon (EllesmereUI's row): a square picture that fills its box, no ring of ours
local mini = BiomeSynergyMinimapButton
local row = CreateFrame("Frame", nil, UIParent)
mini:SetParent(row)
mini:SetSize(24, 24)
mini.icon:SetPoint("TOPLEFT", mini, "TOPLEFT", 3, -3)
mini.icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
local canvas = select(1, mini:GetChildren())
check("in another addon's row", not mini.ring:IsShown() and not mini.glow:IsShown() and math.abs(canvas.scale - 18 / 40) < 1e-6, canvas.scale)
mini:SetParent(Minimap)
mini:SetSize(34, 34)
check("back on the minimap", mini.ring:IsShown() and math.abs(canvas.scale - 34 / 40) < 1e-6)
-- EllesmereUI's row: left on the minimap, but placed and sized by it
mini:ClearAllPoints()
mini:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
mini:SetSize(26, 26)
check("placed by another addon on the minimap: plain too", not mini.ring:IsShown() and math.abs(canvas.scale - 20 / 40) < 1e-6)
BS.Minimap.ResetPosition()
check("and never taken back", mini.anchors.TOPLEFT and mini.anchors.TOPLEFT.to == row)
clean(BS)

-- every control of the settings, clicked twice
local clicked = 0
local function press(frame)
    for _, child in ipairs({ unpack(frame.children or {}) }) do
        if child.kind == "Button" and child.scripts.OnClick and not says(child, "Reset settings") and not says(child, "Move the card") then
            SettingsPanel:Show()
            child:Click()
            Mock.Frame(0.1)
            SettingsPanel:Show()
            child:Click()
            Mock.Frame(0.1)
            clicked = clicked + 1
        elseif child.kind == "Slider" then
            for value = child.low, child.high do child:SetValue(value) end
            clicked = clicked + 1
        end
        press(child)
    end
end
press(BiomeSynergySettings)
check("controls there", clicked > 40, clicked)
Mock.Play(2)
clean(BS)
BS.ResetSettings()
check("reset", BiomeSynergyDB.cardScale == 1 and BiomeSynergyDB.time == "gear" and BiomeSynergyDB.card == true)
SettingsPanel:Hide()

-- edit mode from the settings: the card waits to be moved; Done, and the settings are back
SlashCmdList.BIOMESYNERGY("")
Mock.Play(1)
BS.Edit.Start("settings")
Mock.Play(20)
check("it waits to be moved", BS.Card.IsUp() and says(BiomeSynergyCard, "Drag it") and BiomeSynergyEditBar:IsShown())
check("the settings make room", not SettingsPanel.shown)
Mock.Run(BiomeSynergyCard, "OnMouseDown", "LeftButton")
Mock.Run(BiomeSynergyCard, "OnMouseUp", "LeftButton")
check("where it was", BiomeSynergyDB.cardX == 0 and BiomeSynergyDB.cardY == 232, tostring(BiomeSynergyDB.cardX) .. "," .. tostring(BiomeSynergyDB.cardY))
BS.Edit.Stop()
Mock.Play(3)
check("done", not BS.Card.IsUp() and BiomeSynergyCard.mouse == false and SettingsPanel.shown)
SettingsPanel:Hide()

-- wide screens: a wider card, never wider than the screen
for _, screen in ipairs({ { 1366, 900 }, { 1820, 1039 }, { 2730, 1273 }, { 1024, 900 } }) do
    Mock.width = screen[1]
    BS.Card.Place()
    check("card width on " .. screen[1], math.abs(BiomeSynergyCard.w - screen[2]) < 2, BiomeSynergyCard.w)
end
Mock.width = 1366
BS.Card.Place()

-- off: the game's own text back
BiomeSynergyDB.card = false
BS.ApplySettings()
check("the game's text is back", ZoneTextFrame.parent == UIParent)
Mock.Travel("Duskwood")
Mock.Play(2)
check("no card", not BS.Card.IsUp())
for _, command in ipairs({ "status", "show", "", "" }) do SlashCmdList.BIOMESYNERGY(command) end
Mock.Play(12)
clean(BS)

-- all of the gear, by turns: words for every item, in every place
for itemID, data in pairs(BS.ITEMS) do
    for _, awake in ipairs({ true, false }) do
        local text = BS.Synergy.Effect(data, awake, "ffffffff", 1)
        check("words for " .. itemID, type(text) == "string" and #text > 5 and not text:find("%%s"), text)
    end
    check("needs for " .. itemID, #BS.Synergy.Needs(data) > 2)
end
for index = 1, 60 do
    Mock.gear = {}
    local list = {}
    for itemID in pairs(BS.ITEMS) do list[#list + 1] = itemID end
    table.sort(list)
    for slot = 1, 19 do Mock.gear[slot] = list[(index * 19 + slot) % #list + 1] end
    BiomeSynergyDB.card, BiomeSynergyDB.showAsleep = true, true
    Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
    Mock.Travel(({ "Winterspring", "Tanaris", "Elwynn Forest", "Burning Steppes", "Duskwood" })[index % 5 + 1])
    Mock.Play(1, 10)
end
Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
Mock.Play(1)
clean(BS)

-- an item the list doesn't know, read from its own tooltip
for _, case in ipairs({
    { "Equip: Increases your Arcane damage by up to 12. This effect is doubled in Snowy areas.", "snow", "Increases your Arcane damage by up to 12 (x2)" },
    { "Equip: +20 Attack Power. This effect is tripled in Haunted and Wasteland areas.", "waste haunted", "+20 Attack Power (x3)" },
    { "Use: Restores 100 Health. This effect is doubled at Night.", "night", "Restores 100 Health (x2)" },
    { "Equip: Increases your hit chance by 1%.", nil },
    { "Snowy Owl's areas of Night", nil },
}) do
    BS = Mock.Boot(nil, function() Mock.gear = { [2] = 999000 } Mock.zone = "Winterspring" end)
    Mock.tips[999000] = { "Some Item", case[1] }
    -- (it comes late, as from a server)
    Mock.Play(5)
    local entry = BS.Synergy.worn[1]
    check("read: " .. case[1], (entry and entry.data.when) == case[2], entry and entry.data.when)
    if case[2] then
        check("said: " .. case[1], BS.Synergy.Effect(entry.data, true, "ffffffff", 1) == case[3], BS.Synergy.Effect(entry.data, true, "ffffffff", 1))
    end
    clean(BS)
end

-- sounds: a choice, none, the order of a place's biomes, all off; and the old solid picture let go once
BS = Mock.Boot({ cardAlpha = 1 }, function() Mock.gear = {} Mock.zone = "Elwynn Forest" end)
check("old saved picture", BiomeSynergyDB.cardAlpha == 0.9, BiomeSynergyDB.cardAlpha)
Mock.Play(12)
local function heard(zone, sub)
    Mock.sounds = {}
    Mock.Travel(zone, sub)
    Mock.Play(4)
    return (table.concat(Mock.sounds, " "):gsub("Interface\\AddOns\\BiomeSynergy\\Media\\Sound\\", ""):gsub("%.ogg", ""))
end
check("snow heard", heard("Winterspring") == "Snow", heard("Winterspring"))
check("a town heard", heard("Winterspring", "Everlook") == "City")
check("ghosts before trees", heard("Duskwood") == "Haunted")
BS.Sound.Choose("snow", "Harp")
check("chosen", heard("Winterspring") == "Harp" and BiomeSynergyDB.sounds.snow == "Harp")
BS.Sound.Choose("snow", "none")
check("none", heard("Tanaris") == "Desert" and heard("Winterspring") == "")
BS.Sound.Choose("snow", "Snow")
check("its own isn't saved", BiomeSynergyDB.sounds.snow == nil)
BiomeSynergyDB.sounds.snow = "Gone"
check("a sound that's no longer there", BS.Sound.Of("snow") == "Snow")
BiomeSynergyDB.sound = false
check("all off", heard("Duskwood") == "")
BiomeSynergyDB.sound = true
BS.Settings.Toggle()
Mock.Play(1)
local picks = 0
local function pickers(frame)
    for _, child in ipairs(frame.children or {}) do
        if child.kind == "Button" and child.scripts.OnClick and says(child, "Ice bells") then
            child:Click()
            check("menu", #Mock.menu == #BS.Sound.LIST + 1, #Mock.menu)
            Mock.menu[3][3]()
            picks = picks + 1
        end
        pickers(child)
    end
end
pickers(BiomeSynergySettings)
check("picked in the menu", picks == 1 and BiomeSynergyDB.sounds.snow == "Harp" and says(BiomeSynergySettings, "Harp"), picks)
BS.ResetSettings()
check("reset sounds", next(BiomeSynergyDB.sounds) == nil)
SettingsPanel:Hide()
for _, item in ipairs(BS.Sound.LIST) do table.insert(MEDIA_SOUNDS, item[1]) end
clean(BS)

-- loading: nothing before the loading screen is over, then small steps, and at rest nothing runs
-- (on a computer twelve times slower than this one, so there's something to split)
Mock.pace = 12
BS = Mock.Boot({ atLogin = true }, function() Mock.gear = { [2] = 278611, [13] = 19120 } Mock.zone = "Winterspring" end)
check("nothing made at once", BS.Queue.frames == 0)
Mock.Play(4)
print(string.format("loading, 12 times slower: files %.1f ms, then %.1f ms over %d frames, %.1f ms at most", BS.loading, BS.Queue.spent, BS.Queue.frames, BS.Queue.worst))
check("over several frames", BS.Queue.frames > 3, BS.Queue.frames)
check("no long frame", BS.Queue.worst < 10, BS.Queue.worst)
check("loaded", BS.Card.IsUp() and says(BiomeSynergyCard, "Winterspring"))
local title = _G.BiomeSynergyFontTitle
check("the card's fonts have every alphabet (Korean or Chinese picked on any client)", title and title.members
    and title.members.korean.file:find("K_Pagetext") and title.members.simplifiedchinese.file:find("ARKai")
    and title.members.korean.height == 34)
check("its version from the TOC", BS.VERSION:match("^%d+%.%d+%.%d+$"), BS.VERSION)
local frames = BS.Queue.frames
Mock.Play(12)
local still = BS.Queue.frames
Mock.Play(5)
check("then at rest", BS.Queue.frames == still and frames > 0)
clean(BS)
BS.Queue.spent, BS.Queue.frames, BS.Queue.worst = 0, 0, 0
BS.Settings.Toggle()
Mock.Play(4)
print(string.format("settings, 12 times slower: %.1f ms over %d frames, %.1f ms at most", BS.Queue.spent, BS.Queue.frames, BS.Queue.worst))
check("settings in steps", BS.Queue.frames > 3 and says(BiomeSynergySettings, "Maps"), BS.Queue.frames)
check("the scroll bar there at the first opening already", select(4, BS.Settings.Parts()):IsVisible())
-- every link on the left glides to its own section
local links, sections, scroll = BS.Settings.Parts()
check("a link a section", #links == #sections and #links == 8, #links .. " " .. #sections)
for index = #links, 1, -1 do
    links[index]:Click("LeftButton")
    Mock.Play(0.5)
    local want = math.min(sections[index], scroll:GetVerticalScrollRange())
    check("link " .. index .. " to its section", math.abs(scroll:GetVerticalScroll() - want) < 1, scroll:GetVerticalScroll() .. " " .. want)
end
-- the scroll bar: there, follows the page, drags it, and a click on the rail goes there
local _, _, _, rail, thumb = BS.Settings.Parts()
scroll:SetVerticalScroll(0)
links[1]:Click("LeftButton")
Mock.Play(0.5)
check("a scroll bar when the page is taller", rail:IsVisible() and thumb:GetHeight() >= 28 and thumb:GetHeight() < rail:GetHeight())
local railTop = rail:GetTop()
check("the thumb at the top", math.abs(thumb:GetTop() - railTop) < 1)
local x = (rail:GetLeft() + rail:GetRight()) / 2
Mock.cursor = { x, railTop - 5 }
Mock.Run(thumb, "OnMouseDown", "LeftButton")
Mock.cursor = { x, railTop - 5 - (rail:GetHeight() - thumb:GetHeight()) / 2 }
Mock.Play(0.1)
check("dragging the thumb scrolls the page", math.abs(scroll:GetVerticalScroll() - scroll:GetVerticalScrollRange() / 2) < 2,
    scroll:GetVerticalScroll())
check("the thumb follows the pointer", math.abs(thumb:GetTop() - (railTop - (rail:GetHeight() - thumb:GetHeight()) / 2)) < 1)
Mock.Run(thumb, "OnMouseUp", "LeftButton")
Mock.cursor = { x, rail:GetBottom() + 2 }
Mock.Play(0.1)
check("let go: it stays", math.abs(scroll:GetVerticalScroll() - scroll:GetVerticalScrollRange() / 2) < 2)
Mock.Run(rail, "OnMouseDown", "LeftButton")
check("a click low on the rail: the end", math.abs(scroll:GetVerticalScroll() - scroll:GetVerticalScrollRange()) < 1)
Mock.Run(scroll, "OnMouseWheel", 1)
check("the wheel moves the thumb too", thumb:GetBottom() > rail:GetBottom() + 1)
-- pointing at an option: a sketch of where it applies, beside the page; none in a fight
local function Row(words)
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "Button" and frame.parent and frame:IsVisible() then
            for _, region in ipairs({ frame:GetRegions() }) do
                if region.text == words then return frame end
            end
        end
    end
end
local bars = Row("Black bars above and below the world")
Mock.Run(bars, "OnEnter")
Mock.Play(0.3)
check("a sketch on pointing", BiomeSynergySettingsPreview:IsShown() and says(BiomeSynergySettingsPreview, "Over the world"))
Mock.Run(bars, "OnLeave")
check("gone on leaving", not BiomeSynergySettingsPreview:IsShown())
local pieces = BS.SettingsPreview.Pieces()
Mock.Run(bars, "OnEnter")
Mock.Play(0.3)
Mock.Run(bars, "OnLeave")
check("its pieces used again", BS.SettingsPreview.Pieces() == pieces)
Mock.combat = true
Mock.Run(bars, "OnEnter")
Mock.Play(0.3)
check("none in a fight", not BiomeSynergySettingsPreview:IsShown())
Mock.Run(bars, "OnLeave")
Mock.combat = false
BiomeSynergyDB.hints = false
Mock.Run(bars, "OnEnter")
Mock.Play(0.3)
check("none when turned off", not BiomeSynergySettingsPreview:IsShown())
Mock.Run(bars, "OnLeave")
BiomeSynergyDB.hints = true
SettingsPanel:Hide()
clean(BS)
Mock.pace = nil

-- asked for before it's loaded: it finishes first
BS = Mock.Boot(nil, function() Mock.gear = {} Mock.zone = "Duskwood" end)
SlashCmdList.BIOMESYNERGY("show")
check("sooner than loaded", BS.Card.IsUp())
Mock.Play(12)
-- an error in a job is noted, and the next one runs
local ran = false
BS.Queue.Add("bad", function() error("on purpose") end)
BS.Queue.Add("good", function() ran = true end)
Mock.Play(1)
check("a bad job stops nothing", ran and #BS.errors == 1 and BS.errors[1].label == "bad")
wipe(BS.errors)

-- a fight: the button's picture rests
Mock.Fight()
local moves = Mock.calls
Mock.Play(2)
check("still in a fight", Mock.calls == moves, Mock.calls - moves)
Mock.combat = false
Mock.Fire("PLAYER_REGEN_ENABLED")
Mock.Play(1)
check("moving again", Mock.calls > moves)
clean(BS)

-- the world map: nothing until it's opened, then the biomes under the name, below other addons' lines
local function mapText()
    for _, child in ipairs(Mock.label.children or {}) do
        for _, region in ipairs(child.regions or {}) do
            if region.kind == "FontString" then return region end
        end
    end
end
local levels
Mock.under_cursor, Mock.pin, Mock.under_words = "Winterspring |cff40ff40(53-60)|r", nil, nil
Mock.OpenMap(1415, function(label)
    local holder = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer)
    levels = holder:CreateFontString(nil, "OVERLAY")
    levels:SetFontObject(SubZoneTextFont)
    levels:SetPoint("TOP", label.Name, "BOTTOM", 0, -6)
    levels:Hide()
end)
Mock.Play(0.5)
local line = mapText()
check("a zone's biomes on the map", line and line.shown and line.text:find("Snowy", 1, true) and line.text:find("Mountainous", 1, true), line and line.text)
check("right under the name", select(2, line:GetPoint()) == Mock.label.Name)
Mock.texts = 0
Mock.Play(1)
check("not written again each frame", Mock.texts == 60, Mock.texts) -- (the game's own label: two a frame)
Mock.under_cursor = "Nowhere at All"
Mock.Play(0.2)
check("a place without biomes", not line.shown)
levels.text, levels.shown = "53-60", true
Mock.under_cursor = "Duskwood"
Mock.Play(0.2)
check("below another addon's line", line.shown and select(2, line:GetPoint()) == levels and line.text:find("Haunted", 1, true))
Mock.suffix = " (20-30)"
Mock.under_cursor = "Winterspring"
Mock.Play(0.2)
check("the name with levels after it (DaylightUI)", line.shown and line.text:find("Snowy", 1, true))
Mock.suffix = nil
Mock.under_cursor, Mock.pin = "Duskwood", "Darkshire Flight Master"
Mock.Play(0.2)
check("not under a pin's name", not line.shown)
Mock.under_cursor, Mock.pin = "Goldshire", nil
Mock.OpenMap(1429)
Mock.Play(0.2)
check("a part has its zone's", line.shown and line.text:find("Forest", 1, true))
Mock.under_cursor = "Everlook"
Mock.OpenMap(1452)
Mock.Play(0.2)
check("and its own", line.text:find("Snowy", 1, true) and line.text:find("Cities", 1, true), line.text)
Mock.under_cursor = nil
Mock.Play(0.2)
check("off the map", not line.shown)
BiomeSynergyDB.mapText = false
BS.MapText.Apply()
Mock.under_cursor = "Winterspring"
Mock.Play(0.2)
check("turned off", not line.shown)
clean(BS)

-- two addons for one thing: asked once an account
Mock.addons = { { "BiomeSynergy", "Biome Synergy", "Cinematic zone cards" }, { "Zonewise", "|cff00ff00Zonewise|r", "Herbs and ores" }, { "Other", "Other", "x" },
    { "ZoneThing", "Zone Thing", "A zone toast", false } }
BS = Mock.Boot(nil, function() Mock.gear = {} Mock.zone = "Duskwood" end)
Mock.Play(6)
check("not at once", not BiomeSynergyChoice)
Mock.Play(14)
check("asked", BiomeSynergyChoice and BiomeSynergyChoice.shown and says(BiomeSynergyChoice, "Only Zonewise") and not says(BiomeSynergyChoice, "Zone Thing"))
-- a fight with it open: it goes, unanswered, and comes back when it's quiet, not in a dungeon
Mock.Fight()
check("the question leaves for a fight, unanswered", not BiomeSynergyChoice.shown and not BiomeSynergyDB.asked)
Mock.combat, Mock.instance = false, "party"
Mock.Play(12)
check("and waits out the dungeon", not BiomeSynergyChoice.shown)
Mock.instance = nil
Mock.Play(12)
check("then asks again", BiomeSynergyChoice.shown)
BiomeSynergyChoice:Hide()
check("closed: both", BiomeSynergyDB.asked.cards == "both" and BiomeSynergyDB.card == true)
local saved = BiomeSynergyDB
BiomeSynergyChoice = nil
BS = Mock.Boot(saved, function() Mock.gear = {} Mock.zone = "Duskwood" end)
Mock.Play(25)
check("never again by itself", BiomeSynergyChoice == nil)
BS.Choice.Again()
check("but when asked for", BiomeSynergyChoice.shown)
BiomeSynergyChoice.options[2]:Click()
check("only ours", Mock.disabled.Zonewise and Mock.reloaded and BiomeSynergyDB.asked.cards == "ours")
BS.Choice.Again()
BiomeSynergyChoice.options[3]:Click()
check("only theirs", BiomeSynergyDB.card == false and not BiomeSynergyChoice.shown)
Mock.addons = {}
BS.Choice.Again()
check("none to choose from", Mock.chat[#Mock.chat]:find("No other addon", 1, true))
clean(BS)

-- the bags: biome gear you carry, known or read from its tooltip; not twice, not what isn't gear
BS = Mock.Boot(nil, function()
    Mock.items[278611], Mock.items[999100] = { "Icefang Pendant", 4 }, { "Frostwhisper Band", 3 }
    Mock.gear = { [13] = 278433 }
    Mock.bags = { [0] = { [3] = 278611, [5] = 278433, [7] = 999100, [8] = 999200 }, [2] = { [1] = 7052 } }
    Mock.tips[999100] = { "Frostwhisper Band", "Equip: +12 Attack Power. This effect is doubled in Snowy areas." }
    Mock.tips[999200] = { "Frost Oil", "Use: +5 Frost damage. This effect is doubled in Snowy areas." }
    Mock.kinds[999200] = 0
end)
Mock.Play(3)
local carried = {}
for _, entry in ipairs(BS.Synergy.bags) do carried[entry.item] = true end
check("in the bags", carried[278611] and carried[999100] and carried[7052], #BS.Synergy.bags)
check("worn isn't carried too, nor what isn't gear", not carried[278433] and not carried[999200])
Mock.Travel("Winterspring")
Mock.Play(3)
check("on the card", says(BiomeSynergyCard, "Icefang Pendant") and says(BiomeSynergyCard, "Frostwhisper Band") and says(BiomeSynergyCard, "in your bags"))
check("not the water's, on land", not says(BiomeSynergyCard, "Item 7052"))
check("the line for the bags", says(BiomeSynergyCard, "Your bags hold gear for this place"))
Mock.Play(12)
Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
Mock.Play(0.5)
check("in the popup", says(BiomeSynergyMinimapPopup, "IN YOUR BAGS, FOR HERE") and says(BiomeSynergyMinimapPopup, "Frostwhisper Band"))
Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
Mock.bags[0][3] = nil
Mock.Fire("BAG_UPDATE_DELAYED")
Mock.Fire("BAG_UPDATE_DELAYED")
Mock.Play(2)
carried = {}
for _, entry in ipairs(BS.Synergy.bags) do carried[entry.item] = true end
check("taken out", not carried[278611] and carried[999100])
Mock.combat = true
Mock.bags[0][3] = 278611
Mock.Fire("BAG_UPDATE_DELAYED")
Mock.Play(2)
check("not in a fight", #BS.Synergy.bags == 2)
Mock.combat = false
Mock.Fire("PLAYER_REGEN_ENABLED")
Mock.Play(2)
check("after it", #BS.Synergy.bags == 3)
BiomeSynergyDB.bags = false
Mock.Travel("Tanaris")
Mock.Play(12)
Mock.Travel("Winterspring")
Mock.Play(3)
check("turned off", not says(BiomeSynergyCard, "in your bags"))
Mock.Play(12)
Mock.bags = {}
clean(BS)

-- edit mode: the card's middle sticks to the screen's middle lines, within 5; lines faint, lit when on one
SlashCmdList.BIOMESYNERGY("edit")
Mock.Play(0.5)
check("edit mode", BS.Edit.IsOn() and BiomeSynergyEditBar:IsShown())
local cx, cy = BiomeSynergyCard:GetCenter()
Mock.cursor = { cx, cy }
Mock.Run(BiomeSynergyCard, "OnMouseDown", "LeftButton")
local function drag(x, y)
    Mock.cursor = { cx + x, cy + y }
    Mock.Frame(0.03)
    return BiomeSynergyDB.cardX, BiomeSynergyDB.cardY
end
local lines = {}
for _, region in ipairs({ BiomeSynergyEditBar:GetParent():GetRegions() }) do lines[#lines + 1] = region end
local function Lines()
    local found = {}
    for _, frame in ipairs(Mock.frames) do
        if frame.strata == "DIALOG" and frame.level == 40 then
            for _, region in ipairs({ frame:GetRegions() }) do found[#found + 1] = region end
            return frame, found[1], found[2]
        end
    end
end
local overlay, across, down = Lines()
check("lines while editing", overlay:IsVisible() and across.ca == 0.16 and down.ca == 0.16)
local x, y = drag(0, -232 + 4)
check("onto the line across", y == 0 and x == 0, y)
check("both lit", across.ca == 0.85 and down.ca == 0.85)
x, y = drag(90, -232 + 30)
check("away from it", x == 90 and y == 30, x .. " " .. y)
check("both faint", across.ca == 0.16 and down.ca == 0.16)
x, y = drag(-4, -232 - 6)
check("down the middle, not across", x == 0 and y == -6, x .. " " .. y)
Mock.Run(BiomeSynergyCard, "OnMouseUp", "LeftButton")
check("kept", BiomeSynergyDB.cardX == 0 and BiomeSynergyDB.cardY == -6)
check("still there to move again", overlay:IsVisible() and BiomeSynergyCard.mouse)
-- the guidelines off: free, no lines
BiomeSynergyDB.guides = false
cx, cy = BiomeSynergyCard:GetCenter()
Mock.cursor = { cx, cy }
Mock.Run(BiomeSynergyCard, "OnMouseDown", "LeftButton")
x = drag(3, 0)
Mock.Run(BiomeSynergyCard, "OnMouseUp", "LeftButton")
check("guidelines off: free", x == 3 and not across:IsShown(), x)
BiomeSynergyDB.guides = true
Mock.Run(BiomeSynergyCard, "OnMouseUp", "RightButton")
check("right-click: back", BiomeSynergyDB.cardX == nil)
-- Done: no lines, no outlines, no bar, nothing to grab
BS.Edit.Stop()
check("no lines once it's done", not overlay:IsVisible() and not BiomeSynergyEditBar:IsShown())
check("nothing left to grab", not BiomeSynergyCard.mouse and not BiomeSynergyCard.scripts.OnMouseDown and BiomeSynergyCard.strata == "LOW")
Mock.Play(3)
check("ticks again", not BS.Card.IsUp())
-- every other way out leaves none either
local function out(name, how)
    BS.Edit.Start()
    Mock.Play(0.2)
    how()
    Mock.Play(1)
    check(name .. ": none", not BS.Edit.IsOn() and not overlay:IsVisible() and not BiomeSynergyEditBar:IsShown() and not BiomeSynergyCard.mouse)
    BS.Tour.Stop()
    Mock.Play(12)
end
out("esc", function() BiomeSynergyEditBar:Hide() end)
out("a fight", function() Mock.Fight() Mock.combat = false Mock.Fire("PLAYER_REGEN_ENABLED") end)
out("the tour", function() SlashCmdList.BIOMESYNERGY("tour") end)
out("reset", function() BS.ResetSettings() end)
-- a new place while editing: the card stays to be moved
BS.Edit.Start()
Mock.Play(0.2)
Mock.Travel("Tanaris")
Mock.Play(2)
check("a new place waits", BS.Edit.IsOn() and says(BiomeSynergyCard, "Drag it"))
BS.Edit.Stop()
Mock.Play(3)
-- in a fight it waits
Mock.combat = true
BS.Edit.Start()
check("not in a fight", not BS.Edit.IsOn())
Mock.combat = false
-- a larger card snaps by the screen's 5 too
BiomeSynergyDB.cardScale = 1.5
BS.Card.Place()
BS.Edit.Start()
Mock.Play(0.2)
cx, cy = BiomeSynergyCard:GetCenter()
Mock.cursor = { cx * 1.5, cy * 1.5 }
Mock.Run(BiomeSynergyCard, "OnMouseDown", "LeftButton")
Mock.cursor = { cx * 1.5 + 4, cy * 1.5 }
Mock.Frame(0.03)
Mock.Run(BiomeSynergyCard, "OnMouseUp", "LeftButton")
check("a larger card snaps by the screen's 5", BiomeSynergyDB.cardX == 0, BiomeSynergyDB.cardX)
BS.Edit.Stop()
BiomeSynergyDB.cardScale, BiomeSynergyDB.cardY = nil, nil
Mock.Play(3)
clean(BS)

-- the biomes under the minimap's name: the game's, or a minimap addon's; moved in edit mode
BS = Mock.Boot(nil, function() Mock.zone = "Winterspring" end)
Mock.Play(4)
local mini = BS.MiniText.Frame()
local function miniText() local t = select(1, mini:GetRegions()) return t and t.text or "" end
check("under the game's name", mini:IsVisible() and miniText():find("Snowy") and mini:GetParent() == MinimapCluster.ZoneTextButton, miniText())
check("hangs under it", mini.anchors.TOP and mini.anchors.TOP.to == MinimapZoneText)
Mock.Travel("Tanaris")
Mock.Play(1)
check("follows the place", miniText():find("Desert"), miniText())
-- never wider than the minimap, whichever addon sizes it: smaller first, then two even lines between biomes
local miniFont = select(1, mini:GetRegions())
Mock.Travel("Winterspring")
Minimap:SetSize(340, 340)
Mock.Play(1)
check("one line on a wide minimap", not miniText():find("\n") and (miniFont.textScale or 1) == 1 and mini:GetWidth() <= 340, miniText())
Minimap:SetSize(140, 140)
Mock.Play(1)
check("two lines on a narrow one, broken between biomes", miniText():find("\n") and mini:GetWidth() <= 140
    and not miniText():find("\n[^|]*·"), miniText())
Minimap:SetSize(170, 170)
Mock.Travel("Tanaris")
Mock.Play(1)
local bar = Mock.Ellesmere()
Mock.Play(1)
check("a minimap addon's name instead", mini:IsVisible() and mini:GetParent() == bar and mini.anchors.TOP.to == Mock.location)
Mock.location:SetText("")
bar:Hide()
Mock.Play(1)
check("no name anywhere: under the minimap", mini:GetParent() == Minimap and mini.anchors.TOP.to == Minimap and mini:IsVisible())
-- moved in edit mode, sticks to its own place
BS.Edit.Start()
Mock.Play(0.2)
check("in edit mode too", mini.mouse and mini:IsVisible())
local mx, my = mini:GetCenter()
Mock.cursor = { mx, my }
Mock.Run(mini, "OnMouseDown", "LeftButton")
Mock.cursor = { mx + 30, my - 12 }
Mock.Frame(0.03)
check("moved", BiomeSynergyDB.miniX == 30 and BiomeSynergyDB.miniY == -12, tostring(BiomeSynergyDB.miniX))
Mock.cursor = { mx + 3, my + 2 }
Mock.Frame(0.03)
Mock.Run(mini, "OnMouseUp", "LeftButton")
check("back to its place within 5", BiomeSynergyDB.miniX == 0 and BiomeSynergyDB.miniY == 0, tostring(BiomeSynergyDB.miniX))
BS.Edit.Stop()
check("let go", not mini.mouse)
BiomeSynergyDB.miniText = false
BS.MiniText.Refresh()
check("turned off", not mini:IsShown())
BS.Edit.Start()
check("not in edit mode when off", not mini.mouse)
BS.Edit.Stop()
clean(BS)

-- other addons: Questie's coordinates in the minimap's name and its hundreds of pins on the minimap (the
-- line still finds the name, and never looks through the pins); another addon's parent for the zone text
local looked = 0
local elsewhere
BS = Mock.Boot(nil, function()
    Mock.zone = "Winterspring"
    local pins = CreateFrame("Frame", "QuestieFrameGroup", Minimap)
    for index = 1, 600 do
        local pin = CreateFrame("Frame", nil, pins)
        pin:CreateTexture(nil, "ARTWORK")
        local own = pin.GetRegions
        pin.GetRegions = function(self) looked = looked + 1 return own(self) end
    end
    elsewhere = CreateFrame("Frame", nil, UIParent)
    ZoneTextFrame:SetParent(elsewhere)
end)
Mock.Play(4)
Mock.Travel("Tanaris")
MinimapZoneText:SetText("(45, 62) Tanaris")
Mock.Play(1)
local line = BS.MiniText.Frame()
-- DaylightUI: the game's name faded out (kept shown), its own name with coordinates under it
local dayFrame, dayCoords = Mock.Daylight()
Mock.Travel("Winterspring")
Mock.Play(1)
check("not under a name faded out; under the coordinates under theirs", line:GetParent() == dayFrame and line.anchors.TOP.to == dayCoords and line:IsVisible(), tostring(line.anchors.TOP.to))
MinimapCluster:SetAlpha(1)
dayFrame:Hide()
Mock.Travel("Tanaris")
MinimapZoneText:SetText("(45, 62) Tanaris")
Mock.Play(1)
check("Questie's coordinates: still under the name", line.anchors.TOP.to == MinimapZoneText and line:IsVisible())
check("the pins are left alone", looked == 0, looked)
check("their zone text, put away for the card", BS.Card.IsUp() and ZoneTextFrame:GetParent() ~= elsewhere)
Mock.Play(14)
check("and given back to them", not BS.Card.IsUp() and ZoneTextFrame:GetParent() == elsewhere)
clean(BS)

-- the cinema's bars: off at first; on, they come with the card, go with it, never in a fight
BS = Mock.Boot(nil, function() Mock.zone = "Elwynn Forest" end)
Mock.Play(4)
local function Bars()
    for _, frame in ipairs(Mock.frames) do
        if frame.strata == "BACKGROUND" and frame.parent == UIParent and frame.level == 0 then return frame end
    end
end
Mock.Travel("Duskwood")
Mock.Play(2)
check("no bars at first", BiomeSynergyDB.cardBars == false and not (Bars() and Bars():IsShown()))
Mock.Play(12)
BiomeSynergyDB.cardBars = true
Mock.Travel("Winterspring")
Mock.Play(2)
local bars = Bars()
local top = bars and select(1, bars:GetRegions())
check("bars with the card", bars and bars:IsShown() and math.abs(top.h + 26 - (768 - 1366 / 2.39) / 2 * 0.65) < 1, top and top.h)
Mock.combat = true
Mock.Play(0.5)
check("away in a fight", not bars:IsShown())
Mock.combat = false
Mock.Play(14)
check("gone with the card", not BS.Card.IsUp() and not bars:IsShown())
Mock.width = 3440 * 768 / 1440
Mock.Travel("Tanaris")
Mock.Play(2)
check("thin on a screen that's wide already", bars:IsShown() and math.abs(top.h + 26 - 768 * 0.06 * 0.65) < 1, top.h)
Mock.width = 1366
BS.Edit.Start()
Mock.Play(0.5)
check("not in edit mode", not bars:IsShown())
BS.Edit.Stop()
Mock.Play(3)
-- larger bars; in a fight when asked
BiomeSynergyDB.cinemaSize, BiomeSynergyDB.cinemaCombat = 1.5, true
Mock.combat = true
Mock.Travel("Duskwood")
Mock.Play(2)
check("larger, and in a fight when asked", bars:IsShown() and math.abs(top.h + 26 - (768 - 1366 / 2.39) / 2 * 1.5) < 1, top.h)
Mock.combat = false
Mock.Play(14)
BiomeSynergyDB.cinemaSize, BiomeSynergyDB.cinemaCombat = nil, false
-- the whole interface fades while the card shows, to a quarter, and comes back; never hidden (windows keep working)
BiomeSynergyDB.cardFade = true
Mock.hover = WorldFrame
Mock.Travel("Winterspring")
Mock.Play(2)
check("the interface fades to a quarter, never hidden", UIParent:IsShown() and math.abs(UIParent:GetAlpha() - 0.25) < 0.01
    and BiomeSynergyCard:GetEffectiveAlpha() > 0.5, UIParent:GetAlpha())
-- the pointer over the interface says nothing; a click on it brings it back whole, softly, and for the rest of this card
-- a passing blip (the game letting go of the pointer for a moment) changes nothing
Mock.hover = nil
Mock.Play(0.2)
Mock.hover = WorldFrame
Mock.Play(0.1)
check("no flash on a passing blip", math.abs(UIParent:GetAlpha() - 0.25) < 0.01, UIParent:GetAlpha())
-- holding the right button (turning yourself): the world, however long
Mock.buttons.RightButton, Mock.hover = true, nil
Mock.Play(1)
check("no flash holding the right button", math.abs(UIParent:GetAlpha() - 0.25) < 0.01, UIParent:GetAlpha())
Mock.buttons.RightButton, Mock.hover = nil, WorldFrame
Mock.Play(0.1)
Mock.hover = UIParent
Mock.Play(0.8)
check("resting on it is nothing", math.abs(UIParent:GetAlpha() - 0.25) < 0.01, UIParent:GetAlpha())
Mock.buttons.LeftButton = true
Mock.Play(0.15)
local halfway = UIParent:GetAlpha()
Mock.buttons.LeftButton = nil
Mock.Play(0.5)
check("a click on it brings it back, softly", halfway > 0.25 and halfway < 1 and UIParent:GetAlpha() == 1, halfway)
Mock.hover = WorldFrame
Mock.Play(1.5)
check("and it stays, the pointer gone", UIParent:GetAlpha() == 1 and BiomeSynergyCard:IsShown(), UIParent:GetAlpha())
Mock.Play(14)
Mock.Travel("Tanaris")
Mock.Play(2)
Mock.mouselook, Mock.hover = true, UIParent
Mock.Play(0.5)
check("turning the camera isn't pointing at it", math.abs(UIParent:GetAlpha() - 0.25) < 0.01)
Mock.mouselook = false
Mock.hover = WorldFrame
BiomeSynergyDB.uiFade = 0.5
Mock.Play(0.5)
check("as much stays as asked", math.abs(UIParent:GetAlpha() - 0.5) < 0.01, UIParent:GetAlpha())
BiomeSynergyDB.uiFade = nil
Mock.Play(14)
check("and comes back", UIParent:GetAlpha() == 1 and not BiomeSynergyCard.ignoreAlpha)
Mock.Travel("Winterspring")
Mock.Play(16)
Mock.Travel("Tanaris")
Mock.Play(2)
Mock.Fight()
Mock.Play(0.1)
check("a fight brings it back at once", UIParent:GetAlpha() == 1)
Mock.combat = false
Mock.Play(14)
-- Esc while it plays: skipped as a film's (the card leaves softly, the interface comes back), no menu; then Esc
-- is the game's again
Mock.Travel("Winterspring")
Mock.Play(2)
Mock.Escape()
check("Esc skips it: no menu", not GameMenuFrame:IsShown() and BiomeSynergyCard:IsShown())
Mock.Play(0.2)
local leaving = UIParent:GetAlpha()
Mock.Play(2)
check("the card leaves softly, the interface comes back", leaving > 0.25 and leaving < 1 and UIParent:GetAlpha() == 1
    and not BiomeSynergyCard:IsShown(), leaving)
Mock.Escape()
check("the next Esc opens the game's menu", GameMenuFrame:IsShown())
Mock.Escape()
local listed = false
for _, name in ipairs(UISpecialFrames) do listed = listed or name == "BiomeSynergyCard" end
check("off the list after", not listed)
-- the game's menu opened another way while it plays: the interface back, and it stays for this card
Mock.Travel("Tanaris")
Mock.Play(2)
GameMenuFrame:Show()
Mock.Play(0.45)
check("the game's menu: the interface back", UIParent:GetAlpha() == 1)
GameMenuFrame:Hide()
Mock.Play(1)
check("and it stays for this card (no fading in and out)", UIParent:GetAlpha() == 1)
Mock.Play(14)
-- no cinema: Esc is the game's as always
local barsWere = BiomeSynergyDB.cardBars
BiomeSynergyDB.cardFade, BiomeSynergyDB.cardBars = false, false
Mock.Travel("Winterspring")
Mock.Play(2)
Mock.Escape()
check("no cinema: Esc opens the menu, the card stays", GameMenuFrame:IsShown() and BiomeSynergyCard:IsShown())
Mock.Escape()
Mock.Play(14)
BiomeSynergyDB.cardFade, BiomeSynergyDB.cardBars = true, barsWere
-- typing: not faded
Mock.focus = ChatFrame1EditBox
Mock.Travel("Winterspring")
Mock.Play(2)
check("not while you type", UIParent:GetAlpha() == 1)
Mock.focus = nil
Mock.Play(14)
-- in a dungeon or a raid it stays
for _, kind in ipairs({ "party", "raid" }) do
    Mock.instance = kind
    Mock.Travel(kind == "party" and "Tanaris" or "Winterspring")
    Mock.Play(2)
    check("never in a " .. kind, UIParent:GetAlpha() == 1)
    Mock.Play(14)
end
Mock.instance = nil
BS.Edit.Start()
Mock.Play(0.5)
check("never in edit mode", UIParent:GetAlpha() == 1)
BS.Edit.Stop()
Mock.Play(3)
clean(BS)

-- the tour: every stop, then the report; a real new place ends it
BS = Mock.Boot(nil, function() Mock.gear = { [2] = 278611 } Mock.zone = "Elwynn Forest" end)
Mock.Play(12)
SlashCmdList.BIOMESYNERGY("tour")
Mock.Play(3)
check("tour: first stop", says(BiomeSynergyCard, "Mountainous") and says(BiomeSynergyCard, "Item 278915"))
check("tour: you haven't moved", BS.Place.now.biomes.forest and not BS.Place.now.biomes.mountain)
Mock.Play(90, 15)
check("tour: over", not BS.Tour.On() and not BS.Card.IsUp())
check("tour: report", BiomeSynergyDB.report.framesLowest == 60 and BiomeSynergyDB.report.areaNames == "122 of 122" and #BiomeSynergyDB.report.errors == 0,
    BiomeSynergyDB.report.areaNames)
SlashCmdList.BIOMESYNERGY("tour")
Mock.Play(3)
Mock.Travel("Winterspring")
Mock.Play(3)
check("tour: a real place comes first", not BS.Tour.On() and says(BiomeSynergyCard, "Winterspring"))
clean(BS)

-- a client without the calls this addon only thinks are there
Mock.Boot({ atLogin = true }, function() Mock.gear = { [2] = 278611 }; Mock.zone = "Winterspring" end)
IsSwimming, IsSubmerged, C_PvP, C_UnitAuras, ZoneTextFrame, SubZoneTextFrame = nil, nil, nil, nil, nil, nil
Mock.Play(6)
Mock.Travel("Tanaris")
Mock.Play(3)
check("still works", says(BiomeSynergyCard, "Tanaris"))

MEDIA_USED = Mock.textures

PASSED = passed
