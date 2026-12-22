local _, BS = ...

-- The card: the game's words for a new place, over a wide, low picture of it, with the gear that woke
-- there under them. It opens on the place you left and turns into the one you're in.
--
-- Clicks go through it. While it's hidden it costs nothing: no OnUpdate, no events of its own.
BS.Card = {}

local Card = BS.Card
local Utils = BS.Utils
local L = BS.L

local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"
local WIDTH, HEIGHT = 900, 120 -- on a 16:9 screen; wider screens get a wider card
local WIDEST = 1.45
local CHIP_H, CHIP_GAP = 40, 16
local CHIP_MIN, CHIP_MAX = 120, 280
local MAX_CHIPS = 6
local FADE_IN, FADE_OUT = 0.7, 1.1
local TURN_AT = 0.55 -- the scene starts to change
local TITLE_AT, WORDS_AT, LINE_AT, CHIPS_AT, CHIP_STEP = 0.75, 1.15, 1.9, 2.1, 0.22
local COUNT_TIME = 1.1 -- the numbers' way up
local NUMBER = "ffffe2a0"
local HUSH, HUSH_LEAST = 0.62, 0.30 -- the shade behind the words: with a full picture, and with none
local STALE = 20 -- seconds a card may wait unseen (the interface hidden, a film of the game's): then it's old news

local min, max, abs, floor, sin = math.min, math.max, math.abs, math.floor, math.sin

local card, scene
local chips = {}
local clock, length, state = 0, 0, "hidden" -- "up", "out" (it leaves), "moving" (edit mode)
local veil = 0 -- how far the picture has come in, from 0 to 1
local last = 0 -- when it last moved
local pending -- the scene has yet to turn
local sound -- the place has yet to sound: as the card is first seen
local waking -- the gear has yet to sound
local seen = { biomes = {}, night = false, water = 0, any = false } -- what the scene showed last
local look = BS.Place.now -- what it turns into: the place you're in, or a stop of the tour

local function DB()
    return BiomeSynergyDB
end

local function Ease(k)
    k = max(0, min(1, k))
    return k * k * (3 - 2 * k)
end

-- The other way round: how far in something is that has come to `a`.
local function Unease(a)
    return 0.5 - sin(math.asin(1 - 2 * max(0, min(1, a))) / 3)
end

-- "Calmer pictures": less weather, and fewer frames a second.
local function Density()
    return DB().calm and 0.4 or 1
end

local function Rate()
    return DB().calm and 30 or 60
end

-- --- the game's own zone text --------------------------------------------------------------------

-- Put away while the card is up, by its parent, so the game's code goes on as it always does. Whenever
-- the card stays away (in combat, in a small place) the game names the place itself. It goes back to the
-- parent it had, which another addon may have given it; one that moved it meanwhile keeps it. Its layer stays
-- its own: a new parent would lift it over the game's windows.
local attic = CreateFrame("Frame")
attic:Hide()
local homes = {}

local function Stow(frame, away)
    if not frame then
        return
    end
    local parent = frame:GetParent()
    if away == (parent == attic) then
        return
    end
    local strata, level = frame:GetFrameStrata(), frame:GetFrameLevel()
    if away then
        homes[frame] = parent
        frame:SetParent(attic)
    else
        frame:SetParent(homes[frame] or UIParent)
        frame:Hide() -- (it may still think it's fading)
    end
    frame:SetFrameStrata(strata)
    frame:SetFrameLevel(level)
end

function Card.TakeOver()
    local away = state ~= "hidden" and DB().replaceText ~= false
    Stow(ZoneTextFrame, away)
    Stow(SubZoneTextFrame, away)
end

-- --- building ------------------------------------------------------------------------------------

-- One of the game's zone fonts at another size.
function Card.Font(name, source, height, flags)
    local family = Utils.Family(name, source, height, flags or "")
    if family then
        return family
    end
    local font = CreateFont(name)
    local file = source and source:GetFont() or nil
    font:SetFont(file or "Fonts\\FRIZQT__.TTF", height, flags or "")
    font:SetShadowColor(0, 0, 0, 0.8)
    font:SetShadowOffset(1, -1)
    return font
end

local function Words(parent, font, y)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(font)
    text:SetPoint("CENTER", parent, "BOTTOM", 0, y)
    text:SetJustifyH("CENTER")
    text:SetWordWrap(false)
    text:SetAlpha(0)
    text.y = y
    return text
end

local function MakeChip(index)
    local chip = CreateFrame("Frame", nil, card)
    chip:SetSize(CHIP_MIN, CHIP_H)
    chip:Hide()
    chip.plate = chip:CreateTexture(nil, "BACKGROUND")
    chip.plate:SetTexture(MEDIA .. "Plate")
    chip.plate:SetVertexColor(0.02, 0.025, 0.035, 0.62)
    chip.plate:SetPoint("TOPLEFT")
    chip.plate:SetPoint("BOTTOMRIGHT", chip, "BOTTOMRIGHT", 26, 0)
    chip.halo = chip:CreateTexture(nil, "BORDER")
    chip.halo:SetTexture(MEDIA .. "Halo", "CLAMP", "CLAMP", "TRILINEAR")
    chip.halo:SetBlendMode("ADD")
    chip.halo:SetSize(66, 66)
    chip.icon = chip:CreateTexture(nil, "ARTWORK")
    chip.icon:SetSize(30, 30)
    chip.icon:SetPoint("LEFT", chip, "LEFT", 6, 0)
    chip.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    chip.halo:SetPoint("CENTER", chip.icon, "CENTER")
    local shape = chip:CreateMaskTexture()
    shape:SetTexture(MEDIA .. "IconShape", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    shape:SetAllPoints(chip.icon)
    chip.icon:AddMaskTexture(shape)
    chip.edge = chip:CreateTexture(nil, "OVERLAY")
    chip.edge:SetTexture(MEDIA .. "IconEdge", "CLAMP", "CLAMP", "TRILINEAR")
    chip.edge:SetPoint("CENTER", chip.icon, "CENTER")
    chip.edge:SetSize(32, 32)
    chip.gleam = chip:CreateTexture(nil, "OVERLAY")
    chip.gleam:SetTexture(MEDIA .. "Gleam")
    chip.gleam:SetBlendMode("ADD")
    chip.gleam:SetSize(56, CHIP_H - 6)
    chip.gleam:SetAlpha(0)
    chip.name = Utils.FontString(chip, "OVERLAY", "Highlight")
    chip.name:SetPoint("RIGHT", chip, "RIGHT", -4, 0)
    chip.name:SetJustifyH("LEFT")
    chip.name:SetWordWrap(false)
    chip.effect = Utils.FontString(chip, "OVERLAY", "HighlightSmall")
    chip.effect:SetPoint("TOPLEFT", chip.name, "BOTTOMLEFT", 0, -3)
    chip.effect:SetPoint("RIGHT", chip, "RIGHT", -4, 0)
    chip.effect:SetJustifyH("LEFT")
    chip.effect:SetWordWrap(false)
    chips[index] = chip
    return chip
end

local unlocking = false -- (Card.Unlock shows the card for edit mode)
local skippable = false -- the cinema plays: Esc skips it

-- `calmly`: in a job at login, in steps; asked for sooner, it's made at once, so nobody meets a half of it.
local function Build(calmly)
    if card then
        return
    end
    card = CreateFrame("Frame", "BiomeSynergyCard", UIParent)
    card:SetSize(WIDTH, HEIGHT)
    -- (the game's own zone text's layer: under its windows, its bars and other addons' frames)
    card:SetFrameStrata("LOW")
    card:SetClampedToScreen(true)
    card:EnableMouse(false)
    card:Hide()
    scene = BS.Scene.New(card, { width = WIDTH, height = HEIGHT, mask = "Veil", density = Density() })
    scene.canvas:SetPoint("CENTER")
    local front = CreateFrame("Frame", nil, card)
    front:SetAllPoints()
    front:SetFrameLevel(card:GetFrameLevel() + 5)
    card.front = front
    card.hush = front:CreateTexture(nil, "BACKGROUND")
    card.hush:SetTexture(MEDIA .. "Hush")
    card.hush:SetSize(620, 130)
    card.hush:SetPoint("CENTER", front, "CENTER", 0, 2)
    card.hush:SetAlpha(0)
    card.rule = front:CreateTexture(nil, "ARTWORK")
    card.rule:SetTexture(MEDIA .. "Rule", "CLAMP", "CLAMP", "TRILINEAR")
    card.rule:SetSize(330, 9)
    card.rule:SetPoint("CENTER", front, "BOTTOM", 0, 48)
    card.rule:SetAlpha(0)
    local title = Card.Font("BiomeSynergyFontTitle", ZoneTextFont, 34, "OUTLINE")
    local small = Card.Font("BiomeSynergyFontPlace", SubZoneTextFont or ZoneTextFont, 14, "OUTLINE")
    local line = Card.Font("BiomeSynergyFontLine", SubZoneTextFont or ZoneTextFont, 15, "OUTLINE")
    card.title = Words(front, title, 72)
    card.words = Words(front, small, 33)
    card.line = Words(front, line, -14)
    for index = 1, MAX_CHIPS do
        MakeChip(index)
        if calmly then
            BS.Queue.Rest()
        end
    end
    -- Esc while the cinema plays skips it, as a film's: the card goes softly and the interface comes back; the next
    -- Esc opens the game's menu as always. The game closes what's on its Esc list and shows: this frame, only then.
    local esc = CreateFrame("Frame", "BiomeSynergyCinema", card)
    esc:SetSize(1, 1)
    esc:SetPoint("CENTER")
    esc:Hide()
    esc:SetScript("OnHide", function()
        local skipped = skippable and not esc:IsShown()
        skippable = false
        if skipped then
            Card.Hide()
        else -- Alt+Z: only the interface around it went. As that returns the game closes every window, and that's no Esc:
            esc:Hide() -- it isn't there then, and comes back with the card's next step
        end
    end)
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "BiomeSynergyCinema")
    end
    card.esc = esc
    Card.Place()
end

-- Made in a job at login (Core.lua), so the first card has nothing left to make.
function Card.Warm()
    Build(true)
    BS.Queue.Rest()
    local now = BS.Place.now
    scene:Prepare(now.biomes, now.night, now.water)
    scene:Idle()
end

-- As wide as the screen calls for: a 21:9 or 32:9 screen gets more of the land, not a taller card.
local function Fit()
    local across, high = UIParent:GetWidth(), UIParent:GetHeight()
    local wide = 1
    if across and high and across > 0 and high > 0 then
        wide = max(1, min(WIDEST, math.sqrt(across / high * 9 / 16)))
    end
    wide = wide * (DB().cardWidth or 1)
    if across and across > 0 then
        wide = min(wide, across / (WIDTH * (DB().cardScale or 1)))
    end
    card:SetWidth(WIDTH * wide)
    scene:Resize(WIDTH * wide, wide)
end

-- A long name, or many biomes, make themselves a little smaller: they stay on the picture, however narrow it's made.
local function FitWords()
    local room = card:GetWidth() * 0.72
    Utils.Shrink(card.title, min(520, room), 0.2)
    Utils.Shrink(card.words, room, 0.5)
end

function Card.Place()
    if not card then
        return
    end
    local saved = DB()
    card:SetScale(saved.cardScale or 1)
    Fit()
    FitWords()
    card:ClearAllPoints()
    card:SetPoint("CENTER", UIParent, "CENTER", saved.cardX or 0, saved.cardY or 232)
end

-- --- the gear ------------------------------------------------------------------------------------

local function PaintEffect(chip, part)
    local text
    if chip.entry then
        text = BS.Synergy.Effect(chip.entry.data, chip.awake, chip.awake and NUMBER or "ff9a9aa0", part)
        if chip.entry.bag then
            text = text .. "|cffa8a8ae  " .. L["in your bags"] .. "|r"
        elseif chip.awake and chip.entry.data.use then
            text = text .. "|cffa8a8ae  " .. L["use it here"] .. "|r"
        elseif not chip.awake then
            text = L["At rest"]
        end
    else
        text = chip.note
    end
    chip.effect:SetText(text)
end

local shown = 0

-- A chip's width, from the most it will say. More than the widest one holds is said a little smaller.
local function Measure(chip)
    PaintEffect(chip, 1)
    chip.name:SetTextScale(1)
    chip.effect:SetTextScale(1)
    local name, effect = chip.name:GetUnboundedStringWidth() or 0, chip.effect:GetUnboundedStringWidth() or 0
    chip.width = max(CHIP_MIN, min(CHIP_MAX, max(name, effect) + 54))
    Utils.Shrink(chip.name, chip.width - 50, 0.6)
    Utils.Shrink(chip.effect, chip.width - 50, 0.6)
end

local function LayChips()
    local columns = shown == 4 and 2 or min(3, shown)
    local left = 0
    local bigger = max(0, Utils.FontOffset()) -- (bigger letters, in the settings: higher chips)
    local height = CHIP_H + 2 * bigger
    for index = 1, shown do
        local row = floor((index - 1) / columns)
        local inRow = min(columns, shown - row * columns)
        local chip = chips[index]
        -- as wide as its words, and the row in the middle
        if (index - 1) % columns == 0 then
            local width = (inRow - 1) * CHIP_GAP
            for step = 0, inRow - 1 do
                width = width + chips[index + step].width
            end
            left = -width / 2
        end
        chip.x = left + chip.width / 2
        left = left + chip.width + CHIP_GAP
        chip:SetSize(chip.width, height)
        chip.gleam:SetHeight(height - 6)
        chip.name:SetPoint("TOPLEFT", chip.icon, "TOPRIGHT", 9, bigger - 1)
        chip.y = -(card.line.used and 32 or 10) - height / 2 - row * (height + 5)
        chip:SetPoint("CENTER", card, "BOTTOM", chip.x, chip.y)
    end
end

local function AddChip(at)
    if shown >= MAX_CHIPS then
        return nil
    end
    shown = shown + 1
    local chip = chips[shown]
    chip.at, chip.counted, chip.entry, chip.note, chip.glow = at, nil, nil, nil, 0
    chip:SetAlpha(0)
    chip.halo:SetAlpha(0)
    chip.gleam:SetAlpha(0)
    chip:Show()
    return chip
end

local function PaintChip(chip, icon, name, r, g, b, glow, awake)
    chip.icon:SetTexture(icon)
    chip.icon:SetDesaturated(not awake)
    chip.name:SetText(name)
    local dim = awake and 1 or 0.62
    chip.name:SetTextColor(r * dim, g * dim, b * dim)
    chip.edge:SetVertexColor(r * dim, g * dim, b * dim)
    chip.halo:SetVertexColor(glow[1], glow[2], glow[3])
    chip.gleam:SetVertexColor(glow[1], glow[2], glow[3])
    chip.awake = awake
end

-- `chip`: one that shows this entry already, at rest.
local function AddEntry(entry, awake, at, chip)
    chip = chip or AddChip(at)
    if chip then
        local name, icon, r, g, b = BS.Synergy.Item(entry)
        local _, glow = BS.Synergy.Line(entry)
        chip.entry = entry
        PaintChip(chip, icon, name, r, g, b, glow, awake)
        Measure(chip)
        PaintEffect(chip, 0)
    end
end

-- One that comes later than the rest: its turn, and time to read it.
local function Late()
    return max(clock + 0.1, CHIPS_AT + shown * CHIP_STEP)
end

local function Stay()
    LayChips()
    length = max(length, clock + 4.5)
end

-- Gear that turns out to be awake a moment after the card came (Core.lua).
function Card.Join(list)
    if state ~= "up" or look ~= BS.Place.now or #list == 0 then
        return
    end
    for _, entry in ipairs(list) do
        local resting
        for index = 1, shown do
            if chips[index].entry == entry then
                resting = chips[index] -- (said to rest a moment ago: it wakes where it stands)
                resting.at, resting.counted, resting.glow = clock, nil, 0
            end
        end
        AddEntry(entry, true, Late(), resting)
    end
    Stay()
end

-- A buff or debuff the game put on you as the place changed (Core.lua).
function Card.AddAura(name, icon, harmful)
    local chip = state == "up" and AddChip(Late())
    if not chip then
        return
    end
    chip.note = harmful and L["The place weighs on you"] or L["A gift of the place"]
    if harmful then
        PaintChip(chip, icon, name, 0.92, 0.52, 0.46, { 0.85, 0.32, 0.26 }, true)
    else
        PaintChip(chip, icon, name, 0.90, 0.88, 0.80, BS.Place.Color(), true)
    end
    Measure(chip)
    Stay()
end

-- --- cinema --------------------------------------------------------------------------------------

-- Black bars above and below the world while the card shows, as in a wide film (2.39 to 1, times the bars'
-- size; on a screen that wide already, thin ones). Their inner edges melt into the world, a hairline in the
-- place's color along them. Under every window of the game: only the world goes dark. In a fight only if asked.
local RATIO, THINNEST, MELT = 2.39, 0.06, 26
local bars, barsAt = nil, 0
local alone = false -- the interface may fade now: the card and the bars don't follow it
-- Once something has called for the whole screen, it's kept for the rest of this card: nothing snaps back.
local held = false -- the interface stays whole
local barred = false -- no bars

local function Edge(top)
    local edge = {}
    edge.solid = Utils.Pixel(bars, "BACKGROUND", 0, 0, 0, 0.97)
    edge.melt = bars:CreateTexture(nil, "BACKGROUND")
    edge.melt:SetTexture(MEDIA .. "Horizon")
    edge.melt:SetVertexColor(0, 0, 0, 0.97)
    edge.line = bars:CreateTexture(nil, "BORDER")
    edge.line:SetTexture(MEDIA .. "Rule")
    edge.line:SetBlendMode("ADD")
    local side = top and "TOP" or "BOTTOM"
    edge.solid:SetPoint(side .. "LEFT")
    edge.solid:SetPoint(side .. "RIGHT")
    -- Horizon is dark at its foot: the right way up under the top bar, turned over above the bottom one
    if top then
        edge.melt:SetTexCoord(0, 1, 1, 0)
        edge.melt:SetPoint("TOPLEFT", edge.solid, "BOTTOMLEFT")
        edge.melt:SetPoint("TOPRIGHT", edge.solid, "BOTTOMRIGHT")
        edge.line:SetPoint("CENTER", edge.solid, "BOTTOM", 0, 0)
    else
        edge.melt:SetPoint("BOTTOMLEFT", edge.solid, "TOPLEFT")
        edge.melt:SetPoint("BOTTOMRIGHT", edge.solid, "TOPRIGHT")
        edge.line:SetPoint("CENTER", edge.solid, "TOP", 0, 0)
    end
    return edge
end

local function Bars(k)
    local saved = DB()
    if k > 0 and saved.cinema == true and saved.cinemaCombat ~= true and Utils.InFight() then
        barred = true
    end
    if k > 0 and (saved.cinema ~= true or barred) then
        k = 0
    end
    if k == barsAt then
        return
    end
    barsAt = k
    if not bars then
        if k == 0 then
            return
        end
        bars = CreateFrame("Frame", nil, UIParent)
        bars:SetAllPoints()
        bars:SetFrameStrata("BACKGROUND")
        bars:SetFrameLevel(0)
        bars:EnableMouse(false)
        bars:SetIgnoreParentAlpha(alone)
        bars.edges = { Edge(true), Edge(false) }
    end
    if k <= 0 then
        bars:Hide()
        return
    end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local tall = max(height * THINNEST, (height - width / RATIO) / 2) * (saved.cinemaSize or 0.65) * k
    local color = Utils.AccentColor()
    for index = 1, 2 do
        local edge = bars.edges[index]
        edge.solid:SetHeight(max(0.5, tall - MELT * k))
        edge.melt:SetHeight(max(0.5, MELT * k))
        edge.line:SetSize(width * 0.62, 10)
        edge.line:SetVertexColor(color[1], color[2], color[3], 0.30 * k)
    end
    bars:Show()
end

-- The whole interface fades while the card shows, to a see-through level (uiFade, a quarter at first), and comes
-- back with the world as it goes. Only faded, never hidden: open windows stay open and work, and pointing at the
-- interface brings it back whole until the pointer leaves it (turning the camera doesn't). Never in a fight (one
-- starting brings it back at once), a dungeon, a raid, a battleground or an arena, nor while you type.
local hidden, uiAlpha, lift, liftAt, resting = 0, 1, 0, 0, 0
local REST = 0.3 -- how long the pointer rests on the interface before it comes back (no flash on a passing blip)

-- Whether the interface is wanted whole: the game's menu or settings up over this card, a fight (a boss's without you
-- too), a place where one can start any moment and the group's frames matter, something being typed.
local function Needed()
    held = held or (GameMenuFrame and GameMenuFrame:IsShown()) or (SettingsPanel and SettingsPanel:IsShown()) or Utils.InFight()
        or Utils.InInstance() or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() ~= nil) or false
    return held
end

-- The pointer on the interface, not on the world. A button held is the world: turning the camera or yourself
-- (the game may let go of the pointer's place meanwhile).
local function OnInterface()
    if IsMouselooking and IsMouselooking() then
        return false
    end
    if IsMouseButtonDown and (IsMouseButtonDown("RightButton") or IsMouseButtonDown("LeftButton")) then
        return false
    end
    if WorldFrame.IsMouseMotionFocus then
        return not WorldFrame:IsMouseMotionFocus()
    end
    if GetMouseFocus then
        local focus = GetMouseFocus()
        return focus ~= nil and focus ~= WorldFrame
    end
    return false
end

local function Fade(k)
    local saved = DB()
    if k > 0 and (saved.hideUI ~= true or Needed()) then
        k = 0
    end
    if alone ~= (k > 0) then
        alone = k > 0
        if alone then
            uiAlpha = UIParent:GetAlpha() or 1 -- (as it was: another addon's own fading kept)
        end
        card:SetIgnoreParentAlpha(alone)
        if bars then
            bars:SetIgnoreParentAlpha(alone)
        end
    end
    -- pointing at the interface lifts the fading, softly (a third of a second either way)
    if k > 0 then
        local now = GetTime()
        local passed = max(0, now - liftAt)
        local step = min(1, passed * 3)
        liftAt = now
        resting = OnInterface() and resting + passed or 0
        lift = resting >= REST and min(1, lift + step) or max(0, lift - step)
    else
        lift, liftAt, resting = 0, GetTime(), 0
    end
    local keep = Utils.IsUsableNumber(saved.uiFade) and max(0, min(1, saved.uiFade)) or 0.25
    local depth = k * (1 - keep) * (1 - Ease(lift))
    if depth ~= hidden then
        hidden = depth
        UIParent:SetAlpha(uiAlpha * (1 - depth))
    end
end

-- A fight is starting: the interface back at once.
function Card.Unhide()
    Fade(0)
end

local function Cinema(k)
    Bars(k)
    Fade(k)
end
Card.Cinema = Cinema -- (the settings: off at once)

local function Skippable(on)
    if on ~= skippable then
        skippable = on
        card.esc:SetShown(on)
    end
end

-- --- a card's life -------------------------------------------------------------------------------

-- (what the player would miss most comes first: whatever fails after it, the interface has been given back)
local function Finish()
    Skippable(false)
    state, veil, sound, waking = "hidden", 0, nil, false
    Cinema(0)
    card:SetScript("OnUpdate", nil)
    card:SetFrameStrata("LOW") -- (after edit mode)
    scene:Idle()
    card:Hide()
    Card.TakeOver()
end

-- Text floats up into its place as it appears.
local function Float(text, at)
    local k = Ease((clock - at) / 0.8)
    if text.k ~= k then
        text.k = k
        text:SetAlpha(k)
        text:SetPoint("CENTER", card.front, "BOTTOM", 0, text.y - 7 * (1 - k))
    end
end

local function StepChip(chip)
    local t = clock - chip.at
    if t < 0 then
        return
    end
    local k = Ease(t / 0.55)
    if chip.k ~= k then
        chip.k = k
        chip:SetAlpha(k)
        chip:SetPoint("CENTER", card, "BOTTOM", chip.x, chip.y - 9 * (1 - k))
    end
    if not chip.awake then
        return
    end
    -- the halo opens with the icon and stays as a low, slow breath
    local glow = 0.16 + 0.05 * sin(t * 1.9) + 0.5 * max(0, 1 - t / 1.6) * k
    if abs(glow - chip.glow) > 0.004 then
        chip.glow = glow
        chip.halo:SetAlpha(glow)
    end
    local sweep = (t - 0.35) / 0.9
    if sweep > 0 and sweep < 1 then
        chip.gleam:SetPoint("CENTER", chip, "LEFT", sweep * chip.width, 0)
        chip.gleam:SetAlpha(0.20 * sin(sweep * math.pi))
        chip.gleamed = true
    elseif chip.gleamed then
        chip.gleamed = false
        chip.gleam:SetAlpha(0)
    end
    -- the number climbs: a new text only a few times a second, and none once it's there
    if chip.entry and chip.entry.data.b and chip.counted ~= 10 then
        local step = floor(Ease((t - 0.25) / COUNT_TIME) * 10)
        if step ~= chip.counted then
            chip.counted = step
            PaintEffect(chip, step / 10)
        end
    end
end

local function PaintPicture(k)
    local clear = DB().cardAlpha or 1
    scene.canvas:SetAlpha(k * clear)
    card.hush:SetAlpha(k * (HUSH_LEAST + (HUSH - HUSH_LEAST) * clear))
end

function Card.Repaint()
    if state ~= "hidden" then
        PaintPicture(Ease(veil))
    end
end

local function Tick(_, elapsed)
    local now = GetTime()
    local waited = now - last
    last = now
    if state == "moving" then
        return
    end
    if waited > (state == "out" and 1 or STALE) then -- (one that was leaving has left meanwhile)
        Finish()
        return
    end
    elapsed = min(elapsed, 0.1)
    clock = clock + elapsed
    if sound then
        BS.Sound.Play(sound)
        sound = nil
    end
    if pending and clock >= TURN_AT then
        pending = false
        scene:SetLook(look.biomes, look.night, look.water)
        Card.Remember()
    end
    if waking and clock >= LINE_AT then
        waking = false
        BS.Sound.Play("gear")
    end
    if state == "out" then
        local k = 1 - Ease((clock - length) / FADE_OUT)
        card:SetAlpha(k)
        Cinema(k * Ease(veil))
        if clock >= length + FADE_OUT then
            Finish()
            return
        end
    else
        if veil < 1 then
            veil = min(1, veil + elapsed / FADE_IN)
            PaintPicture(Ease(veil))
        end
        Cinema(Ease(veil)) -- (and away when a fight begins)
        if clock >= length then
            state = "out"
        end
    end
    Float(card.title, TITLE_AT)
    if card.words.used then
        Float(card.words, WORDS_AT)
        local k = Ease((clock - WORDS_AT) / 0.9)
        if card.rule.k ~= k then
            card.rule.k = k
            card.rule:SetAlpha(0.75 * k)
            card.rule:SetWidth(120 + 210 * k)
        end
    end
    if card.line.used then
        Float(card.line, LINE_AT)
    end
    for index = 1, shown do
        StepChip(chips[index])
    end
    Skippable(state == "up" and (barsAt > 0 or hidden > 0))
end

function Card.Remember()
    wipe(seen.biomes)
    for biome in pairs(look.biomes) do
        seen.biomes[biome] = true
    end
    seen.night, seen.water, seen.any = look.night, look.water, true
end

local function SetWords(text, words)
    text.used = words ~= nil and words ~= ""
    text:SetText(words or "")
    text:SetAlpha(0)
    text.k = nil
end

-- info: title, r, g, b (the title's color), words (under it), woke and slept (lists of entries); look:
-- { biomes, night, water }, for another place than the one you're in (Tour.lua); sound: of what (Sound.lua).
function Card.Show(info)
    Build()
    -- (in edit mode the card stays as it is: a new place waits)
    if state == "moving" and not unlocking then
        return
    end
    look = info.look or BS.Place.now
    held, barred = false, false
    Card.Place()
    local before = state
    if before == "out" then
        veil = Unease(card:GetAlpha() * Ease(veil)) -- (on its way out: it turns round from where it is)
    end
    state, clock, shown, pending, last = "up", before == "hidden" and 0 or 0.35, 0, true, GetTime()
    for _, chip in ipairs(chips) do
        chip:Hide()
        chip.k = nil
    end
    card:SetAlpha(1)
    PaintPicture(Ease(veil))
    SetWords(card.title, info.title)
    card.title:SetTextColor(info.r or 1, info.g or 0.94, info.b or 0.80)
    SetWords(card.words, info.words)
    card.words:SetTextColor(0.90, 0.88, 0.82)
    FitWords()
    card.rule:SetAlpha(0)
    card.rule.k = nil
    local accent = info.color or BS.Place.Color()
    card.rule:SetVertexColor(accent[1], accent[2], accent[3])
    SetWords(card.line, nil)
    local woke, slept = info.woke or {}, DB().showAsleep and info.slept or {}
    -- the new picture's pieces are made while the old one still stands
    local place = look
    BS.Queue.Add("picture", function()
        scene:Prepare(place.biomes, place.night, place.water)
    end)
    local bags = info.bags or {}
    if (#woke > 0 or #bags > 0) and DB().lines ~= false then
        local line, color = BS.Synergy.Line(woke[1] or bags[1])
        if #woke == 0 then
            line = L["Your bags hold gear for this place"]
        end
        SetWords(card.line, line)
        card.line:SetTextColor(0.35 + color[1] * 0.65, 0.35 + color[2] * 0.65, 0.35 + color[3] * 0.65)
    end
    for index, entry in ipairs(woke) do
        AddEntry(entry, true, CHIPS_AT + (index - 1) * CHIP_STEP)
    end
    for _, entry in ipairs(bags) do
        AddEntry(entry, true, CHIPS_AT + shown * CHIP_STEP)
    end
    for _, entry in ipairs(slept) do
        AddEntry(entry, false, CHIPS_AT + shown * CHIP_STEP)
    end
    LayChips()
    length = (DB().cardTime or 7) + (shown > 0 and 1.5 or 0)
    if before == "hidden" then
        if not seen.any then
            Card.Remember() -- (the first card of a session has no place before it)
        end
        scene:SetLook(seen.biomes, seen.night, seen.water, true)
        scene:Run(Rate())
        Utils.Loop(card, "card", Tick, Finish)
        card:Show()
    end
    Card.TakeOver()
    sound, waking = info.sound, #woke > 0 or #bags > 0
end

function Card.Hide()
    if state == "up" then
        state, length, sound, waking = "out", clock, nil, false
        BS.Sound.Stop()
        if not card:IsVisible() then
            Finish() -- (the interface is hidden: nobody sees it go, and nobody should as it's back)
        end
    end
end

function Card.IsUp()
    return state ~= "hidden"
end

-- "Calmer pictures" was turned on or off.
function Card.Rebuild()
    if scene then
        scene:SetDensity(Density())
        if state ~= "hidden" then
            scene:Run(Rate())
        end
    end
end

-- --- in edit mode (Edit.lua moves it) ------------------------------------------------------------

local awake = {}

-- The whole card, as it shows, with what's awake: Edit.lua moves it. `fromGame`: the game's own Edit Mode.
function Card.Unlock(on, fromGame)
    Build()
    if on then
        BS.Tour.Stop(true)
        wipe(awake)
        for _, entry in ipairs(BS.Synergy.worn) do
            if entry.awake then
                awake[#awake + 1] = entry
            end
        end
        unlocking = true
        Card.Show({ title = fromGame and "Biome Synergy" or L["The zone card"], woke = awake,
            words = L["Drag it where you want it."] })
        unlocking = false
        BS.Sound.Stop()
        card:SetFrameStrata("DIALOG")
        clock, veil, pending, sound, waking = 4, 1, false, nil, false
        scene:SetLook(BS.Place.now.biomes, BS.Place.now.night, BS.Place.now.water, true)
        PaintPicture(1)
        held, barred = true, true -- (a card to move, not a film; nor is it one as it leaves)
        Tick(card, 0)
        state = "moving"
    elseif state == "moving" then
        card:SetFrameStrata("LOW")
        state = "up"
        Card.Hide()
    end
end

function Card.Frame()
    Build()
    return card
end
