-- A player who does anything in any order, and a world that does too. Whatever happens: no error, nothing over a fight
-- in a dungeon, no window nobody asked for, and once it's quiet everything is back in its place. SEEDS says how many of
-- them play, FIRST which come first; MONKEY = { played, failed = { "seed, step: why" } }.
MONKEY = { played = 0, failed = {} }

local ZONES = { "Winterspring", "Tanaris", "Duskwood", "Elwynn Forest", "Burning Steppes", "Mulgore", "Nowhere Special" }
local INSIDE = { { 409, "raid", "Molten Core" }, { 36, "party", "Deadmines" }, { 109, "party", "Sunken Temple" }, { 489, "pvp", "Warsong Gulch" },
    { 9999, "party", "A New Dungeon" } }
local GEAR = { 278611, 278915, 279488, 7052, 19120, 278433, 999101, 999102 }
local SWITCHES = { "cardBars", "cardFade", "cinemaCombat", "showAsleep", "calm", "fights", "subzones", "auras", "onEquip", "bags", "miniText",
    "showMinimap", "minimapPopup", "fadeMinimap", "placeAccent", "replaceText", "card", "lines", "guides", "sound",
    "flights", "flights", "mapGear", "territory" }

-- A game that keeps things to itself: now and then it answers with a secret, or with nothing.
local MOODY = { "UnitOnTaxi", "IsSwimming", "IsSubmerged", "GetGameTime", "GetInventoryItemID", "GetInventoryItemLink", "GetInventoryItemTexture",
    "GetSubZoneText", "GetRealZoneText", "GetZoneText", "GetInstanceInfo", "PlaySoundFile", "C_Item.GetItemInfo", "C_Item.GetItemIconByID",
    "C_Item.GetItemInfoInstant", "C_TooltipInfo.GetInventoryItem", "C_TooltipInfo.GetBagItem", "C_Container.GetContainerNumSlots",
    "C_Container.GetContainerItemID", "C_PvP.GetZonePVPInfo", "C_UnitAuras.GetPlayerAuraBySpellID", "C_Map.GetAreaInfo", "C_Map.GetMapInfo",
    "C_InstanceEncounter.IsEncounterInProgress", "C_DateAndTime.IsDayTime", "C_Secrets.ShouldSpellAuraBeSecret" }

local function Moody()
    for _, path in ipairs(MOODY) do
        local space, name = path:match("^(.-)%.?([%w]+)$")
        local owner = space == "" and _G or _G[space] or {}
        local answer = owner[name]
        owner[name] = answer and function(...)
            local luck = math.random(60)
            if luck == 1 then return Mock.SECRET, Mock.SECRET, Mock.SECRET end
            if luck == 2 and name ~= "GetPlayerAuraBySpellID" then return nil end -- (there, nothing means no buff)
            return answer(...)
        end
    end
end

local function Play(seed)
    math.randomseed(seed)
    local random = math.random
    local saved = { atLogin = random() < 0.5, time = random() < 0.5 and "always" or nil, water = random() < 0.5 and "always" or nil }
    for _, key in ipairs(SWITCHES) do
        if random() < 0.4 then saved[key] = random() < 0.6 end
    end
    Mock.addons = seed % 4 == 0 and { { "Zonewise", "Zonewise", "Herbs and ores" } } or {} -- (then the question comes)
    local BS = Mock.Boot(saved, function()
        Mock.zone, Mock.subzone = ZONES[random(#ZONES)], ""
        Mock.gear = { [2] = GEAR[random(#GEAR)] }
        Mock.tips[999101] = { "Band", "Equip: +12 Attack Power. This effect is doubled in Snowy areas." }
        if seed % 5 == 0 then C_DateAndTime = nil end -- (clients that don't say)
        if seed % 7 == 0 then C_Secrets = nil end
        if seed % 3 == 0 then Moody() end
    end)
    local fighting = 0 -- how long a fight in a dungeon has gone on
    local asked, owed, open = -100, false, false -- when the player last asked for a window; in a fight; the settings are up
    local alone = 0 -- how long an item's places have stood without its tooltip (between two items there may be a moment)
    local step, doing = 0, "login"
    local function bad(why)
        MONKEY.failed[#MONKEY.failed + 1] = string.format("seed %d, step %d (%s): %s", seed, step, doing, why)
        return false
    end
    local function run(seconds)
        for _ = 1, math.max(1, math.floor(seconds * 20)) do
            Mock.Frame(0.05)
            local alpha = UIParent:GetAlpha()
            fighting = Mock.instance and (Mock.combat or Mock.encounter) and fighting + 0.05 or 0
            if alpha < 0.24 or alpha > 1.001 then return bad("the interface at " .. alpha) end
            if Mock.combat and alpha < 1 then return bad("the interface faded in a fight") end
            -- (a moody game may say there's no boss just as you click)
            if fighting > 2.4 and BiomeSynergyCard and BiomeSynergyCard:IsVisible() and (seed % 3 ~= 0 or Mock.clock - asked > 30) then
                return bad("a card over a fight in a dungeon")
            end
            if SettingsPanel:IsShown() ~= open then
                open = not open
                if open and not owed and Mock.clock - asked > 6 then return bad("settings nobody asked for") end
                owed = false
            end
            if fighting > 0 and BiomeSynergyChoice and BiomeSynergyChoice:IsShown() then return bad("the question over a fight") end
            for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
                local own = false
                for _, child in ipairs(tip.children or {}) do own = own or child.text ~= nil and child:IsVisible() end
                if own and (next(Mock.held) == nil or Mock.combat or BiomeSynergyDB.itemPlaces ~= "tooltip") then return bad("places left inside a tooltip") end
                if not own and tip:IsVisible() and select(2, tip:GetPadding()) ~= 0 then return bad("a tooltip left grown") end
            end
            if BiomeSynergyItemPlaces and BiomeSynergyItemPlaces:IsVisible() then
                if Mock.combat or Mock.encounter and seed % 3 ~= 0 then return bad("an item's places over a fight") end
                if next(Mock.held) == nil then return bad("an item's places without a key") end
                alone = (GameTooltip:IsVisible() or ItemRefTooltip:IsVisible()) and 0 or alone + 0.05
                if alone > 0.16 then return bad("an item's places without its tooltip") end
            end
            if #BS.errors > 0 then return bad(BS.errors[1].label .. ": " .. BS.errors[1].message) end
        end
        return true
    end
    local function calm()
        if Mock.combat then
            Mock.combat = false
            Mock.Fire("PLAYER_REGEN_ENABLED")
        end
        Mock.encounter = false
    end
    local acts = {
        travel = function() if not Mock.instance then Mock.Travel(ZONES[random(#ZONES)], random() < 0.2 and "Everlook" or "") end end,
        lost = function()
            local zone = Mock.zone
            Mock.zone = random() < 0.5 and "" or Mock.SECRET
            Mock.Fire("ZONE_CHANGED")
            run(0.1)
            Mock.zone = zone
            Mock.Fire("ZONE_CHANGED_NEW_AREA")
        end,
        enter = function()
            calm()
            local place = INSIDE[random(#INSIDE)]
            Mock.day = nil
            if random() < 0.3 then Mock.day = random() < 0.5 end -- (an hour of its own)
            Mock.Enter(place[1], place[2], place[3], random() < 0.5 and random(3) or nil)
            if random() < 0.5 then Mock.Fire("DIEL_CYCLE_CHANGED", Mock.IsDay()) end
        end,
        leave = function() if Mock.instance then calm() Mock.day = nil Mock.Enter(1, nil, ZONES[random(#ZONES)]) end end,
        stuck = function() -- a loading screen whose end is never told
            calm()
            Mock.Fire("LOADING_SCREEN_ENABLED")
            Mock.CloseWindows()
            Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
        end,
        die = function() Mock.CloseWindows() end,
        answer = function() if BiomeSynergyChoice and BiomeSynergyChoice:IsShown() then BiomeSynergyChoice.options[random(3)]:Click() end end,
        fight = function() if not Mock.combat then Mock.Fight() end end,
        boss = function() if Mock.instance and not Mock.encounter then Mock.encounter = true Mock.Fire("ENCOUNTER_START", 1, "Boss", 1, 5) end end,
        peace = calm,
        swim = function() Mock.swim = not Mock.swim Mock.under = Mock.swim and random() < 0.4 end,
        hour = function()
            if random() < 0.8 then Mock.Clock(random(0, 23), random(0, 59)) else Mock.hour = random(0, 23) end -- (told, or not)
            run(random() < 0.5 and 0.5 or 10.2)
            local left = BS.Place.UntilTurn()
            if left and (left < 0 or left >= 1440) then error("night in " .. left) end
        end,
        gear = function()
            Mock.gear = { [2] = GEAR[random(#GEAR)], [8] = GEAR[random(#GEAR)], [13] = GEAR[random(#GEAR)] }
            Mock.Fire("PLAYER_EQUIPMENT_CHANGED", 2)
        end,
        bags = function() Mock.bags = { [0] = { GEAR[random(#GEAR)], GEAR[random(#GEAR)] } } Mock.Fire("BAG_UPDATE_DELAYED") end,
        buff = function() Mock.auras[1308511], Mock.auras[1308021] = random() < 0.5 or nil, random() < 0.5 or nil end,
        aura = function() if next(Mock.events.UNIT_AURA or {}) then Mock.Fire("UNIT_AURA", "player", { addedAuras = {
            { spellId = random(700, 710), name = "Something", icon = 1, isHarmful = random() < 0.5,
                isFromPlayerOrPlayerPet = random() < 0.2 and Mock.SECRET or random() < 0.5 }, { spellId = Mock.SECRET, name = Mock.SECRET } } }) end end,
        toast = function() Mock.toast = not Mock.toast and {} or nil end,
        hide = function() Mock.AltZ(random() < 0.5) end,
        esc = function() Mock.Escape() end,
        click = function() asked, owed = Mock.clock, Mock.combat if BiomeSynergyMinimapButton then BiomeSynergyMinimapButton:Click(random() < 0.7 and "LeftButton" or "RightButton") end end,
        hover = function()
            if BiomeSynergyMinimapButton and BiomeSynergyMinimapButton:IsVisible() then
                Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
                run(random() * 2)
                Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
            end
        end,
        point = function() Mock.hover = random() < 0.5 and UIParent or WorldFrame end,
        type = function() Mock.focus = not Mock.focus and ChatFrame1EditBox or nil end,
        settings = function() asked, owed = Mock.clock, Mock.combat SlashCmdList.BIOMESYNERGY("") end,
        edit = function() asked = Mock.clock if BS.Edit.IsOn() then BS.Edit.Stop() else BS.Edit.Start(random() < 0.5 and "settings" or nil) end end,
        game_edit = function() if not Mock.combat then EventRegistry:TriggerEvent(random() < 0.5 and "EditMode.Enter" or "EditMode.Exit") asked = Mock.clock end end,
        tour = function() asked = Mock.clock SlashCmdList.BIOMESYNERGY("tour") end,
        news = function() asked = Mock.clock SlashCmdList.BIOMESYNERGY("news") end,
        flight = function() Mock.taxi = not Mock.taxi and not Mock.combat end,
        mouse = function() Mock.cursor = { random(1300), random(700) } end,
        turn = function() local on = random() < 0.5 Mock.mouselook, Mock.buttons.RightButton = on, on or nil end,
        hold = function() Mock.buttons.LeftButton = random() < 0.4 or nil end,
        key = function() Mock.Key(({ "W", "B", "ENTER" })[random(3)]) end,
        pad = function() if Mock.Pad("PAD" .. random(6)) then bad("a gamepad's button swallowed") end GamepadHudMode:SetShown(random() < 0.3) end,
        window = function() CharacterFrame:SetShown(random() < 0.5) Mock.bagOpen = random() < 0.3 end,
        switch = function()
            local key = SWITCHES[random(#SWITCHES)]
            BiomeSynergyDB[key] = not BiomeSynergyDB[key]
            BS.ApplySettings()
            BS.Card.Rebuild()
            BS.Settings.Refresh()
        end,
        reset = function() if random() < 0.2 then BS.ResetSettings() end end,
        item = function()
            local item = ({ 19120, 278611, 14557, 278203, 278930, 286978, 18706, 999101, 5 })[random(9)]
            Mock.worn = random() < 0.3 and 278611 or nil
            if random() < 0.1 then Mock.secretItem = not Mock.secretItem end
            if random() < 0.15 then
                Mock.Link(item)
                Mock.hover = random() < 0.5 and ItemRefTooltip or WorldFrame
            else
                Mock.Over(item, random(0, 1320), random(0, 720), random() < 0.3)
                GameTooltip.secretRect = random() < 0.1 or nil
            end
        end,
        away = function() Mock.Away() if random() < 0.5 then ItemRefTooltip:Hide() end end,
        modifier = function()
            local key = ({ "LSHIFT", "RSHIFT", "LCTRL", "LALT" })[random(4)]
            if Mock.held[key] then Mock.Release(key) else Mock.Hold(key) end
            if random() < 0.1 then Mock.held = {} end -- (gone up unheard: Alt+Tab)
        end,
        places = function() BiomeSynergyDB.itemPlaces = ({ "panel", "panel", "tooltip", "off" })[random(4)] BS.ItemTip.Apply() end,
        map = function() Mock.under_cursor = ZONES[random(#ZONES)] Mock.OpenMap(1415) run(0.3) WorldMapFrame:Hide() end,
        wait = function() run(random(2, 12)) end,
        long = function() if random() < 0.15 then for _ = 1, 160 do Mock.Frame(2) end end end,
    }
    local names = {}
    for name in pairs(acts) do names[#names + 1] = name end
    table.sort(names)
    for turn = 1, 60 do
        step, doing = turn, names[random(#names)]
        local fine, err = pcall(acts[doing])
        if not fine then return bad(err) end
        if not run(random() < 0.3 and random() * 0.3 or random() * 3) then return end
    end
    -- and then it's quiet
    step, doing = 99, "quiet"
    calm()
    Mock.toast, Mock.focus, Mock.swim, Mock.under, Mock.hover = nil, nil, false, false, WorldFrame
    Mock.held, Mock.secretItem, GameTooltip.secretRect = {}, false, nil
    Mock.Away()
    ItemRefTooltip:Hide()
    UIParent:Show()
    GameMenuFrame:Hide()
    SettingsPanel:Hide()
    asked = Mock.clock
    if BS.Edit.IsOn() then BS.Edit.Stop() end
    BS.Tour.Stop()
    if not run(14) then return end
    SettingsPanel:Hide()
    BS.News.Close()
    Mock.taxi, Mock.mouselook, Mock.buttons = false, false, {}
    CharacterFrame:Hide()
    GamepadHudMode:Hide()
    if not run(26) then return end
    if BS.Card.IsUp() then return bad("a card that never leaves") end
    if UIParent:GetAlpha() ~= 1 then return bad("the interface left at " .. UIParent:GetAlpha()) end
    if BiomeSynergyCard and BiomeSynergyCard.ignoreAlpha then return bad("the card on its own for good") end
    if ZoneTextFrame:GetParent() ~= UIParent or SubZoneTextFrame:GetParent() ~= UIParent then return bad("the game's zone text put away for good") end
    if ZoneTextFrame:GetFrameStrata() ~= "LOW" then return bad("the game's zone text in another layer") end
    if C_DateAndTime and BS.Place.now.night == Mock.IsDay() then return bad("night by day") end
    if BiomeSynergyEditBar and BiomeSynergyEditBar:IsShown() or BiomeSynergyCard and BiomeSynergyCard.mouse then return bad("edit mode left on") end
    local moving = 0
    for _, frame in ipairs(Mock.frames) do
        if frame.scripts.OnUpdate and frame:IsVisible() then moving = moving + 1 end
    end
    if moving > 1 then return bad(moving .. " frames still move") end
    MONKEY.played = MONKEY.played + 1
end

for seed = FIRST or 1, (FIRST or 1) + (SEEDS or 10) - 1 do Play(seed) end
