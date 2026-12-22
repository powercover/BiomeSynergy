local _, BS = ...

-- The world map: the biomes of the zone under the cursor, under its name.
--
-- The game writes that name in one label, and map addons that keep the game's map (Leatrix Maps, Mapster,
-- OpenMap) go on using it. So this listens to the label and works with them all. Other addons put lines of
-- their own under the name: this one goes below those. Before the map is first opened, nothing is made.
BS.MapText = {}

local MapText = BS.MapText
local Utils = BS.Utils

local GAP = -5
local HEIGHT = 21 -- (the label is drawn at 0.7 of its size)
local map, label, text
local others = {} -- lines of other addons that hang under the name
local last, lastMap -- what the text was made for
local made = {} -- zone and part to its words; false: none

-- "Duskwood |cff40ff40(18-30)|r" is Duskwood: levels and such come in a color.
local function Plain(name)
    return Utils.Trim((name:gsub("|c%x%x%x%x%x%x%x%x.-|r", "")))
end

local function WordsFor(name, mapID)
    local key = name .. "\n" .. mapID
    if made[key] == nil then
        local info = Utils.Call(C_Map.GetMapInfo, mapID)
        local home = info and Utils.IsUsableString(info.name) and info.name or ""
        made[key] = BS.Place.WordsOf(Plain(name), home) or false
    end
    return made[key]
end

-- Lines other addons hung under the name, or under one of those (EllesmereUI's levels and fishing).
local function FindOthers()
    wipe(others)
    local hosts = { map.ScrollContainer, label }
    for _, child in ipairs(map.ScrollContainer and { map.ScrollContainer:GetChildren() } or {}) do
        hosts[#hosts + 1] = child
    end
    local under = { [label.Name] = true }
    if label.Description then
        under[label.Description] = true
        others[1] = label.Description
    end
    for _ = 1, 2 do
        for _, host in ipairs(hosts) do
            for _, region in ipairs({ host:GetRegions() }) do
                if region ~= text and not under[region] and region:GetObjectType() == "FontString" then
                    local _, to = region:GetPoint(1)
                    if to and under[to] then
                        under[region] = true
                        others[#others + 1] = region
                    end
                end
            end
        end
    end
end

-- Under the lowest line that says something now.
local function Hang()
    local lowest, bottom = label.Name, nil
    for _, line in ipairs(others) do
        local words = line:IsShown() and line:GetText()
        if Utils.IsUsableString(words) then
            local y = (line:GetBottom() or 0) * line:GetEffectiveScale()
            if not bottom or y < bottom then
                lowest, bottom = line, y
            end
        end
    end
    text:ClearAllPoints()
    text:SetPoint("TOP", lowest, "BOTTOM", 0, GAP)
end

-- After each look of the label at the cursor, every frame it's over the map: it stops at the first lines
-- until the name changes, and makes nothing.
local function Listen()
    local kinds, info = MAP_AREA_LABEL_TYPE, nil
    if kinds and label.labelInfoByType then
        info = label.labelInfoByType[kinds.AREA_NAME]
    end
    local name = info and info.name or nil
    local shown = name and label.Name:GetText()
    -- the label shows the place's name, maybe with more after it (DaylightUI adds the levels); else it's a flight
    -- master, a dungeon: not a place's name
    if name and not (Utils.IsUsableString(shown) and Utils.IsUsableString(name) and shown:find(name, 1, true)) then
        name = nil
    end
    local mapID = map:GetMapID()
    if name == last and mapID == lastMap then
        return
    end
    last, lastMap = name, mapID
    local words = name and mapID and BiomeSynergyDB.mapText ~= false and Utils.IsUsableString(name) and WordsFor(name, mapID)
    if words then
        text:SetText(words)
        Hang()
        text:Show()
    else
        text:Hide()
    end
end

local function Attach()
    for provider in pairs(map.dataProviders or {}) do
        local found = provider.Label
        if type(found) == "table" and found.Name and found.EvaluateLabels and found.labelInfoByType then
            label = found
            break
        end
    end
    if not label then
        return
    end
    local holder = CreateFrame("Frame", nil, label)
    holder:SetAllPoints()
    text = holder:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(BS.Card.Font("BiomeSynergyFontMap", SubZoneTextFont or ZoneTextFont, HEIGHT, "OUTLINE"))
    text:SetTextColor(0.90, 0.88, 0.82)
    text:Hide()
    hooksecurefunc(label, "EvaluateLabels", Utils.Protect("map text", Listen))
end

local function OnOpen()
    if not label and BiomeSynergyDB.mapText ~= false then
        Attach()
    end
    if label then
        -- (others make their lines when the map first opens, some of them after us)
        C_Timer.After(0, Utils.Protect("map text", FindOthers))
    end
end

local function Meet()
    map = WorldMapFrame
    map:HookScript("OnShow", Utils.Protect("map text", OnOpen))
    if map:IsVisible() then
        OnOpen()
    end
end

function MapText.Start()
    if WorldMapFrame then
        Meet()
        return
    end
    -- (the game loads its map the first time it's opened)
    local waiter = CreateFrame("Frame")
    waiter:RegisterEvent("ADDON_LOADED")
    waiter:SetScript("OnEvent", function(self)
        if WorldMapFrame then
            self:UnregisterEvent("ADDON_LOADED")
            self:SetScript("OnEvent", nil)
            Utils.Protect("map text", Meet)()
        end
    end)
end

-- The setting changed.
function MapText.Apply()
    last, lastMap = nil, nil
    if map and map:IsVisible() then
        OnOpen()
    end
end
