local _, BS = ...

-- The place's biomes in a small line under its name on the minimap. The name is wherever the minimap
-- shows it: the game's own, or the line a minimap addon draws instead (EllesmereUI hides the game's and
-- writes its own); with none, the line sits under the minimap. It hangs on what it's under, so it goes
-- where that goes, at its size, and hides with it. Nothing of theirs is changed. Edit mode moves it.
BS.MiniText = {}

local MiniText = BS.MiniText
local Utils = BS.Utils
local L = BS.L

local HEIGHT = 11
local GAP = 1
-- How far down from the minimap the name is looked for: its own lines and its children's (EllesmereUI's bar),
-- never deeper, where map addons keep hundreds of pins (Questie, RareScanner, HereBeDragons).
local DEEP = 2

local holder, text, under -- under: the zone's name it hangs under (nil: the minimap itself)
local found -- where a minimap addon's own name was last time
local hooked = setmetatable({}, { __mode = "k" })
local due = false

local function DB()
    return BiomeSynergyDB
end

local function On()
    return DB().miniText ~= false
end

-- the names the minimap might show: its own, the part of the zone, the zone
local NAMES = { "GetMinimapZoneText", "GetSubZoneText", "GetZoneText", "GetRealZoneText" }
local names = {}

local function Plain(value)
    if not Utils.IsUsableString(value) then
        return nil
    end
    return (value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Names()
    wipe(names)
    for _, get in ipairs(NAMES) do
        local name = Plain(Utils.Call(_G[get]))
        if name and name ~= "" then
            names[name] = true
        end
    end
end

local function Says(region)
    if region == text or not (region.GetObjectType and region:GetObjectType() == "FontString") then
        return false
    end
    if not region:IsVisible() then
        return false
    end
    -- seen, not only shown: some minimap addons fade a frame out and keep it shown (DaylightUI, SexyMap)
    local parent = region:GetParent()
    local alpha = (region:GetAlpha() or 1) * (parent and parent.GetEffectiveAlpha and parent:GetEffectiveAlpha() or 1)
    if not Utils.IsUsableNumber(alpha) or alpha < 0.05 then
        return false
    end
    local value = Plain(region:GetText())
    if not value or value == "" then
        return false
    end
    if names[value] then
        return true
    end
    -- the name with more around it: Questie writes its coordinates in front, "(45, 62) Winterspring"
    for name in pairs(names) do
        if value:find(name, 1, true) then
            return true
        end
    end
    return false
end

local function Look(frame, depth)
    if frame == holder or not frame:IsVisible() then
        return nil
    end
    for _, region in ipairs({ frame:GetRegions() }) do
        if Says(region) then
            return region
        end
    end
    if depth > 1 then
        for _, child in ipairs({ frame:GetChildren() }) do
            local name = Look(child, depth - 1)
            if name then
                return name
            end
            BS.Queue.Rest()
        end
    end
    return nil
end

-- A line another addon hangs under the name (coordinates, a level): ours goes under the lowest of them.
local function Below(name)
    local frame = name:GetParent()
    for _ = 1, 3 do
        local line
        for _, region in ipairs({ frame:GetRegions() }) do
            if region ~= name and region ~= text and region.GetPoint and region:IsVisible() then
                local _, to = region:GetPoint(1)
                if to == name then
                    line = region
                    break
                end
            end
        end
        if not line then
            return name
        end
        name = line
    end
    return name
end

-- The zone's name on the minimap, as it shows now: the game's own, or where it was last time, before all of the
-- minimap is looked through.
local function Find()
    Names()
    if MinimapZoneText and Says(MinimapZoneText) then
        return MinimapZoneText
    end
    if found and Says(found) then
        return found
    end
    found = Look(Minimap, DEEP) or MinimapCluster and Look(MinimapCluster, DEEP) or nil
    return found
end

local Soon

local function Hang()
    if not holder then
        return
    end
    holder:ClearAllPoints()
    local x, y = DB().miniX or 0, DB().miniY or 0
    if under then
        holder:SetPoint("TOP", under, "BOTTOM", x, y - GAP)
    else
        holder:SetPoint("TOP", Minimap, "BOTTOM", x, y - 4)
    end
end
MiniText.Place = Hang

-- Under the name, on the frame it's on (or on the minimap).
local function Settle()
    if not holder then
        return
    end
    local parent = under and under:GetParent() or Minimap
    if holder:GetParent() ~= parent then
        holder:SetParent(parent)
    end
    holder:SetFrameStrata(parent:GetFrameStrata())
    holder:SetFrameLevel(parent:GetFrameLevel() + 6)
    -- when it goes (a minimap addon hides the game's name after we found it), the name is looked for again
    if not hooked[parent] then
        hooked[parent] = true
        parent:HookScript("OnHide", function()
            if holder and holder:GetParent() == parent then
                Soon()
            end
        end)
    end
    Hang()
end

-- As wide as the minimap at most, whichever addon draws it: a little smaller first, then two even lines,
-- broken between biomes and never inside one.
local SMALLEST = 0.8

local function Room()
    local width, scale, ours = Minimap:GetWidth(), Minimap:GetEffectiveScale(), holder:GetEffectiveScale()
    if not (Utils.IsUsableNumber(width) and Utils.IsUsableNumber(scale) and Utils.IsUsableNumber(ours)) or width <= 0
        or ours <= 0 then
        return nil
    end
    return width * scale / ours - 4
end

local function Measure(words)
    text:SetText(words)
    return text:GetStringWidth() or 0
end

-- The words laid out: text, its scale, how wide it shows, how many lines.
local function Lay(list)
    local DOT = BS.Place.DOT
    local joined = table.concat(list, DOT)
    local room, wide = Room(), Measure(joined)
    if not room or wide <= room then
        return joined, 1, wide, 1
    end
    if room / wide >= SMALLEST or #list < 2 then
        local scale = math.max(0.6, room / wide)
        return joined, scale, wide * scale, 1
    end
    local best, worst
    for cut = 1, #list - 1 do
        local first = table.concat(list, DOT, 1, cut)
        local second = table.concat(list, DOT, cut + 1)
        local longer = math.max(Measure(first), Measure(second))
        if not worst or longer < worst then
            best, worst = first .. "\n" .. second, longer
        end
    end
    local scale = math.max(0.6, math.min(1, room / worst))
    return best, scale, worst * scale, 2
end

local function Fill()
    local list = BS.Place.WordList()
    if MiniText.editing and #list == 0 then
        list = { L["The place's biomes"] }
    end
    text:SetTextScale(1)
    local words, scale, wide, lines = Lay(list)
    text:SetText(words)
    text:SetTextScale(scale)
    holder:SetSize(math.max(40, wide + 8), (HEIGHT + 2) * lines * scale + 4)
    holder:SetShown(On() and #list > 0 or MiniText.editing == true)
end

local function Build()
    if holder or not Minimap then
        return
    end
    -- (no name: minimap button addons gather named frames on the minimap)
    holder = CreateFrame("Frame", nil, Minimap)
    holder:SetSize(120, HEIGHT + 6)
    holder:EnableMouse(false)
    holder:SetClampedToScreen(true) -- (a minimap in the corner: the line stays on the screen)
    text = holder:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(BS.Card.Font("BiomeSynergyFontMini", SubZoneTextFont or ZoneTextFont, HEIGHT, "OUTLINE"))
    text:SetPoint("CENTER")
    text:SetTextColor(0.90, 0.88, 0.82)
    text:SetWordWrap(false)
    text:SetJustifyH("CENTER")
    holder:Hide()
    -- a minimap made wider or narrower (an addon's own settings): laid out again
    Minimap:HookScript("OnSizeChanged", function()
        if holder:IsShown() then
            Soon()
        end
    end)
end

local function Refresh()
    due = false
    if not (holder and (On() or MiniText.editing)) then
        if holder then
            holder:Hide()
        end
        return
    end
    under = Find()
    -- (on the frame the name is on: ours goes on that frame too)
    if under then
        local name = under
        under = Below(name)
        if under:GetParent() ~= name:GetParent() then
            under = name
        end
    end
    Settle()
    Fill()
end

-- A moment later, in a job: the minimap's own line changes with the place too, and may come after ours.
function Soon()
    if due then
        return
    end
    due = true
    C_Timer.After(0.3, function()
        BS.Queue.Add("minimap line", Refresh)
    end)
end

function MiniText.Start()
    if not On() then
        return
    end
    Build()
    Soon()
end

-- The place changed, or the setting.
function MiniText.Refresh()
    if On() then
        Build()
    end
    if holder then
        if not On() and not MiniText.editing then
            holder:Hide()
        end
        Soon()
    end
end

-- --- edit mode ---------------------------------------------------------------------------------------

function MiniText.Show(on)
    MiniText.editing = on
    if on then
        Build()
        Refresh()
    elseif holder then
        Refresh()
    end
end

function MiniText.Frame()
    Build()
    return holder
end

function MiniText.Get()
    return DB().miniX or 0, DB().miniY or 0
end

function MiniText.Set(x, y)
    DB().miniX, DB().miniY = x, y
    Hang()
end

function MiniText.Reset()
    MiniText.Set(nil, nil)
end
