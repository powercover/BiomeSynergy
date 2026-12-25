-- Every language: a card with gear, the popup, the settings page with each option's sketch, all without an error, and with
-- every text in its place: at the usual size of letters and at the biggest.
-- python suite.py runs it a few languages at a time: LANGUAGES says which.
local passed = 0
local function check(what, ok, got)
    if not ok then error("FAIL: " .. what .. (got ~= nil and " (got " .. tostring(got) .. ")" or ""), 2) end
    passed = passed + 1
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

local language, size

-- Everything in a window has its place: nothing is cut, over a line, on another text or outside (`hangs`: the card's own
-- lines hang below it).
local function fits(where, window, hangs)
    if not window then error(language .. ": no " .. where) end
    for _, line in ipairs(Mock.Crowded(window)) do
        if not (hangs and line:find("is outside", 1, true)) then
            error("FAIL: " .. language .. ", letters " .. size .. ", " .. where .. ": " .. line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), 2)
        end
    end
    passed = passed + 1
end

-- Where the texts are longest: many biomes, a time and the water beside it, names and options of long words.
local function Fits()
    -- (in the game's own language; there's no Ukrainian game: it's chosen in another)
    Mock.locale = language == "ukUA" and "ruRU" or language
    local BS = Mock.Boot({ language = language == "ukUA" and language or nil, fontSize = size, showAsleep = true }, function()
        Mock.addons = { { "Zonewise", "Zonewise", "Herbs and ores" } }
        Mock.gear = { [2] = 278611, [9] = 278915, [11] = 278656 }
        Mock.zone, Mock.subzone = "Tanaris", ""
    end)
    Mock.Play(4)
    for _, place in ipairs({ { 230, "Blackrock Depths", 14 }, { 2974, "A Hold with a Name Longer than Most", 23 }, { 0, "Winterspring", 23, 1 },
        { 0, "Mulgore", 23, 2 } }) do
        Mock.hour, Mock.swim, Mock.under = place[3], place[4] == 1, place[4] == 2
        Mock.Enter(place[1], place[1] == 0 and "none" or "party", place[2])
        Mock.Play(4)
        fits("the card in " .. place[2], BiomeSynergyCard, true)
        Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
        Mock.Play(0.3)
        fits("the popup in " .. place[2], BiomeSynergyMinimapPopup)
        Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
        Mock.Play(11)
    end
    -- an item's tooltip and the places that wake it, by the game's own names for them: the longest lists, the longest names
    Mock.named, Mock.hour, Mock.swim, Mock.under = true, 14, false, false
    for _, item in ipairs({ 19120, 14557, 286978, 278611, 18706, 278203, 278545, 278930 }) do
        Mock.Over(item, 700, 300)
        local where = "the tooltip of " .. item
        check(language .. ", letters " .. size .. ": " .. where .. " isn't made much wider", GameTooltip:GetWidth() < 400, GameTooltip:GetWidth())
        Mock.Hold("LCTRL")
        Mock.Play(0.4)
        local up = BiomeSynergyItemPlaces and BiomeSynergyItemPlaces:IsVisible()
        check(language .. ": places for " .. item, (up or false) == (item < 278200 or item == 278611 or item == 286978), up)
        if up then
            fits("the places of " .. item, BiomeSynergyItemPlaces)
            local l, b, r, t = Mock.Rect(BiomeSynergyItemPlaces)
            check(language .. ", letters " .. size .. ": the places of " .. item .. " are on the screen", l >= 0 and b >= 0 and r <= 1366 and t <= 768,
                table.concat({ l, b, r, t }, " "))
        end
        Mock.Release("LCTRL")
    end
    BiomeSynergyDB.itemPlaces = "tooltip"
    for _, item in ipairs({ 19120, 14557, 286978 }) do
        Mock.Over(item, 700, 300)
        local high = GameTooltip:GetHeight()
        Mock.Hold("LCTRL")
        Mock.Play(0.4)
        local said = table.concat(texts(GameTooltip), " ")
        check(language .. ": the places of " .. item .. " inside the tooltip", said:find("|cffd8ba77", 1, true) and GameTooltip:GetHeight() > high + 60)
        fits("the places of " .. item .. " inside the tooltip", GameTooltip)
        Mock.Release("LCTRL")
    end
    Mock.Away()
    Mock.named = false
    BS.Choice.Again()
    Mock.Play(1)
    fits("the question", BiomeSynergyChoice)
    BiomeSynergyChoice:Hide()
    BS.Settings.Toggle()
    Mock.Play(3)
    -- (made with the letters a size smaller, and made bigger while it's open)
    BiomeSynergyDB.fontSize = size - 2
    BS.Utils.ApplyFontSize()
    BS.Settings.Relayout()
    BiomeSynergyDB.fontSize = size
    BS.Utils.ApplyFontSize()
    BS.Settings.Relayout()
    local page
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "ScrollFrame" and frame:IsVisible() then page = frame end
        if frame.kind == "Button" and frame.spec and frame.spec.confirm then frame:Click("LeftButton") end
    end
    fits("the settings' menu", BiomeSynergySettings)
    local function Column(frame)
        for _, region in ipairs(frame.regions or {}) do
            if region.kind == "FontString" and region:IsVisible() and region.text ~= "" then
                local left = Mock.Rect(region)
                check(language .. ", letters " .. size .. ": the menu's " .. region.text .. " ends before the page",
                    left + region:GetStringWidth() * Mock.Scale(region) < Mock.Rect(page) - 8)
            end
        end
        for _, child in ipairs(frame.children or {}) do
            if child ~= page then Column(child) end
        end
    end
    Column(BiomeSynergySettings)
    fits("the settings", page, true)
    for _, frame in ipairs(Mock.frames) do
        if (frame.kind == "Button" or frame.kind == "Slider") and frame:IsVisible() and frame.hooks.OnEnter then
            Mock.Run(frame, "OnEnter")
            Mock.Play(0.25)
            if BiomeSynergySettingsPreview and BiomeSynergySettingsPreview.shown then fits("a sketch", BiomeSynergySettingsPreview) end
            Mock.Run(frame, "OnLeave")
        end
    end
    BiomeSynergySettings.version:Click("LeftButton")
    Mock.Play(0.3)
    fits("what's new", BiomeSynergyNews)
    check(language .. ", letters " .. size .. ": what's new is on the screen", BiomeSynergyNews:GetHeight() < 768 * 0.95, BiomeSynergyNews:GetHeight())
    BS.News.Close()
    SettingsPanel:Hide()
    BS.Edit.Start()
    Mock.Play(0.3)
    fits("edit mode", BiomeSynergyEditBar, true)
    -- (its name, its switch and its button stand beside each other)
    local ends = 0
    for _, piece in ipairs({ BiomeSynergyEditBar, unpack(BiomeSynergyEditBar.children) }) do
        local text
        for _, region in ipairs(piece.regions) do text = text or region.kind == "FontString" and region end
        local left = Mock.Rect(piece == BiomeSynergyEditBar and text or piece)
        check(language .. ", letters " .. size .. ": " .. text.text .. " in edit mode's bar has its place", left > ends + 5, left .. " after " .. ends)
        ends = Mock.Rect(text) + text:GetUnboundedStringWidth() * Mock.Scale(text)
    end
    local _, _, right = Mock.Rect(BiomeSynergyEditBar)
    check(language .. ", letters " .. size .. ": the bar holds them all", ends < right - 5)
    BS.Edit.Stop()
    check(language .. ": no errors at any size", #BS.errors == 0, BS.errors[1] and BS.errors[1].message)
    check(language .. ": no words that were there before their font", Mock.refonted == nil, Mock.refonted)
end

-- Every text of ours, in every language: suite.py looks at each sign, whether the game's font has it (game_fonts.py).
SAID = {}

for _, name in ipairs(LANGUAGES) do
    language = name
    Mock.said = {}
    for _, letters in ipairs({ 0, 5 }) do
        size = letters
        Fits()
    end
    Mock.locale = nil -- (chosen in an English game)
    local BS = Mock.Boot({ language = language, cardBars = true }, function()
        Mock.gear = { [2] = 278611, [9] = 278915, [11] = 278656 }
        Mock.zone, Mock.subzone = "Mulgore", ""
    end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(3)
    local said = table.concat(texts(BiomeSynergyCard), " ")
    Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
    Mock.Play(1)
    Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
    Mock.Play(14)
    BS.Settings.Toggle()
    Mock.Play(3)
    local links = BS.Settings.Parts()
    for index = 1, #links do
        links[index]:Click("LeftButton")
        Mock.Play(0.3)
    end
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "Button" and frame:IsVisible() and frame.hooks.OnEnter then
            Mock.Run(frame, "OnEnter")
            Mock.Play(0.25)
            Mock.Run(frame, "OnLeave")
        end
    end
    SettingsPanel:Hide()
    Mock.Play(0.5)
    for _, word in ipairs({ "status", "tour" }) do
        SlashCmdList.BIOMESYNERGY(word)
        Mock.Play(20)
    end
    BS.Tour.Stop()
    SAID[language] = Mock.said
    Mock.said = nil
    check(language .. ": no errors", #BS.errors == 0, BS.errors[1] and BS.errors[1].message)
    check(language .. ": the card speaks it", BS.Locale.Current() == language
        and (said:find("The frost wakes your gear", 1, true) ~= nil) == (language == "enUS"), said)
end

PASSED = passed
