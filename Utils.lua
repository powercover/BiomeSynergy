local _, BS = ...

BS.Utils = {}

local Utils = BS.Utils

local ADDON_NAME = "Biome Synergy"

function Utils.IsSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end

    -- a check that fails counts as secret: the value isn't safe to compare or do sums with
    local ok, secret = pcall(issecretvalue, value)
    return not ok or secret == true
end

function Utils.IsUsableNumber(value)
    return type(value) == "number" and not Utils.IsSecret(value)
end

-- Checked for a secret before it's compared: comparing a secret string is itself an error.
function Utils.IsUsableString(value)
    return type(value) == "string" and not Utils.IsSecret(value) and value ~= ""
end

local function Answered(ok, first, ...)
    if not ok or Utils.IsSecret(first) then
        return
    end
    return first, ...
end

-- Calls a Blizzard function that may be missing, fail, or answer with a secret value: nothing
-- comes back then. Every result comes back otherwise, nils in between included.
function Utils.Call(func, ...)
    if type(func) ~= "function" then
        return
    end
    return Answered(pcall(func, ...))
end

-- A plain yes: no answer the client keeps secret (one can't even be tested), and none from another addon's function that
-- fails. For whatever is asked of others' frames.
function Utils.Yes(ask, ...)
    local answer = Utils.Call(ask, ...)
    return not Utils.IsSecret(answer) and answer == true
end

-- --- errors ------------------------------------------------------------------------------------

-- Errors the addon caught (Utils.Protect): the last few, each with how often it happened.
-- /biome status lists them.
BS.errors = {}
local MAX_ERRORS = 10

function Utils.NoteError(label, err)
    -- an error carrying a secret value can't be compared with the ones noted before
    local message = Utils.IsSecret(err) and "(secret value)" or tostring(err)
    if Utils.IsSecret(message) then
        message = "(secret value)"
    end
    for _, known in ipairs(BS.errors) do
        if known.message == message then
            known.count = known.count + 1
            return
        end
    end
    if #BS.errors >= MAX_ERRORS then
        table.remove(BS.errors, 1)
    end
    BS.errors[#BS.errors + 1] = { label = label, message = message, count = 1 }
    if BiomeSynergyDB and BiomeSynergyDB.debug and type(Utils.Print) == "function" then
        Utils.Print(label .. ": " .. message)
    end
end

local function Settled(label, ok, ...)
    if ok then
        return ...
    end
    Utils.NoteError(label, (...))
end

-- `fn` wrapped so an error in it is caught and noted (Utils.NoteError) instead of reaching the
-- game's error frame, or the Blizzard code that called it when `fn` hooks it: an addon's mistake
-- must never break the game's zone text, a menu or another addon's data bar.
function Utils.Protect(label, fn)
    return function(...)
        return Settled(label, pcall(fn, ...))
    end
end

-- `step(frame, elapsed)` every frame while `frame` shows. A mistake in it can come once, not sixty times a second:
-- it's noted, the frame stops, and `stop` puts things in order.
function Utils.Loop(frame, label, step, stop)
    frame:SetScript("OnUpdate", function(self, elapsed)
        local ok, err = pcall(step, self, elapsed)
        if not ok then
            self:SetScript("OnUpdate", nil)
            Utils.NoteError(label, err)
            if stop then
                Settled(label, pcall(stop))
            end
        end
    end)
end

function Utils.CopyDefaults(target, defaults)
    if type(target) ~= "table" then
        target = {}
    end

    for key, value in pairs(defaults) do
        if type(target[key]) ~= type(value) then -- (not there; or not what it should be, in a file changed by hand)
            if type(value) == "table" then
                target[key] = Utils.CopyDefaults({}, value)
            else
                target[key] = value
            end
        end
    end

    return target
end

function Utils.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffd9b978" .. ADDON_NAME .. "|r: " .. tostring(message))
end

-- A flat-colored texture, used throughout the addon's custom frames (the settings, the popup).
function Utils.Pixel(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    texture:SetVertexColor(r, g, b, a or 1)
    return texture
end

-- The addon's accent color: the color of the place you're in (Place.lua), or the one picked in the
-- settings, or the default gold.
local GOLD = { 0.85, 0.65, 0.2 }
local picked = { 0, 0, 0 } -- one table, used again: the card asks every frame it fades

-- The picked one, or the default: red, green, blue.
function Utils.PickedColor()
    local color = BiomeSynergyDB and BiomeSynergyDB.accentColor
    if type(color) == "table" and type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number" then
        return color.r, color.g, color.b
    end
    return GOLD[1], GOLD[2], GOLD[3]
end

function Utils.AccentColor()
    local saved = BiomeSynergyDB
    if not saved or saved.placeAccent ~= false then
        return BS.Place and BS.Place.Color() or GOLD
    end
    picked[1], picked[2], picked[3] = Utils.PickedColor()
    return picked
end

-- A 1px border around `target` (default: `parent`), drawn on `parent`, like the settings
-- panel's boxes.
function Utils.Border(parent, r, g, b, a, target)
    target = target or parent
    local edges = {}
    local function Edge(from, to, horizontal)
        local line = Utils.Pixel(parent, "BORDER", r, g, b, a)
        line:SetPoint(from, target, from, 0, 0)
        line:SetPoint(to, target, to, 0, 0)
        if horizontal then
            line:SetHeight(1)
        else
            line:SetWidth(1)
        end
        edges[#edges + 1] = line
    end
    Edge("TOPLEFT", "TOPRIGHT", true)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    Edge("TOPLEFT", "BOTTOMLEFT", false)
    Edge("TOPRIGHT", "BOTTOMRIGHT", false)
    return edges
end

-- The addon's fonts: Blizzard's, at their size plus the text size offset chosen in the settings
-- (-5 to +5). The addon's text uses these (Utils.FontString), so a new offset resizes all of it.
local FONT_TEMPLATES = {
    Highlight = { template = "GameFontHighlight" },
    Normal = { template = "GameFontNormal" },
    HighlightSmall = { template = "GameFontHighlightSmall" },
    NormalSmall = { template = "GameFontNormalSmall" },
    NormalLarge = { template = "GameFontNormalLarge" },
    Disable = { template = "GameFontDisable" },
}
-- Like Blizzard's, each is a family with one font per alphabet, so every language's text shows,
-- also when the language picked in the settings isn't the game's.
local ALPHABETS = { "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }
local fonts, fontMembers = {}, {}

function Utils.FontOffset()
    local value = BiomeSynergyDB and BiomeSynergyDB.fontSize
    if type(value) ~= "number" then
        return 0
    end
    return math.max(-5, math.min(5, math.floor(value + 0.5)))
end

local function TemplateMembers(template, flags)
    local members = {}
    for _, alphabet in ipairs(ALPHABETS) do
        local source = template
        if type(template.GetFontObjectForAlphabet) == "function" then
            source = template:GetFontObjectForAlphabet(alphabet) or template
        end
        local file, height, ownFlags
        if type(source.GetFont) == "function" then
            file, height, ownFlags = source:GetFont()
        end
        if file and height then
            members[#members + 1] = {
                alphabet = alphabet, file = file, height = height, flags = flags or ownFlags or "", source = source,
            }
        end
    end
    return members
end

-- A font `name` from the game's font `source`, at `height` with `flags`, for every alphabet the game has (the zone
-- text's family: Korean and Chinese letters too, whichever language the addon speaks on whichever client). Nil
-- without font families: the caller makes a plain font then.
function Utils.Family(name, source, height, flags)
    if type(CreateFontFamily) ~= "function" or not source then
        return nil
    end
    local members = TemplateMembers(source, flags)
    local base = members[1] and members[1].height
    if not (base and base > 0) then
        return nil
    end
    local definition = {}
    for index, member in ipairs(members) do
        definition[index] = { alphabet = member.alphabet, file = member.file, height = height * member.height / base, flags = member.flags }
    end
    local ok, font = pcall(CreateFontFamily, name, definition)
    if not (ok and font) then
        return nil
    end
    for _, member in ipairs(members) do
        local target = font:GetFontObjectForAlphabet(member.alphabet)
        if target then
            target:SetShadowColor(0, 0, 0, 0.8)
            target:SetShadowOffset(1, -1)
        end
    end
    return font
end

-- In a dungeon, a raid, a battleground or an arena: a fight can start any moment there, and nothing of ours may
-- cover the screen in one.
function Utils.InInstance()
    if type(IsInInstance) ~= "function" then
        return false
    end
    local inside, kind = IsInInstance()
    return inside == true and kind ~= "none" and kind ~= nil
end

-- A fight: yours, or a boss your group is on while you aren't in it yourself (dead, or not there yet).
function Utils.InFight()
    if InCombatLockdown() then
        return true
    end
    return C_InstanceEncounter and Utils.Call(C_InstanceEncounter.IsEncounterInProgress) == true or false
end

local function CreateAddonFont(key, spec)
    local template = _G[spec.template]
    if not template then
        return nil
    end
    local name = "BiomeSynergyFont" .. key
    local members = TemplateMembers(template, spec.flags)
    if type(CreateFontFamily) == "function" and #members > 0 then
        local definition = {}
        for index, member in ipairs(members) do
            definition[index] = { alphabet = member.alphabet, file = member.file, height = member.height, flags = member.flags }
        end
        local ok, font = pcall(CreateFontFamily, name, definition)
        if ok and font then
            -- A family's definition has no color or shadow: each member takes Blizzard's.
            for _, member in ipairs(members) do
                local target = font:GetFontObjectForAlphabet(member.alphabet)
                if target then
                    target:SetTextColor(member.source:GetTextColor())
                    target:SetShadowColor(member.source:GetShadowColor())
                    target:SetShadowOffset(member.source:GetShadowOffset())
                end
            end
            fontMembers[key] = members
            return font
        end
    end
    -- Without font families: one font, in the game's own alphabet.
    if type(CreateFont) ~= "function" then
        return nil
    end
    local font = CreateFont(name)
    font:CopyFontObject(template)
    local file, height, flags = font:GetFont()
    fontMembers[key] = { { file = file, height = height, flags = spec.flags or flags or "" } }
    return font
end

-- The addon's font object for `key`: Highlight, Normal, HighlightSmall, NormalSmall,
-- NormalLarge or Disable.
function Utils.Font(key)
    return fonts[key] or _G["GameFont" .. key] or GameFontHighlight
end

-- A font string in the addon's font `key`.
function Utils.FontString(parent, layer, key)
    local text = parent:CreateFontString(nil, layer or "OVERLAY")
    text:SetFontObject(Utils.Font(key))
    return text
end

-- Makes a line smaller until it fits in `room`, down to `least` of its size. (It's measured again each time: small letters
-- are spaced by whole pixels, so a text at half its size isn't quite half as wide.) Its scale, and how wide it shows.
function Utils.Shrink(text, room, least)
    text:SetTextScale(1)
    local scale, wide = 1, text:GetUnboundedStringWidth() or 0
    for _ = 1, 4 do
        if wide <= room or scale <= least then
            break
        end
        scale = math.max(least, scale * room / wide)
        text:SetTextScale(scale)
        wide = text:GetUnboundedStringWidth() or 0
    end
    return scale, wide
end

-- Words in one line of `room`: never cut, and never into what's beside them, in any language and at any text size.
function Utils.Fit(text, words, room)
    text:SetText(words)
    return Utils.Shrink(text, room, 0.6)
end

function Utils.ApplyFontSize()
    local offset = Utils.FontOffset()
    for key, spec in pairs(FONT_TEMPLATES) do
        local font = fonts[key]
        if not font then
            font = CreateAddonFont(key, spec)
            fonts[key] = font
        end
        for _, member in ipairs(font and fontMembers[key] or {}) do
            local target = font
            if member.alphabet and type(font.GetFontObjectForAlphabet) == "function" then
                target = font:GetFontObjectForAlphabet(member.alphabet) or font
            end
            local height = member.height + offset
            target:SetFont(member.file, math.max(4, height), member.flags)
        end
    end
end

Utils.ApplyFontSize()

-- A flat button in the addon's own style (dark fill, 1px border, soft hover glow). Its label is
-- a plain font string rather than the button's own text (SetFontString): in the game, button
-- text showed Cyrillic as boxes while the plain font strings around it (headings, notes) showed
-- it fine. :SetText, :GetText and :GetFontString work on the label as on Blizzard's buttons.
function Utils.CreateFlatButton(parent, width, height)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width or 120, height or 22)
    button.back = Utils.Pixel(button, "BACKGROUND", 0.12, 0.12, 0.135, 1)
    button.back:SetAllPoints()
    Utils.Border(button, 0.3, 0.3, 0.33, 1)
    local glow = Utils.Pixel(button, "HIGHLIGHT", 1, 1, 1, 0.07)
    glow:SetAllPoints()
    local text = Utils.FontString(button, "OVERLAY", "HighlightSmall")
    text:SetWordWrap(false)
    -- Pressed, the label dips a pixel (what SetPushedTextOffset did).
    local function Place(dip)
        text:SetPoint("LEFT", button, "LEFT", 8, dip)
        text:SetPoint("RIGHT", button, "RIGHT", -8, dip)
    end
    Place(0)
    button:HookScript("OnMouseDown", function(self)
        if self:IsEnabled() then
            Place(-1)
        end
    end)
    button:HookScript("OnMouseUp", function()
        Place(0)
    end)
    function button:SetText(value)
        text:SetText(value)
    end
    function button:GetText()
        return text:GetText()
    end
    function button:GetFontString()
        return text
    end
    return button
end

-- The dot between the parts of a line. The game's Cyrillic font has no middle dot, it draws a box: there it's a bullet, which
-- all the game's fonts have. (tests/kit/game_fonts.py knows their signs.)
local CYRILLIC = { ruRU = true, ukUA = true }

function Utils.Dot()
    return (CYRILLIC[BS.Locale.Current()] or CYRILLIC[GetLocale()]) and "•" or "·"
end

-- Upper case for the small headings, in any of the addon's languages: string.upper only knows
-- English letters, so accented Latin (é, ü, ñ) and Cyrillic (ж, і, ї, є, ґ) letters are mapped
-- here. Other scripts have no case. A text with codes of the client's in it stays as it is: in capitals they'd mean nothing.
function Utils.Upper(text)
    if text:find("|", 1, true) then
        return text
    end
    -- By byte range, not string.upper: that follows the process locale, which can touch the
    -- bytes of UTF-8 letters.
    text = text:gsub("[a-z]", function(letter)
        return string.char(letter:byte() - 32)
    end)
    text = text:gsub("\195\159", "SS") -- (German's ß has no capital)
    text = text:gsub("\195([\160-\190])", function(byte)
        if byte == "\183" then
            return nil
        end
        return "\195" .. string.char(byte:byte() - 32)
    end)
    text = text:gsub("\208([\176-\191])", function(byte)
        return "\208" .. string.char(byte:byte() - 32)
    end)
    text = text:gsub("\209([\128-\143])", function(byte)
        return "\208" .. string.char(byte:byte() + 32)
    end)
    text = text:gsub("\209([\144-\159])", function(byte)
        return "\208" .. string.char(byte:byte() - 16)
    end)
    text = text:gsub("\210\145", "\210\144")
    return text
end

function Utils.Trim(value)
    if type(value) ~= "string" then
        return ""
    end
    -- (not %s: depending on the computer's language that takes half of a Cyrillic letter for a space)
    return (value:gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", ""))
end
