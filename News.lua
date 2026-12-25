local _, BS = ...

-- What's new: a small window with what the latest version brought. Only when asked for: a click on the version in About,
-- or /biome news. It never opens by itself, and never stands over a fight in a dungeon or a raid. Escape or its button
-- closes it.
BS.News = {}

local News = BS.News
local Utils = BS.Utils
local L = BS.L

local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"
local WIDTH, PAD, VIEW_H = 460, 24, 124
local ROOM = WIDTH - 2 * PAD
local BUTTON_H = 28

-- The version it's about (not every one brings something to tell), and what to say: the most of it, then a line each.
News.VERSION = "1.2.0"

local function Words()
    return L["Where an item wakes"], {
        L["An item's tooltip says whether it's awake here, or when it will be: at night, by day, in the water."],
        L["Hold Shift, Ctrl or Alt on an item: a panel lists every raid, dungeon, battleground and zone that wakes it."],
        L["The place you're in stands out in color, and each dungeon has its level."],
        L["In the settings, under Synergy: the list in that panel, inside the tooltip, or off."],
        L["Never in a fight: there those keys are for fighting."],
    }
end

-- The picture goes from land to land meanwhile, through the evening's light and the night.
local LANDS = {
    { { forest = true }, glow = 1 },
    { { forest = true }, night = true },
    { { desert = true }, glow = 1 },
    { { mountain = true, snow = true }, glow = 1 },
    { { mountain = true, snow = true }, night = true },
    { { marsh = true }, glow = 1 },
}
local STAY = 5 -- seconds in each

local window, ticker
local land = 1

local function Go(instant)
    window.scene:SetLook(LANDS[land][1], LANDS[land].night == true, 0, instant, LANDS[land].glow)
end

local function Text(font, r, g, b)
    local text = Utils.FontString(window.front, "OVERLAY", font)
    text:SetJustifyH("LEFT")
    text:SetTextColor(r, g, b)
    return text
end

local function Build()
    window = CreateFrame("Frame", "BiomeSynergyNews", UIParent)
    window:SetFrameStrata("DIALOG") -- (over the game's Options)
    window:SetClampedToScreen(true)
    window:SetSize(WIDTH, 300)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    window:EnableMouse(true)
    window:Hide()
    Utils.Pixel(window, "BACKGROUND", 0.055, 0.055, 0.065, 0.98):SetAllPoints()
    window.scene = BS.Scene.New(window, { width = (WIDTH - 2) / (VIEW_H / 120), height = 120, mask = "Pane", density = 0.6, spread = 0.78 })
    window.scene.canvas:SetScale(VIEW_H / 120)
    window.scene.canvas:SetPoint("TOP", window, "TOP", 0, -1)
    window.front = CreateFrame("Frame", nil, window)
    window.front:SetAllPoints()
    window.front:SetFrameLevel(window:GetFrameLevel() + 5)
    Utils.Border(window.front, 0.24, 0.24, 0.27, 1)
    local shade = window.front:CreateTexture(nil, "BACKGROUND")
    shade:SetTexture(MEDIA .. "Horizon")
    shade:SetVertexColor(0.055, 0.055, 0.065, 0.95)
    shade:SetPoint("TOPLEFT", window, "TOPLEFT", 1, -(VIEW_H - 100))
    shade:SetPoint("BOTTOMRIGHT", window, "TOPRIGHT", -1, -VIEW_H - 1)
    window.rule = Utils.Pixel(window.front, "ARTWORK", 1, 1, 1, 0.9)
    window.rule:SetHeight(1)
    window.rule:SetPoint("TOPLEFT", window, "TOPLEFT", 1, -VIEW_H - 1)
    window.rule:SetPoint("TOPRIGHT", window, "TOPRIGHT", -1, -VIEW_H - 1)
    window.title = Text("NormalLarge", 1, 0.93, 0.78)
    window.title:SetPoint("BOTTOMLEFT", window, "TOPLEFT", PAD, -VIEW_H + 9)
    window.kicker = Text("NormalSmall", 1, 1, 1)
    window.kicker:SetPoint("BOTTOMLEFT", window.title, "TOPLEFT", 0, 5)
    window.points = {}
    window.button = Utils.CreateFlatButton(window.front, 140, BUTTON_H)
    window.button:SetPoint("BOTTOM", window, "BOTTOM", 0, PAD - 4)
    window.button:SetScript("OnClick", Utils.Protect("news", function()
        News.Close()
    end))
    window:EnableKeyboard(false)
    window:SetScript("OnShow", Utils.Protect("news", function(self)
        -- Escape closes it, and not the settings under it: it hears every key, passes them on, and keeps Escape. In a fight
        -- the game lets no addon change what it keeps: then it doesn't listen, and Escape closes it with the game's windows.
        local calm = not InCombatLockdown()
        if calm then
            self:SetPropagateKeyboardInput(true)
        end
        self:EnableKeyboard(calm)
        Go(true)
        self.scene:Run(30)
        ticker = ticker or C_Timer.NewTicker(STAY, Utils.Protect("news", function()
            land = land % #LANDS + 1
            Go()
        end))
    end))
    window:SetScript("OnKeyDown", Utils.Protect("news", function(self, key)
        if key == "ESCAPE" and not InCombatLockdown() then
            self:SetPropagateKeyboardInput(false)
            self:Hide()
        end
    end))
    window:SetScript("OnHide", Utils.Protect("news", function(self)
        self.scene:Idle()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
    end))
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "BiomeSynergyNews")
    end
end

local function Lay()
    local accent, offset = Utils.AccentColor(), Utils.FontOffset()
    local title, points = Words()
    window.rule:SetVertexColor(accent[1], accent[2], accent[3])
    window.kicker:SetTextColor(accent[1], accent[2], accent[3])
    Utils.Fit(window.kicker, Utils.Upper(L["What's new"]) .. "  " .. Utils.Dot() .. "  " .. News.VERSION, ROOM)
    Utils.Fit(window.title, title, ROOM)
    local y = VIEW_H + 20
    for index, words in ipairs(points) do
        local point = window.points[index]
        if not point then
            point = { mark = Utils.Pixel(window.front, "ARTWORK", 1, 1, 1, 1), text = Text("Highlight", 0.86, 0.86, 0.88) }
            point.mark:SetSize(6, 6)
            point.text:SetWidth(ROOM - 18)
            point.text:SetWordWrap(true)
            point.text:SetSpacing(2)
            window.points[index] = point
        end
        point.mark:SetVertexColor(accent[1], accent[2], accent[3])
        point.mark:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -y - 3 - offset / 2)
        point.text:SetText(words)
        point.text:SetPoint("TOPLEFT", window, "TOPLEFT", PAD + 18, -y)
        y = y + math.max(12, point.text:GetStringHeight() or 12) + 10
    end
    Utils.Fit(window.button:GetFontString(), L["Got it"], 140 - 16)
    window:SetHeight(y + 10 + BUTTON_H + PAD - 4)
end

function News.Show()
    if Utils.InInstance() and Utils.InFight() then
        return
    end
    if not window then
        Build()
    end
    window:Show() -- (before it's laid out: the game measures a text right only where it shows)
    Lay()
end

function News.Close()
    if window then
        window:Hide()
    end
end
