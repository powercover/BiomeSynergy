local _, BS = ...

-- Edit mode: what Biome Synergy puts on the screen (the zone card, the biomes under the minimap's name),
-- outlined and free to drag. A bar at the top has the guidelines (the screen's two middle lines: faint, lit
-- while a piece's middle is on one, and pieces stick to them within SNAP) and Done. Esc, a fight, the tour
-- or a reset end it too. Every way out hides the lines, the outlines and the bar.
BS.Edit = {}

local Edit = BS.Edit
local Utils = BS.Utils
local L = BS.L

local SNAP = 5 -- in the screen's units
local FAINT, LIT = 0.16, 0.85

local pieces = {} -- { key, Label(), Frame(), Show(on), Get(), Set(x, y), Reset(), Enabled(), home }
local on, fromGame, fromSettings = false, false, false
local overlay, across, down, bar, hint
local grip -- the drag going on

local function DB()
    return BiomeSynergyDB
end

local function Guides()
    return DB().guides ~= false
end

function Edit.Add(piece)
    pieces[#pieces + 1] = piece
end

function Edit.IsOn()
    return on
end

function Edit.FromGame()
    return on and fromGame
end

-- --- the lines ---------------------------------------------------------------------------------------

local function PaintLine(line, lit)
    if lit then
        local color = Utils.AccentColor()
        line:SetVertexColor(color[1], color[2], color[3], LIT)
    else
        line:SetVertexColor(1, 1, 1, FAINT)
    end
    line:SetShown(Guides())
end

local function Paint(litAcross, litDown)
    PaintLine(across, litAcross)
    PaintLine(down, litDown)
end

-- What's drawn in the accent color, which may have changed since the last time: { texture or text, opacity }.
local tinted = {}

local function Tinted(region, alpha)
    tinted[#tinted + 1] = { region = region, alpha = alpha }
    return region
end

local function Tint()
    local color = Utils.AccentColor()
    for _, item in ipairs(tinted) do
        local set = item.region.SetTextColor or item.region.SetVertexColor
        set(item.region, color[1], color[2], color[3], item.alpha)
    end
end

-- --- dragging ----------------------------------------------------------------------------------------

local function Cursor()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return x / scale, y / scale
end

-- A frame's middle, in the screen's units.
local function Middle(frame)
    local x, y = frame:GetCenter()
    if not (x and y) then
        return nil
    end
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return x * k, y * k
end

local function Follow()
    if not grip then
        return
    end
    local x, y = Cursor()
    local cx, cy = grip.cx + x - grip.sx, grip.cy + y - grip.sy
    local litX, litY = false, false
    if Guides() then
        local mx, my = UIParent:GetCenter()
        if math.abs(cx - mx) <= SNAP then
            cx, litX = mx, true
        end
        if math.abs(cy - my) <= SNAP then
            cy, litY = my, true
        end
        -- a piece with a place of its own (the minimap's line, under the name) sticks to that too
        if grip.hx and not litX and math.abs(cx - grip.hx) <= SNAP then
            cx = grip.hx
        end
        if grip.hy and not litY and math.abs(cy - grip.hy) <= SNAP then
            cy = grip.hy
        end
    end
    local k = grip.k
    grip.piece.Set(math.floor(grip.ox + (cx - grip.cx) * k + 0.5), math.floor(grip.oy + (cy - grip.cy) * k + 0.5))
    Paint(litX, litY)
end

local function Grab(piece)
    local frame = piece.Frame()
    local cx, cy = Middle(frame)
    if not cx then
        return
    end
    local sx, sy = Cursor()
    local ox, oy = piece.Get()
    -- the screen's units to the piece's own (its offsets are in its own scale)
    local k = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    grip = { piece = piece, sx = sx, sy = sy, cx = cx, cy = cy, ox = ox, oy = oy, k = k }
    if piece.home then
        grip.hx, grip.hy = cx - ox / k, cy - oy / k
    end
    Utils.Loop(overlay, "edit mode", Follow)
end

local function Drop()
    if grip then
        Follow()
        grip = nil
    end
    if overlay then
        overlay:SetScript("OnUpdate", nil)
        Paint(false, false)
    end
end

-- --- the outlines --------------------------------------------------------------------------------------

local function Outline(piece)
    if piece.outline then
        return piece.outline
    end
    local frame = piece.Frame()
    local box = CreateFrame("Frame", nil, frame)
    box:SetPoint("TOPLEFT", frame, "TOPLEFT", -4, 4)
    box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, -4)
    box:SetFrameLevel(frame:GetFrameLevel() + 20)
    Tinted(Utils.Pixel(box, "BACKGROUND", 1, 1, 1, 1), 0.06):SetAllPoints()
    for _, edge in ipairs(Utils.Border(box, 1, 1, 1, 1)) do
        Tinted(edge, 0.75)
    end
    local tag = Utils.FontString(box, "OVERLAY", "HighlightSmall")
    if piece.tagBelow then
        tag:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -3) -- (above it is the name it's under)
    else
        tag:SetPoint("BOTTOMLEFT", box, "TOPLEFT", 2, 3)
    end
    tag:SetText(Utils.Upper(piece.Label()))
    Tinted(tag, 1)
    piece.outline = box
    return box
end

local function Unlock(piece)
    local frame = piece.Frame()
    Outline(piece):Show()
    frame:EnableMouse(true)
    frame:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            Grab(piece)
        end
    end)
    frame:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            piece.Reset()
        else
            Drop()
        end
    end)
end

local function Lock(piece)
    if piece.outline then
        piece.outline:Hide()
    end
    local frame = piece.Frame()
    frame:EnableMouse(false)
    frame:SetScript("OnMouseDown", nil)
    frame:SetScript("OnMouseUp", nil)
end

-- --- the bar ------------------------------------------------------------------------------------------

local function Build()
    if overlay then
        return
    end
    overlay = CreateFrame("Frame", nil, UIParent)
    overlay:SetAllPoints()
    overlay:SetFrameStrata("DIALOG")
    overlay:SetFrameLevel(40)
    overlay:EnableMouse(false)
    overlay:Hide()
    across = Utils.Pixel(overlay, "OVERLAY", 1, 1, 1, 1)
    across:SetPoint("LEFT", overlay, "LEFT", 0, 0)
    across:SetPoint("RIGHT", overlay, "RIGHT", 0, 0)
    across:SetHeight(2)
    down = Utils.Pixel(overlay, "OVERLAY", 1, 1, 1, 1)
    down:SetPoint("TOP", overlay, "TOP", 0, 0)
    down:SetPoint("BOTTOM", overlay, "BOTTOM", 0, 0)
    down:SetWidth(2)

    bar = CreateFrame("Frame", "BiomeSynergyEditBar", UIParent)
    bar:SetSize(380, 44)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -14)
    bar:SetFrameStrata("FULLSCREEN_DIALOG")
    bar:EnableMouse(true)
    bar:Hide()
    Utils.Pixel(bar, "BACKGROUND", 0.05, 0.05, 0.06, 0.94):SetAllPoints()
    Utils.Border(bar, 0.22, 0.22, 0.24, 1)
    local mark = Tinted(Utils.Pixel(bar, "ARTWORK", 1, 1, 1, 1), 1)
    mark:SetSize(2, 16)
    mark:SetPoint("LEFT", bar, "LEFT", 14, 0)
    local title = Utils.FontString(bar, "OVERLAY", "Highlight")
    title:SetPoint("LEFT", mark, "RIGHT", 10, 0)
    title:SetText(Utils.Upper(L["Edit mode"]))

    -- the guidelines switch, as the settings draw a checkbox
    local switch = CreateFrame("Button", nil, bar)
    switch:SetSize(118, 24)
    switch:SetPoint("LEFT", bar, "LEFT", 150, 0)
    local box = Utils.Pixel(switch, "BACKGROUND", 0.16, 0.16, 0.17, 1)
    box:SetSize(18, 18)
    box:SetPoint("LEFT", switch, "LEFT", 0, 0)
    Utils.Border(switch, 0.22, 0.22, 0.24, 1, box)
    local fill = Tinted(Utils.Pixel(switch, "ARTWORK", 1, 1, 1, 1), 1)
    fill:SetSize(10, 10)
    fill:SetPoint("CENTER", box, "CENTER", 0, 0)
    local label = Utils.FontString(switch, "OVERLAY", "Highlight")
    label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    label:SetText(L["Guidelines"])
    switch:SetScript("OnClick", Utils.Protect("edit mode", function()
        DB().guides = not Guides()
        fill:SetShown(Guides())
        Paint(false, false)
    end))
    local done = Utils.CreateFlatButton(bar, 80, 26)
    done:SetPoint("RIGHT", bar, "RIGHT", -9, 0)
    done:SetText(L["Done"])
    bar.Refresh = function()
        fill:SetShown(Guides())
        -- as long as its words are, in any language and at any text size
        local at = math.max(150, 26 + (title:GetUnboundedStringWidth() or 0) + 24)
        local wide = 26 + (label:GetUnboundedStringWidth() or 0)
        local button = math.max(80, (done:GetFontString():GetUnboundedStringWidth() or 0) + 28)
        switch:SetPoint("LEFT", bar, "LEFT", at, 0)
        switch:SetWidth(wide)
        done:SetWidth(button)
        bar:SetWidth(math.max(380, at + wide + 24 + button + 9))
    end
    done:SetScript("OnClick", function()
        Edit.Stop()
    end)

    hint = Utils.FontString(bar, "OVERLAY", "HighlightSmall")
    hint:SetPoint("TOP", bar, "BOTTOM", 0, -6)
    hint:SetText(L["Drag to move. Right-click puts it back."])
    hint:SetTextColor(0.75, 0.75, 0.78)

    -- Esc closes it, as it does the game's windows
    table.insert(UISpecialFrames, "BiomeSynergyEditBar")
    bar:SetScript("OnHide", function()
        if on and not fromGame then
            Edit.Stop(true)
        end
    end)
end

-- --- in and out -----------------------------------------------------------------------------------------

-- `source`: "game" (the game's Edit Mode, which has its own bar and closes it), "settings" (they open again
-- after Done), or nil.
function Edit.Start(source)
    if on then
        return
    end
    if Utils.InFight() then
        Utils.Print(L["Edit mode waits until the fight is over."])
        return
    end
    Build()
    on, fromGame, fromSettings = true, source == "game", source == "settings"
    if not fromGame then
        BS.Settings.Hide()
    end
    for _, piece in ipairs(pieces) do
        if piece.Enabled() then
            Utils.Protect("edit mode " .. piece.key, function()
                piece.Show(true)
                Unlock(piece)
            end)()
        end
    end
    overlay:Show()
    Tint()
    Paint(false, false)
    bar.Refresh()
    bar:SetShown(not fromGame)
end

-- Every step on its own: one piece failing can't leave a line, an outline or the bar on the screen. The settings come
-- back only after Done, not `quietly`: a fight, a loading screen, Esc or Alt+Z end it too, and nobody asked for them.
function Edit.Stop(quietly)
    local was, back = on, fromSettings and not quietly
    on, fromGame, fromSettings = false, false, false
    grip = nil
    if overlay then
        overlay:SetScript("OnUpdate", nil)
        overlay:Hide()
    end
    if bar then
        bar:Hide()
    end
    for _, piece in ipairs(pieces) do
        Utils.Protect("edit mode " .. piece.key, function()
            if piece.outline then
                Lock(piece)
            end
            if was then
                piece.Show(false)
            end
        end)()
    end
    if was and back and not InCombatLockdown() then
        BS.Settings.Open()
    end
end

-- --- what it moves ----------------------------------------------------------------------------------------

Edit.Add({
    key = "card",
    Label = function() -- (asked for as it's shown: the chosen language is known only once the saved settings are)
        return L["Zone card"]
    end,
    Frame = function()
        return BS.Card.Frame()
    end,
    Show = function(show)
        BS.Card.Unlock(show, fromGame)
    end,
    Get = function()
        return DB().cardX or 0, DB().cardY or 232
    end,
    Set = function(x, y)
        DB().cardX, DB().cardY = x, y
        BS.Card.Place()
    end,
    Reset = function()
        DB().cardX, DB().cardY = nil, nil
        BS.Card.Place()
    end,
    Enabled = function()
        return DB().card ~= false
    end,
})

Edit.Add({
    key = "minimap",
    Label = function()
        return L["Biomes on the minimap"]
    end,
    home = true,
    tagBelow = true,
    Frame = function()
        return BS.MiniText.Frame()
    end,
    Show = function(show)
        BS.MiniText.Show(show)
    end,
    Get = function()
        return BS.MiniText.Get()
    end,
    Set = function(x, y)
        BS.MiniText.Set(x, y)
    end,
    Reset = function()
        BS.MiniText.Reset()
    end,
    Enabled = function()
        return DB().miniText ~= false and Minimap ~= nil
    end,
})
