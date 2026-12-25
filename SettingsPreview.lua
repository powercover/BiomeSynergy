local _, BS = ...

-- Pointing at an option shows a small sketch of the screen beside it, the part that option changes lit in the
-- accent color, with a line saying what it does (as in Better Great Vault). Pointing changes nothing. The sketch
-- is flat shapes and a few words on one card, made the first time it shows; its pieces are kept and used again.
BS.SettingsPreview = {}

local Preview = BS.SettingsPreview
local Utils = BS.Utils
local L = BS.L

local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CANVAS_W, CANVAS_H = 300, 170
local PAD = 12
local BAR_H = 3
local DELAY = 0.18 -- a short rest on an option first, as a tooltip waits

local SK_FILL = { 0.10, 0.10, 0.11 }
local SK_EDGE = { 0.19, 0.19, 0.21 }
local SK_LINE = { 0.26, 0.26, 0.28 }
local WORLD = { 0.055, 0.06, 0.065 }
local PICTURE = { 0.20, 0.24, 0.28 }

local card, canvas, page
local hl, litFill = { 0.85, 0.65, 0.2 }, { 0.28, 0.23, 0.11 }
local textures, labels = {}, {}
local usedTextures, usedLabels = 0, 0
local token = 0

local function InCombat()
    return InCombatLockdown() == true
end

-- --- drawing -----------------------------------------------------------------------------------------

local function Texture(file)
    usedTextures = usedTextures + 1
    local texture = textures[usedTextures]
    if not texture then
        texture = canvas:CreateTexture(nil, "ARTWORK")
        textures[usedTextures] = texture
    end
    texture:SetTexture(file)
    texture:SetTexCoord(0, 1, 0, 1)
    texture:ClearAllPoints()
    texture:Show()
    return texture
end

local function Fill(x, y, w, h, color, alpha, file)
    local texture = Texture(file or WHITE)
    -- (what comes later lies over what came before: the layers only go up)
    texture:SetDrawLayer(usedTextures == 1 and "BACKGROUND" or "ARTWORK", math.min(7, math.floor(usedTextures / 9)))
    texture:SetVertexColor(color[1], color[2], color[3], alpha or 1)
    texture:SetPoint("TOPLEFT", canvas, "TOPLEFT", x, -y)
    texture:SetSize(math.max(1, w), math.max(1, h))
    return texture
end

local function Edges(x, y, w, h, color, alpha)
    Fill(x, y, w, 1, color, alpha)
    Fill(x, y + h - 1, w, 1, color, alpha)
    Fill(x, y, 1, h, color, alpha)
    Fill(x + w - 1, y, 1, h, color, alpha)
end

-- A part of the screen: lit, or one of the grays around it.
local function Part(x, y, w, h, lit, alpha)
    Fill(x, y, w, h, lit and litFill or SK_FILL, alpha)
    Edges(x, y, w, h, lit and hl or SK_EDGE, alpha)
end

local function Disc(cx, cy, r, color, alpha)
    return Fill(cx - r, cy - r, r * 2, r * 2, color, alpha, MEDIA .. "Small\\Round")
end

local function Label(x, y, text, color, alpha)
    usedLabels = usedLabels + 1
    local label = labels[usedLabels]
    if not label then
        label = canvas:CreateFontString(nil, "OVERLAY")
        label:SetFontObject(Utils.Font("HighlightSmall"))
        labels[usedLabels] = label
    end
    label:ClearAllPoints()
    label:SetPoint("TOP", canvas, "TOPLEFT", x, -y)
    label:SetText(text)
    label:SetTextColor(color[1], color[2], color[3], alpha or 1)
    label:SetTextScale(7.2 / (10 + Utils.FontOffset())) -- (small as the sketch, whatever the text size)
    label:Show()
    return label
end

local function Clear()
    for index = 1, usedTextures do
        textures[index]:Hide()
    end
    for index = 1, usedLabels do
        labels[index]:Hide()
    end
    usedTextures, usedLabels = 0, 0
end

-- The screen: the game's own parts in gray, ours lit as `o` asks.
--   card ("lit", "picture" or true), line, chips ("lit", "gray", "bag"), bars, faded (the interface away),
--   name (the line under the minimap's name), button, popup, auras, map (gear: the line under the biomes), size (the
--   card's arrows), land (the line over the card's name), tip ("panel", "inside" or "off": an item's tooltip over a bag)
local function Screen(o)
    local ui = o.faded and 0.18 or 1
    Fill(0, 0, CANVAS_W, CANVAS_H, WORLD)
    -- the game's interface
    Part(8, 8, 50, 13, false, ui)
    Part(8, 116, 74, 38, false, ui)
    Part(98, 152, 104, 9, false, ui)
    for index = 0, 2 do
        Part(186 + index * 10, 8, 8, 8, o.auras, ui)
    end
    -- the minimap, its name, and what we put there
    Disc(270, 44, 23, SK_EDGE, ui)
    Disc(270, 44, 21, SK_FILL, ui)
    Label(270, 6, "Winterspring", SK_LINE, ui)
    Fill(246, 16, 48, 2, o.name and hl or SK_LINE, ui)
    Disc(248, 64, 5, o.button and hl or SK_LINE, ui)
    if o.popup then
        Part(150, 48, 88, 64, true)
        Fill(156, 54, 76, 14, PICTURE)
        for index = 0, 2 do
            Fill(156, 74 + index * 11, 50 - index * 8, 3, hl, 0.8)
        end
    end
    -- the world map
    if o.map then
        local biomes = o.gear and SK_LINE or hl
        Part(36, 22, 176, 120, false)
        Fill(40, 26, 168, 112, { 0.12, 0.11, 0.09 })
        Label(124, 56, "Duskwood", SK_LINE)
        Fill(96, 70, 56, 2, biomes)
        if o.gear then
            for index = 0, 1 do
                Fill(88 + index * 38, 78, 6, 6, hl)
                Fill(97 + index * 38, 80, 24, 2, hl)
            end
        end
        return
    end
    -- an item in a bag, its tooltip, and the places that wake it: in a panel of ours, or in the tooltip
    if o.tip then
        local high = o.tip == "inside" and 78 or 44
        Part(196, 96, 92, 50, false)
        for index = 0, 7 do
            Fill(201 + index % 4 * 21, 101 + math.floor(index / 4) * 21, 17, 17, index == 1 and hl or SK_LINE, index == 1 and 0.7 or 0.6)
        end
        Part(134, 102 - high, 88, high, false)
        Fill(140, 108 - high, 42, 4, { 0.6, 0.6, 0.6 })
        Fill(140, 116 - high, 70, 2, SK_LINE)
        Fill(140, 122 - high, 56, 2, SK_LINE)
        if o.tip ~= "off" then
            Fill(140, 131 - high, 26, 3, hl)
            Fill(188, 131 - high, 28, 3, SK_LINE)
        end
        if o.tip == "inside" then
            for index = 0, 3 do
                Fill(140, 139 - high + index * 8, 76 - index * 11 % 25, 3, hl, 0.8)
            end
        elseif o.tip == "panel" then
            Part(108, 106, 114, 56, true)
            Fill(109, 107, 112, 14, PICTURE)
            Fill(109, 121, 112, 1, hl)
            for index = 0, 3 do
                Fill(114, 127 + index * 9, 22, 3, hl, 0.45)
                Fill(142, 127 + index * 9, 72 - index * 13 % 30, 3, hl, 0.8)
            end
        end
        return
    end
    -- the cinema's bars
    if o.bars then
        Fill(0, 0, CANVAS_W, 18, { 0, 0, 0 }, 1)
        Fill(0, CANVAS_H - 18, CANVAS_W, 18, { 0, 0, 0 }, 1)
        Fill(40, 18, 220, 1, hl, 0.9)
        Fill(40, CANVAS_H - 19, 220, 1, hl, 0.9)
    end
    -- the card
    if o.card then
        local lit = o.card == "lit" or o.card == "picture"
        Fill(58, 24, 184, 30, o.card == "picture" and hl or PICTURE, o.card == "picture" and 0.55 or 1)
        Fill(116, 29, 68, 7, lit and hl or { 0.86, 0.86, 0.84 })
        if o.land then
            Fill(130, 25, 40, 2, hl)
        end
        Fill(102, 41, 96, 3, { 0.6, 0.6, 0.6 })
        if o.size then
            Fill(52, 38, 4, 1, hl)
            Fill(244, 38, 4, 1, hl)
            Fill(150, 18, 1, 4, hl)
            Fill(150, 56, 1, 4, hl)
        end
        Fill(118, 60, 64, 3, o.line and hl or SK_LINE)
        if o.chips then
            Part(96, 68, 50, 11, o.chips == "lit" or o.chips == "bag")
            Part(154, 68, 50, 11, o.chips == "gray" and true or false, o.chips == "gray" and 0.6 or 1)
            if o.chips == "bag" then
                Fill(148, 69, 4, 9, hl)
            end
        end
    end
end

-- --- what each option changes --------------------------------------------------------------------------

local function Where(text)
    return function()
        return L[text]
    end
end

local SKETCHES = {
    card = { Where("Over the world"), "The {zone card}: the place's name over a living picture, when you enter a new place.",
        { card = "lit" } },
    replaceText = { Where("Over the world"), "The card {takes the place of the game's own zone text}.",
        { card = "lit" } },
    territory = { Where("On the card"), "{Whose land} it is, above the place's name.", { card = true, land = true } },
    subzones = { Where("Over the world"), "A card also for {a part of a zone} with a biome of its own: a city, a cave.",
        { card = "lit" } },
    atLogin = { Where("Over the world"), "A card for {where you are} when you log in or reload.", { card = "lit" } },
    fights = { Where("Over the world"), "Cards {in a fight} too, outdoors.", { card = "lit" } },
    cardTime = { Where("Over the world"), "{How long} the card stays.", { card = "lit" } },
    cardScale = { Where("Over the world"), "{The card's size}, the gear under it too.",
        { card = "lit", size = true, chips = "lit" } },
    cardWidth = { Where("Over the world"), "{How wide} the picture reaches.", { card = "lit", size = true } },
    cardAlpha = { Where("Over the world"), "{The picture} behind the words: solid, or only a breath of it.",
        { card = "picture" } },
    calm = { Where("Over the world"), "Less snow, leaves and sparks {in the pictures}.",
        { card = "picture", button = true } },
    cardBars = { Where("Over the world"), "{Black bars} above and below the world while the card shows.",
        { card = true, bars = true } },
    cinemaSize = { Where("Over the world"), "{How tall} the bars are.", { card = true, bars = true } },
    cinemaCombat = { Where("Over the world"), "The bars {in a fight} too.", { card = true, bars = true } },
    cardFade = { Where("Over the world"),
        "{The whole interface} fades while the card shows, and comes back. A click on it brings it back at once.",
        { card = "lit", faded = true } },
    flights = { Where("Over the world"), "On {a flight path}: black bars and a faded interface, the whole way.",
        { bars = true, faded = true } },
    flightEnds = { Where("Over the world"), "{Any input} of yours ends it for this flight, the camera's too.",
        { bars = true, faded = true } },
    lines = { Where("On the card"), "{A line of story} under the place's name when gear wakes.",
        { card = true, line = true, chips = "gray" } },
    showAsleep = { Where("On the card"), "Gear that {goes to rest} here, in gray.", { card = true, chips = "gray" } },
    bags = { Where("On the card"), "Gear {in your bags} that would wake here.", { card = true, chips = "bag" } },
    onEquip = { Where("On the card"), "The card when {you put on} gear that is awake here.",
        { card = true, chips = "lit" } },
    tipPanel = { Where("On an item"),
        "Hold {Shift, Ctrl or Alt} on an item: {a panel by its tooltip} lists every place that wakes it.", { tip = "panel" } },
    tipInside = { Where("On an item"),
        "Hold {Shift, Ctrl or Alt} on an item: {the tooltip itself} lists every place that wakes it.", { tip = "inside" } },
    tipOff = { Where("On an item"), "{An item's tooltip} stays as the game made it.", { tip = "off" } },
    auras = { Where("On the card"), "{Buffs and debuffs} the place gives you, beside your gear.",
        { card = true, chips = "lit", auras = true } },
    time = { Where("Over the world"), "A card when {night falls} and {day breaks}.", { card = "lit" } },
    water = { Where("Over the world"), "A card when you {go into the water} and come out.", { card = "lit" } },
    sound = { Where("With the card"), "{A sound} for each kind of place, as the card comes.", { card = "lit" } },
    mapText = { Where("World map"), "{The biomes} under a zone's name as you point at it.", { map = true } },
    mapGear = { Where("World map"), "{Your gear} that would wake in the zone you point at.", { map = true, gear = true } },
    miniText = { Where("Minimap"), "{The biomes} under the place's name on the minimap.", { name = true } },
    showMinimap = { Where("Minimap"), "{The button} on the minimap's edge.", { button = true } },
    minimapPopup = { Where("Minimap"), "{Everything about the place} when you point at the button.",
        { button = true, popup = true } },
    lockMinimap = { Where("Minimap"), "{The button} stays where it is.", { button = true } },
    fadeMinimap = { Where("Minimap"), "{The button} fades until you point at it.", { button = true } },
    minimapMotion = { Where("Minimap"), "When {the button's little picture} moves.", { button = true } },
    fontSize = { Where("Everywhere"), "{The words} of the gear, the popup and these settings.",
        { card = true, chips = "lit", popup = true, button = true } },
    accent = { Where("Everywhere"), "{The accent}: the card's title, the lines, these settings.",
        { card = "lit", line = true, name = true } },
}
Preview.SKETCHES = SKETCHES

-- --- the card --------------------------------------------------------------------------------------------

local function Build()
    if card then
        return
    end
    card = CreateFrame("Frame", "BiomeSynergySettingsPreview", UIParent)
    card:SetFrameStrata("TOOLTIP")
    card:EnableMouse(false)
    card:SetClampedToScreen(true)
    card:SetWidth(CANVAS_W + PAD * 2)
    Utils.Pixel(card, "BACKGROUND", 0.067, 0.067, 0.071, 0.98):SetAllPoints()
    Utils.Border(card, 0.173, 0.176, 0.192, 1)
    card.bar = Utils.Pixel(card, "ARTWORK", 1, 1, 1, 1)
    card.bar:SetPoint("TOPLEFT")
    card.bar:SetPoint("TOPRIGHT")
    card.bar:SetHeight(BAR_H)
    card.title = Utils.FontString(card, "OVERLAY", "Highlight")
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(BAR_H + 10))
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(true)
    card.where = Utils.FontString(card, "OVERLAY", "Disable")
    canvas = CreateFrame("Frame", nil, card)
    canvas:SetSize(CANVAS_W, CANVAS_H)
    Utils.Border(canvas, 0.122, 0.125, 0.137, 1)
    card.caption = Utils.FontString(card, "OVERLAY", "Disable")
    card.caption:SetPoint("TOPLEFT", canvas, "BOTTOMLEFT", 0, -8)
    card.caption:SetWidth(CANVAS_W)
    card.caption:SetJustifyH("LEFT")
    card.caption:SetWordWrap(true)
    card.caption:SetTextColor(0.62, 0.61, 0.58)
    card:SetPoint("CENTER") -- (somewhere: its texts can be measured before it's first shown)
    card:Hide()
end

-- The option's name, and at its right where it applies. A long name takes the whole width, in as many lines as it
-- needs, and the place goes under it. How high it all is.
local function Head(title, where)
    card.where:SetText(where)
    card.title:SetText(title)
    local room = CANVAS_W - 10 - (card.where:GetUnboundedStringWidth() or 0)
    card.where:ClearAllPoints()
    if (card.title:GetUnboundedStringWidth() or 0) < room - 1 then
        card.title:SetWidth(room)
        card.where:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -(BAR_H + 11))
        return 34
    end
    card.title:SetWidth(CANVAS_W)
    card.where:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
    return 10 + math.ceil((card.title:GetStringHeight() or 14) + (card.where:GetStringHeight() or 12)) + 4 + 9
end

local function Lit(text)
    local hex = string.format("%02x%02x%02x", hl[1] * 255, hl[2] * 255, hl[3] * 255)
    return (text:gsub("{(.-)}", function(part)
        return "|cff" .. hex .. part .. "|r"
    end))
end

-- Under the option, flush with the page's right edge, as a tooltip; above it when there's no room below.
local function Place(owner)
    card:ClearAllPoints()
    local anchor = page or owner
    local top, ownerTop, ownerBottom = anchor:GetTop(), owner:GetTop(), owner:GetBottom()
    local anchorScale, ownerScale, cardScale = anchor:GetEffectiveScale(), owner:GetEffectiveScale(), card:GetEffectiveScale()
    if not (top and ownerTop and ownerBottom) then
        card:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -6)
        return
    end
    local scale = anchorScale / cardScale
    local below = ownerBottom * ownerScale - (card:GetHeight() or 0) * cardScale
    if below > 8 then
        card:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -24 * scale, (ownerBottom * ownerScale / anchorScale - top - 6) * scale)
    else
        card:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", -24 * scale, (ownerTop * ownerScale / anchorScale - top + 6) * scale)
    end
end

local function Show(owner, key, title)
    local sketch = SKETCHES[key]
    Build()
    card:Show() -- (before it's laid out: the game measures a text right only where it shows)
    local color = Utils.AccentColor()
    hl = color
    litFill = { color[1] * 0.26 + 0.058, color[2] * 0.26 + 0.058, color[3] * 0.26 + 0.058 }
    card.bar:SetVertexColor(color[1], color[2], color[3], 1)
    local head = Head(title or "", sketch[1]())
    canvas:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(BAR_H + head))
    card.caption:SetText(Lit(L[sketch[2]]))
    Clear()
    Screen(sketch[3])
    card:SetHeight(BAR_H + head + CANVAS_H + 8 + math.max(14, card.caption:GetStringHeight() or 14) + PAD)
    Place(owner)
end

function Preview.Hide()
    token = token + 1
    if card then
        card:Hide()
    end
end

function Preview.SetPage(frame)
    page = frame
end

-- Shows the sketch `key` while the pointer rests on `frame`, never in a fight. `title`: the option's name.
function Preview.Attach(frame, key, title)
    if not (frame and SKETCHES[key]) then
        return
    end
    frame:HookScript("OnEnter", Utils.Protect("settings preview", function(self)
        token = token + 1
        if InCombat() or BiomeSynergyDB.hints == false then
            return
        end
        local mine = token
        C_Timer.After(DELAY, Utils.Protect("settings preview", function()
            if token == mine and self:IsVisible() and not InCombat() then
                Show(self, key, title)
            end
        end))
    end))
    frame:HookScript("OnLeave", Preview.Hide)
    frame:HookScript("OnHide", Preview.Hide)
end

-- (tests) how many pieces the card keeps
function Preview.Pieces()
    return #textures, #labels
end
