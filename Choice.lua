local _, BS = ...

-- Two addons for one thing: if another one also draws its own message for a new zone, the player is asked
-- once which to keep, as nameplate addons do. Once an account, never in a fight, never again: closed without
-- an answer, both stay on. The settings can ask again.
BS.Choice = {}

local Choice = BS.Choice
local Utils = BS.Utils
local L = BS.L

local WAIT = 8 -- seconds after login: every addon is in, and the first card is gone
local PAD, WIDTH, BUTTON_H = 20, 400, 28
-- Addons known to show a message of their own on entering a zone.
local KNOWN = { zonewise = true }

local dialog, rivals
local Ask
local due = false -- it's to be asked again in a moment

local function Info(index)
    local name, title, notes = Utils.Call(C_AddOns and C_AddOns.GetAddOnInfo, index)
    return Utils.IsUsableString(name) and name or nil, Utils.IsUsableString(title) and title or "",
        Utils.IsUsableString(notes) and notes or ""
end

local function Plain(text)
    return Utils.Trim((text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")))
end

-- One whose own words say it does the same: it has to name the zone text, or a message for a new zone.
local function LooksLike(title, notes)
    local words = (Plain(title) .. " " .. Plain(notes)):lower()
    return words:find("zone text", 1, true) ~= nil or words:find("zone toast", 1, true) ~= nil or words:find("zone banner", 1, true) ~= nil
        or words:find("zone card", 1, true) ~= nil or words:find("zone splash", 1, true) ~= nil
end

function Choice.Rivals()
    local list = {}
    for index = 1, Utils.Call(C_AddOns and C_AddOns.GetNumAddOns) or 0 do
        local name, title, notes = Info(index)
        if name and name ~= "BiomeSynergy" and Utils.Call(C_AddOns.IsAddOnLoaded, index) == true
            and (KNOWN[name:lower()] or LooksLike(title, notes)) then
            list[#list + 1] = { name = name, title = Plain(title) ~= "" and Plain(title) or name }
        end
        BS.Queue.Rest()
    end
    return list
end

local function Answer(pick)
    if pick == "ours" and InCombatLockdown() then
        Utils.Print(L["Reloading waits until the fight is over."]) -- (the game won't reload in one: it stays open)
        return
    end
    BiomeSynergyDB.asked = { cards = pick }
    dialog.answered = true
    dialog:Hide()
    if pick == "ours" then
        BiomeSynergyDB.card = true
        for _, rival in ipairs(rivals) do
            Utils.Call(C_AddOns.DisableAddOn, rival.name)
        end
        ReloadUI()
    elseif pick == "theirs" then
        BiomeSynergyDB.card = false
        BS.ApplySettings()
        Utils.Print(L["The zone card is off. The minimap button and the map text stay. /biome brings the card back."])
    else
        BiomeSynergyDB.card = true
        BS.ApplySettings()
    end
end

local function Option(index, pick)
    local button = Utils.CreateFlatButton(dialog, WIDTH - 2 * PAD, BUTTON_H)
    button:SetScript("OnClick", Utils.Protect("choice", function()
        Answer(pick)
    end))
    button.note = Utils.FontString(dialog, "OVERLAY", "HighlightSmall")
    button.note:SetTextColor(0.62, 0.62, 0.66)
    button.note:SetJustifyH("LEFT")
    button.note:SetWidth(WIDTH - 2 * PAD - 4)
    button.note:SetWordWrap(true)
    dialog.options[index] = button
end

local function Build()
    dialog = CreateFrame("Frame", "BiomeSynergyChoice", UIParent)
    dialog:SetFrameStrata("DIALOG")
    dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
    dialog:SetSize(WIDTH, 200)
    dialog:EnableMouse(true)
    dialog:Hide()
    dialog.options = {}
    Utils.Pixel(dialog, "BACKGROUND", 0.055, 0.055, 0.065, 0.97):SetAllPoints()
    Utils.Border(dialog, 0.24, 0.24, 0.27, 1)
    dialog.stripe = Utils.Pixel(dialog, "ARTWORK", 1, 1, 1, 1)
    dialog.stripe:SetHeight(2)
    dialog.stripe:SetPoint("TOPLEFT")
    dialog.stripe:SetPoint("TOPRIGHT")
    dialog.title = Utils.FontString(dialog, "OVERLAY", "NormalLarge")
    dialog.title:SetTextColor(0.96, 0.96, 0.96)
    dialog.title:SetPoint("TOPLEFT", dialog, "TOPLEFT", PAD, -PAD)
    dialog.body = Utils.FontString(dialog, "OVERLAY", "Highlight")
    dialog.body:SetTextColor(0.84, 0.84, 0.86)
    dialog.body:SetJustifyH("LEFT")
    dialog.body:SetWidth(WIDTH - 2 * PAD)
    dialog.body:SetWordWrap(true)
    dialog.body:SetPoint("TOPLEFT", dialog.title, "BOTTOMLEFT", 0, -10)
    Option(1, "both")
    Option(2, "ours")
    Option(3, "theirs")
    dialog:SetScript("OnHide", Utils.Protect("choice", function()
        if dialog.answered then
            return
        end
        -- (no answer: the game closes every window behind a loading screen, and as the interface returns after Alt+Z.
        -- So it doesn't wait for that: it goes with the interface, and asks again)
        if BS.Loading() or dialog:IsShown() then
            dialog:Hide()
            Choice.Later()
            return
        end
        BiomeSynergyDB.asked = { cards = "both" }
    end))
    local close = Utils.CreateFlatButton(dialog, 24, 22)
    close:SetText("x")
    close:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -8, -10)
    close:SetScript("OnClick", function()
        dialog:Hide()
    end)
    -- (Escape closes it, as the game's own windows)
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "BiomeSynergyChoice")
    end
end

function Choice.Show(list)
    if not dialog then
        Build()
    end
    rivals = list
    dialog.answered = false
    dialog:Show() -- (before it's laid out: the game measures a text right only where it shows)
    local names = {}
    for index, rival in ipairs(list) do
        names[index] = rival.title
    end
    local theirs = table.concat(names, ", ")
    local accent = Utils.AccentColor()
    dialog.stripe:SetVertexColor(accent[1], accent[2], accent[3])
    dialog.body:SetText(string.format(L["Biome Synergy and %s both show something when you enter a new zone. Which do you want?"], theirs))
    local words = {
        { L["Use both"], L["They work together. This is what happens if you close this window."] },
        { L["Only Biome Synergy"], string.format(L["Turns %s off for all characters and reloads the game's windows."], theirs) },
        { string.format(L["Only %s"], theirs), L["Turns our zone card off. The minimap button and the map text stay."] },
    }
    Utils.Fit(dialog.title, L["Two addons show the zone's name"], WIDTH - 2 * PAD - 24)
    local y = PAD + (dialog.title:GetStringHeight() or 16) + 10 + (dialog.body:GetStringHeight() or 28) + 18
    for index, button in ipairs(dialog.options) do
        Utils.Fit(button:GetFontString(), words[index][1], WIDTH - 2 * PAD - 16)
        button.note:SetText(words[index][2])
        button:SetPoint("TOPLEFT", dialog, "TOPLEFT", PAD, -y)
        y = y + BUTTON_H + 5
        button.note:SetPoint("TOPLEFT", dialog, "TOPLEFT", PAD + 2, -y)
        y = y + (button.note:GetStringHeight() or 12) + 13
    end
    dialog:SetHeight(y + 8)
end

-- When it's quiet: not in a fight, a dungeon or a raid, no card on screen, and the screen there to be seen.
function Ask()
    due = false
    if BiomeSynergyDB.asked or dialog and dialog:IsShown() then
        return -- (meanwhile, from the settings)
    end
    if Utils.InFight() or BS.Card.IsUp() or Utils.InInstance() or BS.Loading() or not UIParent:IsShown() then
        Choice.Later()
        return
    end
    Utils.Protect("choice", Choice.Show)(rivals)
end

-- (never at once: the game tells of a fight a moment before it counts as one)
function Choice.Later()
    if not due then
        due = true
        C_Timer.After(5, Ask)
    end
end

-- A fight starts with the question open: it goes, not answered, and comes again when it's quiet.
function Choice.Wait()
    if dialog and dialog:IsShown() then
        dialog.answered = true -- (only so that closing it isn't an answer)
        dialog:Hide()
        Choice.Later()
    end
end

function Choice.Start()
    if BiomeSynergyDB.asked or BiomeSynergyDB.card == false then
        return
    end
    C_Timer.After(WAIT, function()
        BS.Queue.Add("choice", function()
            rivals = Choice.Rivals()
            if #rivals > 0 then
                Ask()
            end
        end)
    end)
end

-- From the settings.
function Choice.Again()
    local list = Choice.Rivals()
    if #list > 0 then
        BS.Settings.Hide()
        Choice.Show(list)
    else
        Utils.Print(L["No other addon here shows its own message for a new zone."])
    end
end
