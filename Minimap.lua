local addonName, BS = ...

-- The minimap button: a small round window onto the place you're in, alive like the card's picture.
-- Pointing at it shows everything the card said, for when you missed it.
BS.Minimap = {}

local Utils = BS.Utils
local L = BS.L
local Button = BS.Minimap
local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"
local SMALL = MEDIA .. "Small\\" -- (the button is always there: its pictures are its own size)
-- How far outside the minimap's edge the button's center sits, as LibDBIcon-1.0 places them.
local EDGE_OFFSET = 5
local FALLBACK_RADIUS = 80
local DEFAULT_ANGLE = 205
local FRAMES = 20 -- a second: smooth enough at this size, and cheap
local SIZE = 34
local GLOW = 1.36 -- the light around the ring, by the button's size

-- Which quarters of the minimap are round (GetMinimapShape, set by minimap addons): right-bottom,
-- left-bottom, right-top, left-top. In a square quarter the button follows the edges instead.
local MINIMAP_SHAPES = {
    ["ROUND"] = { true, true, true, true },
    ["SQUARE"] = { false, false, false, false },
    ["CORNER-TOPLEFT"] = { false, false, false, true },
    ["CORNER-TOPRIGHT"] = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
    ["SIDE-LEFT"] = { false, true, false, true },
    ["SIDE-RIGHT"] = { true, false, true, false },
    ["SIDE-TOP"] = { false, false, true, true },
    ["SIDE-BOTTOM"] = { true, true, false, false },
    ["TRICORNER-TOPLEFT"] = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

local button, scene, popup
local hovered = false
local fighting = InCombatLockdown() -- (a /reload in a fight; Core.lua tells the rest)

local function DB()
    return BiomeSynergyDB
end

-- --- the button ----------------------------------------------------------------------------------

-- Held by a minimap button addon: on another frame, or on the minimap but placed or sized by it (EllesmereUI's
-- row leaves it on the minimap). That addon places it then; ours never takes it back.
local placing, moved = false, false

local function Held()
    if button:GetParent() ~= Minimap or moved then
        return true
    end
    local width = button:GetWidth()
    return Utils.IsUsableNumber(width) and math.abs(width - SIZE) > 1
end

local function Place()
    if Held() then
        return
    end
    local rad = math.rad(DB().minimapAngle or DEFAULT_ANGLE)
    local x, y = math.cos(rad), math.sin(rad)
    local width, height = Minimap:GetWidth(), Minimap:GetHeight()
    local w = width and width > 0 and width / 2 + EDGE_OFFSET or FALLBACK_RADIUS
    local h = height and height > 0 and height / 2 + EDGE_OFFSET or FALLBACK_RADIUS
    local quarter = 1 + (x < 0 and 1 or 0) + (y > 0 and 2 or 0)
    local shape = type(GetMinimapShape) == "function" and GetMinimapShape() or "ROUND"
    if (MINIMAP_SHAPES[shape] or MINIMAP_SHAPES.ROUND)[quarter] then
        x, y = x * w, y * h
    else
        x = math.max(-w, math.min(x * (math.sqrt(2 * w * w) - 10), w))
        y = math.max(-h, math.min(y * (math.sqrt(2 * h * h) - 10), h))
    end
    placing = true
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
    placing = false
end

-- "Moving picture" (settings): always, while pointed at, or never.
local function Moves()
    local mode = DB().minimapMotion or "always"
    if fighting and not hovered then
        return false -- (every frame of a fight is the fight's)
    end
    return mode == "always" or (mode == "hover" and hovered)
end

local function ApplyMotion()
    if not scene then
        return
    end
    if Moves() then
        if not scene.running then
            scene.running = true
            scene:Run(FRAMES)
        end
    elseif scene.running then
        scene.running = false
        scene:Halt()
    end
end

-- A fight begins (told, not asked: the game says so a moment before it counts as one) or ends.
function Button.Rest(fight)
    fighting = fight
    ApplyMotion()
end

-- (whether it shows, and how clearly, is set only where that's ours to say: a minimap addon may have put it away in a
-- group of its own, as EllesmereUI does, and showing it again would take it out of there)
local faded, off = false, false

local function ApplyFade()
    local fade = DB().fadeMinimap == true
    if fade or faded then
        faded = fade
        button:SetAlpha(fade and not hovered and 0.35 or 1)
    end
end

local function Popup(owner)
    if DB().minimapPopup ~= false then
        Button.ShowPopup(owner)
    end
end

local function HidePopup()
    if popup then
        popup:Hide()
        popup.owner = nil
    end
end

local function RunClick(mouseButton)
    BS.Queue.Finish()
    if mouseButton == "RightButton" then
        HidePopup()
        BS.Settings.Toggle()
    else
        BS.ShowPlace()
    end
end

-- The picture fills the button at any size. On the minimap it's round, in its ring; held by another addon
-- (in a row or box of its own), a plain square picture like the buttons beside it, 3 inside the box.
local held

local function Fit()
    local width = button:GetWidth()
    if not (Utils.IsUsableNumber(width) and width > 0) then
        return
    end
    local now = Held()
    scene.canvas:SetScale((now and math.max(1, width - 6) or width) / 40)
    if now ~= held then
        held = now
        scene.mask:SetTexture(now and "Interface\\Buttons\\WHITE8X8" or SMALL .. "Round", "CLAMPTOBLACKADDITIVE",
            "CLAMPTOBLACKADDITIVE", "TRILINEAR")
        button.ring:SetShown(not now)
        button.glow:SetShown(not now)
    end
    button.glow:SetSize(width * GLOW, width * GLOW)
end

local function Build()
    button = CreateFrame("Button", "BiomeSynergyMinimapButton", Minimap)
    button:SetSize(SIZE, SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    scene = BS.Scene.New(button, { width = 40, height = 40, mask = "Round", parts = "mini", density = 0.22, grain = 0.42, sweep = 1.4,
        small = true })
    scene.canvas:SetScale(SIZE / 40)
    scene.canvas:SetPoint("CENTER")
    local front = CreateFrame("Frame", nil, button)
    front:SetAllPoints()
    front:SetFrameLevel(button:GetFrameLevel() + 4)
    button.ring = front:CreateTexture(nil, "ARTWORK")
    button.ring:SetTexture(SMALL .. "Ring", "CLAMP", "CLAMP", "TRILINEAR")
    button.ring:SetAllPoints()
    -- Minimap button addons (EllesmereUI's row, its group) take an icon to fit into their box: one that shows
    -- nothing, so they leave the living picture alone; Fit sizes that to the box.
    button.icon = Utils.Pixel(button, "BACKGROUND", 0, 0, 0, 0)
    button.icon:SetAllPoints()
    button.glow = button:CreateTexture(nil, "BACKGROUND")
    button.glow:SetTexture(SMALL .. "RingGlow", "CLAMP", "CLAMP", "TRILINEAR")
    button.glow:SetBlendMode("ADD")
    button.glow:SetSize(SIZE * GLOW, SIZE * GLOW)
    button.glow:SetPoint("CENTER")
    button.glow:SetAlpha(0)

    button:SetScript("OnClick", Utils.Protect("minimap button", function(self, mouseButton)
        -- the release that ends a drag isn't a click
        local stopped = self.dragStopped
        self.dragStopped = nil
        if not (self.dragging or (stopped and GetTime() - stopped < 0.2)) then
            RunClick(mouseButton)
        end
    end))
    button:SetScript("OnDragStart", function(self)
        if DB().lockMinimap or Held() then
            return
        end
        HidePopup()
        self.dragging = true
        Utils.Loop(self, "minimap button", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            if mx and scale and scale > 0 then
                DB().minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
                Place()
            end
        end)
    end)
    local function Drop()
        if button.dragging then
            button.dragging, button.dragStopped = false, GetTime()
            button:SetScript("OnUpdate", nil)
        end
    end
    button:SetScript("OnDragStop", Drop)
    button:SetScript("OnEnter", Utils.Protect("minimap button", function(self)
        hovered = true
        ApplyFade()
        ApplyMotion()
        Button.Glow()
        Popup(self)
    end))
    button:SetScript("OnLeave", Utils.Protect("minimap button", function()
        hovered = false
        ApplyFade()
        ApplyMotion()
        Button.Glow()
        HidePopup()
    end))
    button:SetScript("OnHide", function()
        HidePopup()
        Drop() -- (hidden in mid-drag, the game may never say it ended)
    end)
    button:SetScript("OnSizeChanged", Fit)
    -- another addon placing it (not our own Place)
    hooksecurefunc(button, "SetPoint", function()
        if not placing and not moved then
            moved = true
            Fit()
        end
    end)
    button:HookScript("OnShow", Fit)
    Minimap:HookScript("OnSizeChanged", Utils.Protect("minimap button", Place))
    Fit()
end

-- A quiet light around the ring while gear is awake here; a little more under the pointer.
function Button.Glow()
    if not button then
        return
    end
    local color = BS.Place.Color()
    button.glow:SetVertexColor(color[1], color[2], color[3])
    button.glow:SetAlpha((BS.Synergy.CountAwake() > 0 and 0.42 or 0) + (hovered and 0.25 or 0))
end

-- Shows or hides the button as the settings say.
function Button.Apply(reposition)
    if DB().showMinimap == false then
        if button then
            off = true
            button:Hide()
        end
        return
    end
    local fresh = not button
    if fresh then
        Build()
    end
    if fresh or reposition then
        Place()
    end
    if off then
        off = false
        button:Show()
    end
    if fresh then
        local now = BS.Place.now
        scene:Prepare(now.biomes, now.night, now.water)
        scene:SetLook(now.biomes, now.night, now.water, true, now.glow)
    end
    ApplyFade()
    ApplyMotion()
    Button.Glow()
end

function Button.ResetPosition()
    DB().minimapAngle = DEFAULT_ANGLE
    if button then
        Place()
    end
end

-- The place changed: the little window changes with it.
function Button.Refresh()
    if button then
        local now = BS.Place.now
        scene:SetLook(now.biomes, now.night, now.water, not scene.running, now.glow)
        Button.Glow()
    end
    Button.RefreshPopup()
end

function Button.RefreshPopup()
    if popup and popup:IsShown() then
        Button.LayPopup()
    end
end

-- --- the popup -----------------------------------------------------------------------------------

local POPUP_W, PAD, VIEW_H = 320, 12, 78
local ROOM = POPUP_W - 2 * PAD
local bigger = 0 -- how much bigger than usual the letters are (settings): the lines stand further apart then
local MOST = 10 -- items the popup shows: a whole wardrobe of such gear would run off the screen
local rows, actions, share = {}, {}, {}
local packed, packedMore = {}, {} -- the bags' gear for here
local ACTIONS = { { "Left-click", "Show this place again" }, { "Right-click", "Settings" }, { "Drag", "Move this button" } }

local function Line(font, r, g, b)
    local text = Utils.FontString(popup.front, "OVERLAY", font)
    text:SetTextColor(r, g, b)
    text:SetJustifyH("LEFT")
    return text
end

local function Row(index)
    local row = rows[index]
    if not row then
        row = {}
        row.icon = popup.front:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(28, 28)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.edge = popup.front:CreateTexture(nil, "OVERLAY")
        row.edge:SetTexture(MEDIA .. "IconEdge", "CLAMP", "CLAMP", "TRILINEAR")
        row.edge:SetPoint("CENTER", row.icon, "CENTER")
        row.edge:SetSize(31, 31)
        row.name = Line("Highlight", 1, 1, 1)
        row.name:SetPoint("RIGHT", popup, "RIGHT", -PAD, 0)
        row.name:SetWordWrap(false)
        row.effect = Line("HighlightSmall", 0.8, 0.8, 0.82)
        row.effect:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.effect:SetPoint("RIGHT", popup, "RIGHT", -PAD, 0)
        row.effect:SetWordWrap(false)
        rows[index] = row
    end
    return row
end

local function BuildPopup()
    popup = CreateFrame("Frame", "BiomeSynergyMinimapPopup", UIParent)
    popup:SetFrameStrata("TOOLTIP")
    popup:SetClampedToScreen(true)
    popup:SetSize(POPUP_W, 200)
    popup:SetPoint("CENTER") -- (somewhere: its texts can be measured before it's first shown)
    popup:Hide()
    for step, alpha in ipairs({ 0.22, 0.14, 0.07 }) do
        local shadow = Utils.Pixel(popup, "BACKGROUND", 0, 0, 0, alpha)
        shadow:SetDrawLayer("BACKGROUND", -8)
        shadow:SetPoint("TOPLEFT", -2 * step, 2 * step)
        shadow:SetPoint("BOTTOMRIGHT", 2 * step, -2 * step)
    end
    local body = Utils.Pixel(popup, "BACKGROUND", 0.055, 0.055, 0.065, 0.97)
    body:SetDrawLayer("BACKGROUND", -7)
    body:SetAllPoints()
    -- the picture, the card's own at a smaller size
    popup.scene = BS.Scene.New(popup, { width = (POPUP_W - 2) / (VIEW_H / 120), height = 120, mask = "Pane", density = 0.45,
        spread = 0.60 })
    popup.scene.canvas:SetScale(VIEW_H / 120)
    popup.scene.canvas:SetPoint("TOP", popup, "TOP", 0, -1)
    popup.front = CreateFrame("Frame", nil, popup)
    popup.front:SetAllPoints()
    popup.front:SetFrameLevel(popup:GetFrameLevel() + 5)
    Utils.Border(popup.front, 0.24, 0.24, 0.27, 1)
    popup.shade = popup.front:CreateTexture(nil, "BACKGROUND")
    popup.shade:SetTexture(MEDIA .. "Horizon")
    popup.shade:SetVertexColor(0.055, 0.055, 0.065, 0.95)
    popup.shade:SetPoint("TOPLEFT", popup, "TOPLEFT", 1, -24)
    popup.shade:SetPoint("BOTTOMRIGHT", popup, "TOPRIGHT", -1, -VIEW_H - 1)
    -- the biomes stand on the line under the picture, the name on the biomes: two lines of them, or bigger letters in
    -- the settings, push the name up
    popup.words = Line("HighlightSmall", 0.85, 0.85, 0.86)
    popup.words:SetPoint("BOTTOMLEFT", popup, "TOPLEFT", PAD, -VIEW_H + 4)
    popup.words:SetWidth(ROOM)
    popup.words:SetSpacing(2)
    popup.title = Line("NormalLarge", 1, 0.93, 0.78)
    popup.title:SetPoint("BOTTOMLEFT", popup.words, "TOPLEFT", 0, 4)
    popup.title:SetWidth(ROOM)
    popup.title:SetWordWrap(false)
    popup.rule = Utils.Pixel(popup.front, "ARTWORK", 1, 1, 1, 0.9)
    popup.rule:SetHeight(1)
    popup.rule:SetPoint("TOPLEFT", popup, "TOPLEFT", 1, -VIEW_H - 1)
    popup.rule:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -1, -VIEW_H - 1)
    popup.time = Line("HighlightSmall", 0.62, 0.62, 0.66)
    popup.empty = Line("HighlightSmall", 0.62, 0.62, 0.66)
    popup.empty:SetWidth(ROOM)
    popup.empty:SetWordWrap(true)
    popup.awake = Line("NormalSmall", 0.66, 0.66, 0.70)
    popup.asleep = Line("NormalSmall", 0.66, 0.66, 0.70)
    popup.bags = Line("NormalSmall", 0.66, 0.66, 0.70)
    popup.others = Line("HighlightSmall", 0.62, 0.62, 0.66)
    popup.divider = Utils.Pixel(popup.front, "ARTWORK", 1, 1, 1, 0.08)
    popup.divider:SetHeight(1)
    for index, action in ipairs(ACTIONS) do
        local line = { text = Line("HighlightSmall", 0.90, 0.90, 0.92), key = Line("NormalSmall", 1, 1, 1) }
        line.key:SetText(L[action[1]])
        actions[index] = line
    end
    popup:SetScript("OnHide", function()
        popup.scene:Idle()
    end)
end

local function Minutes(minutes)
    if minutes >= 60 then
        return string.format(L["%dh %dm"], math.floor(minutes / 60), minutes % 60)
    end
    return string.format(L["%dm"], math.max(1, minutes))
end

local function PaintRow(row, entry, y)
    local name, icon, r, g, b = BS.Synergy.Item(entry)
    row.icon:SetTexture(icon)
    row.icon:SetDesaturated(not entry.awake)
    row.icon:SetPoint("TOPLEFT", popup, "TOPLEFT", PAD, -y - bigger)
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 9, bigger)
    local dim = entry.awake and 1 or 0.6
    row.edge:SetVertexColor(r * dim, g * dim, b * dim)
    Utils.Fit(row.name, name, ROOM - 38)
    row.name:SetTextColor(r * dim, g * dim, b * dim)
    local text
    if entry.awake then
        text = BS.Synergy.Effect(entry.data, true, "ffffe2a0")
        if entry.data.use then
            text = text .. "|cff9a9aa0  " .. L["use it here"] .. "|r"
        end
        if entry.proven then
            text = text .. "  |cff7fb27a" .. L["buff seen"] .. "|r"
        end
    else
        text = "|cff9a9aa0" .. string.format(L["Waits for: %s"], BS.Synergy.Needs(entry.data)) .. "|r"
    end
    Utils.Fit(row.effect, text, ROOM - 38)
    row.icon:Show()
    row.edge:Show()
    row.name:Show()
    row.effect:Show()
end

function Button.LayPopup()
    local now = BS.Place.now
    local accent = Utils.AccentColor()
    popup.scene:SetLook(now.biomes, now.night, now.water, popup.fresh, now.glow)
    popup.fresh = false
    bigger = math.max(0, Utils.FontOffset())
    Utils.Fit(popup.title, now.zone, ROOM)
    local list, words, scale = BS.Place.WordList(), L["No biome here that gear answers to"], 1
    if #list > 0 then
        words, scale = BS.Place.Lay(popup.words, list, ROOM - 2, 0.94)
    end
    popup.words:SetTextScale(scale)
    popup.words:SetText(words)
    -- (the dark behind them reaches as high as they do)
    popup.shade:SetPoint("TOPLEFT", popup, "TOPLEFT", 1, math.min(-1, (popup.words:GetStringHeight() or 10) + bigger - 34))
    popup.rule:SetVertexColor(accent[1], accent[2], accent[3])
    local y = VIEW_H + 12
    popup.time:SetPoint("TOPLEFT", popup, "TOPLEFT", PAD, -y)
    local left, time = BS.Place.UntilTurn(), now.night and L["Night"] or L["Day"]
    if left then
        time = string.format(now.night and L["Night, day breaks in %s"] or L["Day, night falls in %s"], Minutes(left))
    end
    if now.water > 0 then
        time = time .. "  " .. Utils.Dot() .. "  " .. (now.water == 2 and L["Under water"] or L["Swimming"])
    end
    Utils.Fit(popup.time, time, ROOM)
    y = y + 20 + bigger
    local worn, used = BS.Synergy.worn, 0
    -- what's awake, what rests, and what the bags hold for here
    BS.Synergy.BagsHere(packed, "place")
    for _, entry in ipairs(BS.Synergy.BagsHere(packedMore, "time")) do
        packed[#packed + 1] = entry
    end
    for _, entry in ipairs(BS.Synergy.BagsHere(packedMore, "water")) do
        packed[#packed + 1] = entry
    end
    -- (what's awake first of all, then the bags', and what rests as far as there's room; the others are counted)
    local awake = BS.Synergy.CountAwake()
    share[1] = math.min(awake, MOST)
    share[3] = math.min(#packed, MOST - share[1])
    share[2] = math.min(#worn - awake, MOST - share[1] - share[3])
    for pass = 1, 3 do
        local heading, any, left = pass == 1 and popup.awake or pass == 2 and popup.asleep or popup.bags, false, share[pass]
        for _, entry in ipairs(pass == 3 and packed or worn) do
            if left > 0 and (pass == 3 or entry.awake == (pass == 1)) then
                left = left - 1
                if not any then
                    any = true
                    heading:SetText(Utils.Upper(pass == 1 and L["Awake here"] or pass == 2 and L["Resting"] or L["In your bags, for here"]))
                    heading:SetPoint("TOPLEFT", popup, "TOPLEFT", PAD, -y - 4)
                    y = y + 22 + bigger
                end
                used = used + 1
                PaintRow(Row(used), entry, y)
                y = y + 35 + 2 * bigger
            end
        end
        heading:SetShown(any)
    end
    for index = used + 1, #rows do
        local row = rows[index]
        row.icon:Hide()
        row.edge:Hide()
        row.name:Hide()
        row.effect:Hide()
    end
    local others = #worn + #packed - used
    popup.others:SetShown(others > 0)
    if others > 0 then
        popup.others:SetText("+" .. others)
        popup.others:SetPoint("TOPLEFT", popup, "TOPLEFT", PAD + 37, -y)
        y = y + 16 + bigger
    end
    popup.empty:SetShown(used == 0)
    if used == 0 then
        popup.empty:SetText(L["Nothing you wear answers to a biome, the night or water yet."])
        popup.empty:SetPoint("TOPLEFT", popup, "TOPLEFT", PAD, -y)
        y = y + (popup.empty:GetStringHeight() or 12) + 8
    end
    y = y + 4
    popup.divider:SetPoint("TOPLEFT", popup, "TOPLEFT", PAD, -y)
    popup.divider:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -PAD, -y)
    y = y + 9
    for index, line in ipairs(actions) do
        local shown = index < 3 or not popup.compartment
        line.text:SetShown(shown)
        line.key:SetShown(shown)
        if shown then
            line.text:SetPoint("TOPLEFT", popup, "TOPLEFT", PAD, -y)
            line.key:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -PAD, -y)
            line.key:SetTextColor(accent[1], accent[2], accent[3])
            Utils.Fit(line.text, L[ACTIONS[index][2]], ROOM - 14 - (line.key:GetUnboundedStringWidth() or 0))
            y = y + 17 + bigger
        end
    end
    popup:SetHeight(y + 7)
end

function Button.ShowPopup(owner, compartment)
    if not popup then
        BuildPopup()
    end
    popup.owner, popup.compartment, popup.fresh = owner, compartment == true, true
    popup:ClearAllPoints()
    local x, y = owner:GetCenter()
    local scale = owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local right = x and x * scale > UIParent:GetWidth() / 2
    local vertical = y and y * scale > UIParent:GetHeight() / 2 and "TOP" or "BOTTOM"
    popup:SetPoint(vertical .. (right and "RIGHT" or "LEFT"), owner, vertical .. (right and "LEFT" or "RIGHT"), right and -8 or 8, 0)
    popup:Show() -- (before it's laid out: the game measures a text right only where it shows)
    Button.LayPopup()
    popup.scene:Run(30)
end

-- --- the addon compartment, and data bars --------------------------------------------------------

-- Blizzard's menu calls these (the .toc names them): an error in one is noted, never passed back.
BiomeSynergy_OnAddonCompartmentClick = Utils.Protect("addon compartment", function(_, mouseButton)
    HidePopup()
    RunClick(mouseButton)
end)

BiomeSynergy_OnAddonCompartmentEnter = Utils.Protect("addon compartment", function(_, menuButton)
    BS.Queue.Finish()
    if menuButton and DB().minimapPopup ~= false then
        Button.ShowPopup(menuButton, true)
    end
end)

BiomeSynergy_OnAddonCompartmentLeave = Utils.Protect("addon compartment", HidePopup)

local broker

function Button.RegisterBroker()
    local ldb = type(LibStub) == "table" and LibStub("LibDataBroker-1.1", true) or nil
    if broker or not ldb then
        return
    end
    broker = ldb:NewDataObject(addonName, {
        type = "data source", label = "Biome Synergy", text = "", icon = MEDIA .. "Icon",
        OnClick = Utils.Protect("data bar", function(_, mouseButton)
            HidePopup()
            RunClick(mouseButton)
        end),
        OnEnter = Utils.Protect("data bar", function(frame)
            Button.ShowPopup(frame, true)
        end),
        OnLeave = Utils.Protect("data bar", HidePopup),
    })
    Button.RefreshBroker()
end

function Button.RefreshBroker()
    if broker then
        local first = BS.Place.now.names[1]
        broker.text = first and L[BS.Place.INFO[first].name] or BS.Place.now.zone
    end
end
