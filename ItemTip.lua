local _, BS = ...

-- An item's tooltip says whether the gear is awake where you are, or when it will be: by night, by day, in the water. While
-- Shift, Ctrl or Alt is down, every place that wakes it stands there too: in a panel of ours by the tooltip, or in the tooltip
-- itself (the setting `itemPlaces`: "panel", "tooltip" or "off").
--
-- The rule is the owner's, and has no more to it: one of the game's two tooltips is on the screen, the item in it is one of ours,
-- a key is down: the places show. The key goes up: they're gone. In a fight, though, those keys are the fight's.
--
-- So while one of the two is on the screen, the key itself is looked at, every frame (Step), and at no other time. The game's word
-- of a key going down (MODIFIER_STATE_CHANGED) won't do: it doesn't come while a box of text has the focus, a search box say.
--
-- Our line goes in as the game asks the addons for theirs (OnItem), each time it makes a tooltip. Nothing here makes one anew:
-- from an addon, that can break the game's own.
BS.ItemTip = {}

local ItemTip = BS.ItemTip
local Utils, Place, Synergy = BS.Utils, BS.Place, BS.Synergy
local L = BS.L

local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"

local function How()
    return BiomeSynergyDB and BiomeSynergyDB.itemPlaces or "panel"
end

-- --- the places that wake it ---------------------------------------------------------------------

-- The kinds of places as they're listed, and their headings. (The continents have theirs from the game's map.)
local KINDS = { "raids", "dungeons", "battlegrounds", "kalimdor", "eastern", "places" }
local HEADINGS = { raids = "Raids", dungeons = "Dungeons", battlegrounds = "Battlegrounds", places = "Elsewhere" }
local CONTINENTS = { kalimdor = 1414, eastern = 1415 }

local known -- every place of BS.WORLD: a set
local parts -- a place to its parts with biomes of their own
local made = {} -- what gear answers to, to its list: made once

local function Name(areaID)
    local name = C_Map and Utils.Call(C_Map.GetAreaInfo, areaID)
    -- (the French game has the English name in brackets after some)
    return Utils.IsUsableString(name) and name:gsub(" *%(.-%)$", "") or nil
end

local function Heading(kind)
    if HEADINGS[kind] then
        return L[HEADINGS[kind]]
    end
    local map = C_Map and Utils.Call(C_Map.GetMapInfo, CONTINENTS[kind])
    return type(map) == "table" and Utils.IsUsableString(map.name) and map.name or kind == "eastern" and "Eastern Kingdoms" or "Kalimdor"
end

local function Wakes(data, areaID)
    if data.place then
        for _, id in ipairs(BS.PLACES[data.place] or {}) do
            if id == areaID then
                return true
            end
        end
        return false
    end
    for word in data.when:gmatch("%a+") do
        if BS.AREAS[areaID] and BS.AREAS[areaID]:find(word, 1, true) then
            return true
        end
    end
    return false
end

local function WakesInside(data, areaID)
    for _, part in ipairs(parts[areaID] or {}) do
        if Wakes(data, part) then
            return true
        end
    end
    return false
end

-- By level, then by name in the game's language.
local function Before(one, two)
    if one.level ~= two.level then
        return (one.level or 0) < (two.level or 0)
    elseif type(strcmputf8i) == "function" then
        return strcmputf8i(one.name, two.name) < 0
    end
    return one.name < two.name
end

local function Learn()
    known, parts = {}, {}
    for _, group in pairs(BS.WORLD) do
        for _, areaID in ipairs(group) do
            known[areaID] = true
        end
    end
    for part, whole in pairs(BS.AREA_PARENT) do
        parts[whole] = parts[whole] or {}
        table.insert(parts[whole], part)
    end
end

-- One place into its group, if it wakes gear that answers to `data`. Of a dungeon or a raid a part may do so (`part`); a town is
-- listed, with its zone (`home`), where the zone itself doesn't.
local function Take(group, data, areaID, kind)
    local whole, home, name = Wakes(data, areaID), BS.AREA_PARENT[areaID], Name(areaID)
    if not name or kind == "places" and home and Wakes(data, home) then
        return
    end
    if whole or kind ~= "kalimdor" and kind ~= "eastern" and kind ~= "places" and WakesInside(data, areaID) then
        group[#group + 1] = { id = areaID, name = name, level = BS.LEVELS[areaID], part = not whole,
            home = kind == "places" and home and Name(home) or nil }
    end
end

-- Every place that wakes gear which answers to `data`, in groups: { heading = its words, { id, name, level, part, home }, ... };
-- `count`: how many.
function ItemTip.Places(data)
    local key = data.place or data.when
    if made[key] then
        return made[key]
    end
    if not known then
        Learn()
    end
    local list = { count = 0 }
    for _, kind in ipairs(KINDS) do
        local group = { heading = Heading(kind) }
        for _, areaID in ipairs(BS.WORLD[kind]) do
            Take(group, data, areaID, kind)
        end
        -- (a place that only this gear names: an arena in the wilds)
        for _, areaID in ipairs(kind == "places" and data.place and BS.PLACES[data.place] or {}) do
            if not known[areaID] then
                Take(group, data, areaID, kind)
            end
        end
        if #group > 0 then
            table.sort(group, Before)
            list[#list + 1] = group
            list.count = list.count + #group
        end
    end
    made[key] = list
    return list
end

-- "1 place", "46 places". Russian and Ukrainian have a third form: for 2 to 4, and 22, 33, 104.
function ItemTip.Count(count)
    local language, last, ten = BS.Locale.Current(), count % 10, math.floor(count / 10) % 10 == 1
    local slavic = language == "ruRU" or language == "ukUA"
    if count == 1 or slavic and last == 1 and not ten then
        return string.format(L["%d place"], count)
    elseif slavic and last >= 2 and last <= 4 and not ten then
        return string.format(L["%d places (2 to 4)"], count)
    end
    return string.format(L["%d places"], count)
end

local function Hex(color)
    return string.format("|cff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255)
end

-- A place as it's listed: its level, its zone or "in part" after it in gray, and in `color` where you are.
local function Word(place, color)
    local name = Place.IsIn(place.id) and Hex(color) .. place.name .. "|r" or place.name
    local more = place.level or place.part and "(" .. L["in part"] .. ")" or place.home and "(" .. place.home .. ")"
    return more and name .. " |cff80808a" .. more .. "|r" or name
end

-- The mark between names, and the room after it: the game's own, which in Chinese is a wide one with its room in it.
local function Mark(room)
    local mark = Utils.IsUsableString(LIST_DELIMITER) and Utils.Trim(LIST_DELIMITER) or ","
    if mark == "," then
        return mark, room
    end
    return mark, ""
end

-- --- the line in the tooltip ---------------------------------------------------------------------

local EMBLEM = "|T" .. MEDIA .. "Icon:14:14|t "
local GRAY = { 0.62, 0.62, 0.66 }

-- What an item waits for that isn't a place: "night", "day" or "water". Nil: for places.
local function Condition(data)
    local when = data.when
    return (when == "night" or when == "day" or when == "water") and when or nil
end

-- The color of what wakes it here; gray while it rests.
local function Color(data, awake)
    if not awake then
        return GRAY
    end
    for word in (data.when or ""):gmatch("%a+") do
        if Condition(data) or Place.now.biomes[word] then
            return Place.INFO[word].color
        end
    end
    return Place.Color()
end

-- What the tooltip says: the words at its left, those at its right (none: nil).
local function Words(data, awake, worn)
    local what = Condition(data)
    if not what then
        return awake and (worn and L["Awake here"] or L["Wakes here"]) or L["Resting here"]
    end
    local left = awake and worn and L["Awake now"] or what == "night" and L["Wakes at night"] or what == "day" and L["Wakes by day"]
        or L["Wakes in the water"]
    if what == "water" then
        return left, not awake and L["resting now"] or nil
    elseif awake then
        return left, Place.Time()
    end
    local wait = Place.UntilTurn()
    return left, wait and string.format(L["in %s"], Place.Minutes(wait)) or L["resting now"]
end

-- --- a key held ----------------------------------------------------------------------------------

local watcher = CreateFrame("Frame") -- (shown, and so at work, only while one of the two tooltips is on the screen)
watcher:Hide()

-- One of them is down, and it's ours to answer.
local function Down()
    return Utils.Yes(IsModifierKeyDown) and not Utils.InFight()
end

-- The game's tooltips for an item, and those it sets beside them to compare it with what you wear. (Not any other addon's: many
-- are hidden ones that addons read items with, line by line.)
local function IsMain(tooltip)
    return tooltip == GameTooltip or tooltip == ItemRefTooltip
end

local function IsBeside(tooltip)
    return tooltip == ShoppingTooltip1 or tooltip == ShoppingTooltip2 or tooltip == ItemRefShoppingTooltip1
        or tooltip == ItemRefShoppingTooltip2
end

-- The game has put an item's lines into a tooltip, and asks for ours. `tip`: its data of the item.
local function OnItem(tooltip, tip)
    local main = IsMain(tooltip)
    if How() == "off" or not (main or IsBeside(tooltip)) or Place.now.zone == "" then
        return
    end
    local itemID = type(tip) == "table" and tip.id
    local data = Utils.IsUsableNumber(itemID) and Synergy.Answers(itemID, tip)
    if not data then
        return
    end
    local awake, worn = Synergy.State(itemID, data)
    local color = Color(data, awake)
    local left, right = Words(data, awake, worn)
    if main and not Condition(data) and not Utils.InFight() then
        right = string.format(L["Hold Shift, Ctrl or Alt: %s"], ItemTip.Count(ItemTip.Places(data).count))
    end
    if right then
        tooltip:AddDoubleLine(EMBLEM .. left, right, color[1], color[2], color[3], 0.62, 0.62, 0.66)
    else
        tooltip:AddLine(EMBLEM .. left, color[1], color[2], color[3])
    end
end

-- Whether a frame of the game's can be seen.
local function IsUp(frame)
    return frame ~= nil and Utils.Yes(frame.IsVisible, frame)
end

local function ItemOf(tooltip)
    local tip = tooltip:GetPrimaryTooltipData()
    if tip and tip.type == Enum.TooltipDataType.Item then
        return tip.id
    end
end

-- What the item in a tooltip on the screen answers to, if it's places.
local function Answer(tooltip)
    local itemID = IsUp(tooltip) and Utils.Call(ItemOf, tooltip)
    local data = Utils.IsUsableNumber(itemID) and Synergy.Answers(itemID)
    return data and not Condition(data) and data or nil
end

-- --- the panel: what it shows --------------------------------------------------------------------

local WIDTH, WIDEST = 430, 700
local PAD, VIEW = 13, 66 -- around it all; the picture's height
local LAND, VIEW_W, SPREAD = 900, (WIDTH - 2) / (VIEW / 120), 0.66 -- the picture: how wide its land is, how much shows, how far apart
local TOP = 8000 -- the level it stands at, in the highest layer: over bags, windows and talents, whoever drew them

local panel
local rows = {}

local function Text(font, r, g, b)
    local text = Utils.FontString(panel.front, "OVERLAY", font)
    text:SetTextColor(r, g, b)
    text:SetJustifyH("LEFT")
    return text
end

local function Build()
    panel = CreateFrame("Frame", "BiomeSynergyItemPlaces", UIParent)
    panel:SetFrameStrata("TOOLTIP")
    panel:SetFrameLevel(TOP)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(false)
    panel:SetSize(WIDTH, 200)
    panel:SetPoint("CENTER") -- (somewhere: its texts can be measured before it has its place)
    panel:Hide()
    for step, alpha in ipairs({ 0.22, 0.14, 0.07 }) do
        local shadow = Utils.Pixel(panel, "BACKGROUND", 0, 0, 0, alpha)
        shadow:SetDrawLayer("BACKGROUND", -8)
        shadow:SetPoint("TOPLEFT", -2 * step, 2 * step)
        shadow:SetPoint("BOTTOMRIGHT", 2 * step, -2 * step)
    end
    local body = Utils.Pixel(panel, "BACKGROUND", 0.055, 0.055, 0.065, 0.97)
    body:SetDrawLayer("BACKGROUND", -7)
    body:SetAllPoints()
    panel.scene = BS.Scene.New(panel, { width = VIEW_W, height = 120, mask = "Pane", density = 0.45, spread = SPREAD })
    panel.scene.canvas:SetScale(VIEW / 120)
    panel.scene.canvas:SetPoint("TOP", panel, "TOP", 0, -1)
    panel.front = CreateFrame("Frame", nil, panel)
    panel.front:SetAllPoints()
    panel.front:SetFrameLevel(TOP + 5)
    Utils.Border(panel.front, 0.24, 0.24, 0.27, 1)
    local shade = panel.front:CreateTexture(nil, "BACKGROUND")
    shade:SetTexture(MEDIA .. "Horizon")
    shade:SetVertexColor(0.055, 0.055, 0.065, 0.95)
    shade:SetPoint("TOPLEFT", panel, "TOPLEFT", 1, -22)
    shade:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", -1, -VIEW - 1)
    panel.title = Text("NormalLarge", 1, 0.93, 0.78)
    panel.title:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", PAD, -VIEW + 6)
    panel.count = Text("HighlightSmall", 0.80, 0.80, 0.83)
    panel.count:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", -PAD, -VIEW + 8)
    panel.rule = Utils.Pixel(panel.front, "ARTWORK", 1, 1, 1, 0.9)
    panel.rule:SetHeight(1)
    panel.rule:SetPoint("TOPLEFT", panel, "TOPLEFT", 1, -VIEW - 1)
    panel.rule:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -1, -VIEW - 1)
    panel:SetScript("OnHide", function()
        panel.scene:Idle()
    end)
end

local function Row(index)
    local row = rows[index]
    if not row then
        row = { head = Text("NormalSmall", 0.58, 0.58, 0.63), names = Text("HighlightSmall", 0.90, 0.90, 0.92) }
        row.head:SetTextScale(0.88)
        row.names:SetSpacing(3)
        rows[index] = row
    end
    return row
end

-- A group's names in lines of `room`, `gap` between them, broken between names and never inside one; `first`: what stands before
-- them. The label has the text then. Its widest line, and the text.
local function Pour(label, group, color, room, gap, first)
    local mark, space = Mark(gap)
    local text, line, widest = "", first and first .. "  " or "", 0
    for index, place in ipairs(group) do
        local word = Word(place, color) .. (index < #group and mark or "")
        local longer = line .. (index > 1 and space or "") .. word
        label:SetText(longer)
        if line ~= "" and (label:GetUnboundedStringWidth() or 0) > room then
            text, line = text .. line .. "\n", word
            label:SetText(word)
        else
            line = longer
        end
        widest = math.max(widest, label:GetUnboundedStringWidth() or 0)
    end
    label:SetText(text .. line)
    return widest, text .. line
end

-- All groups at this width: their names right of the widest heading. How high it comes to, and the widest line of names there is.
local function Lay(list, color, width)
    local head, widest = 0, 0
    for index, group in ipairs(list) do
        local row = Row(index)
        row.head:Show() -- (one that a shorter list had put away: the game measures only what shows)
        row.names:Show()
        row.head:SetText(Utils.Upper(group.heading))
        head = math.max(head, row.head:GetUnboundedStringWidth() or 0)
    end
    head = math.ceil(head) + 14
    local y = VIEW + 13
    for index, group in ipairs(list) do
        local row = rows[index]
        widest = math.max(widest, (Pour(row.names, group, color, width - head - 2 * PAD, "  ")))
        row.head:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -y - 1)
        row.names:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + head, -y)
        y = y + math.max(row.names:GetStringHeight() or 0, row.head:GetStringHeight() or 0) + 7
    end
    return math.ceil(y + 5), widest + head + 2 * PAD
end

-- What the picture shows: the item's biomes, or the land of a place it names (the one you're in, if it's there).
local look = {}

local function Look(data)
    local biomes = data.when
    if data.place then
        local first
        for _, areaID in ipairs(BS.PLACES[data.place]) do
            first = (not first or Place.IsIn(areaID)) and areaID or first
        end
        biomes = BS.AREAS[first] or BS.AREAS[BS.AREA_PARENT[first]] or ""
    end
    wipe(look)
    for word in biomes:gmatch("%a+") do
        look[word] = true
    end
    return look
end

local function Fill(data, fresh)
    local list, now = ItemTip.Places(data), Place.now
    local biomes, names = Look(data), {}
    for _, biome in ipairs(Place.BIOMES) do
        if biomes[biome] and not data.place then
            names[#names + 1] = L[Place.INFO[biome].name]
        end
    end
    local color = Place.Color()
    for _, biome in ipairs(Place.BIOMES) do
        if biomes[biome] then
            color = Place.INFO[biome].color
            break
        end
    end
    -- (a long list, long names or big letters make it wider, before it's too tall for the screen)
    local width, tall, need = WIDTH + 24 * math.max(0, Utils.FontOffset()), nil, nil
    local most, highest = math.min(WIDEST, (UIParent:GetWidth() or WIDEST) - 20), (UIParent:GetHeight() or 768) * 0.55
    while true do
        width = math.min(math.ceil(width), most)
        tall, need = Lay(list, color, width)
        if width >= most or tall <= highest and need <= width then
            break
        end
        width = math.max(need, width * 1.15)
    end
    for index = #list + 1, #rows do
        rows[index].head:Hide()
        rows[index].names:Hide()
    end
    panel:SetSize(width, tall)
    local wide = (width - 2) / (VIEW / 120)
    panel.scene:Resize(wide, math.max(1, wide / LAND), SPREAD * wide / VIEW_W)
    panel.scene:SetLook(biomes, now.night, 0, fresh, now.glow)
    panel.count:SetText(ItemTip.Count(list.count))
    Utils.Fit(panel.title, #names > 0 and Place.Join(names) or L["Where it wakes"],
        width - 2 * PAD - 14 - (panel.count:GetUnboundedStringWidth() or 0))
    panel.rule:SetVertexColor(color[1], color[2], color[3])
end

-- --- the panel: where it stands ------------------------------------------------------------------

local GAP, MARGIN = 5, 6 -- to the tooltip, to the screen's edges
local SMALL = 260 -- an item's button, a row of loot or a quest's reward is no bigger: what is, is a whole list's row

-- Edges in the screen's own units, whatever each frame's scale: left, bottom, right, top of the tooltip (from 1), of the two beside
-- it (5 and 9), of the item under the pointer (13; zeros for what isn't there) and of the screen (17); then the panel's size.
-- `was`: those it was put by.
local edges, was = {}, {}
local COUNT = 22

local function Edges(frame)
    local left, bottom, width, height = frame:GetRect()
    local scale = frame:GetEffectiveScale()
    if frame.CompareHeader and IsUp(frame.CompareHeader) then -- ("Equipped", on a tab over it)
        height = height + frame.CompareHeader:GetHeight()
    end
    return left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale
end

local function Put(at, left, bottom, right, top)
    edges[at], edges[at + 1], edges[at + 2], edges[at + 3] = left or 0, bottom or 0, right or 0, top or 0
end

local function Beside(tooltip)
    if tooltip == ItemRefTooltip then
        return ItemRefShoppingTooltip1, ItemRefShoppingTooltip2
    end
    return ShoppingTooltip1, ShoppingTooltip2
end

-- How much of two boxes is the same.
local function Shared(l, b, r, t, at)
    local wide = math.min(r, edges[at + 2]) - math.max(l, edges[at])
    local high = math.min(t, edges[at + 3]) - math.max(b, edges[at + 1])
    return wide > 0 and high > 0 and wide * high or 0
end

-- Where a panel `w` by `h` goes: under the tooltips, else over them, else beside them: the first with
-- room for it that leaves the item under the pointer in sight. If none has, the one that covers least. Its left edge and its top.
local function Spot(w, h)
    local left, bottom, right, top = edges[17] + MARGIN, edges[18] + MARGIN, edges[19] - MARGIN, edges[20] - MARGIN
    local l, b, r, t = edges[1], edges[2], edges[3], edges[4]
    for at = 5, 9, 4 do
        if edges[at + 2] > edges[at] then
            l, b, r, t = math.min(l, edges[at]), math.min(b, edges[at + 1]), math.max(r, edges[at + 2]), math.max(t, edges[at + 3])
        end
    end
    -- (flush with the side of the tooltip its item is on)
    local item = edges[15] > edges[13] and (edges[13] + edges[15]) / 2 or nil
    local flush = (item or (edges[1] + edges[3]) / 2) > (item and (edges[1] + edges[3]) or left + right) / 2
    local best, x, y
    for way = 1, 6 do
        local one = way % 2 == 1
        local newX, newY
        if way <= 4 then
            newX = one == flush and edges[3] - w or edges[1]
            newY = way <= 2 and b - GAP or t + GAP + h
        else
            newX = one == flush and l - GAP - w or r + GAP
            newY = t
        end
        newX = math.max(left, math.min(right - w, newX))
        newY = math.max(bottom + h, math.min(top, newY))
        local cost = 0
        for at = 1, 13, 4 do
            cost = cost + Shared(newX, newY - h, newX + w, newY, at) * (at == 13 and 8 or at == 1 and 2 or 1)
        end
        if not best or cost < best then
            best, x, y = cost, newX, newY
        end
        if cost == 0 then
            break
        end
    end
    return x, y
end

-- Puts the panel by the tooltip, again whenever something there has moved. False: the game keeps to itself where that is.
local function Stand(tooltip)
    local left, bottom, right, top = Utils.Call(Edges, tooltip)
    if not left then
        return false
    end
    Put(1, left, bottom, right, top)
    local one, two = Beside(tooltip)
    if IsUp(one) then
        Put(5, Utils.Call(Edges, one))
    else
        Put(5)
    end
    if IsUp(two) then
        Put(9, Utils.Call(Edges, two))
    else
        Put(9)
    end
    local owner = Utils.Call(tooltip.GetOwner, tooltip)
    if owner then
        left, bottom, right, top = Utils.Call(Edges, owner)
    else
        left = nil
    end
    if left and right - left <= SMALL and top - bottom <= SMALL then
        Put(13, left, bottom, right, top)
    else
        Put(13)
    end
    Put(17, Utils.Call(Edges, UIParent))
    edges[21], edges[22] = panel:GetWidth(), panel:GetHeight()
    local moved = false
    for index = 1, COUNT do
        if edges[index] ~= was[index] then
            moved, was[index] = true, edges[index]
        end
    end
    if moved then
        local scale = panel:GetEffectiveScale()
        local x, y = Spot(edges[21] * scale, edges[22] * scale)
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (x - edges[17]) / scale, (y - edges[18]) / scale)
    end
    return true
end

-- --- the places inside the tooltip ---------------------------------------------------------------

-- A block of ours at the tooltip's foot, and the tooltip grown by as much with its padding: that's how the game makes room for
-- things of its own there (GameTooltip_CalculatePadding). So it comes and goes at once, and in any tooltip: also in one that's
-- never made anew, a link's window or another addon's list. Lines, once in a tooltip, can't be taken out of it again.
local HEAD = { 0.85, 0.73, 0.47 }
local INSET, ABOVE = 10, 3 -- the tooltip's own edge; between its last line and the block
local NARROW = 80 -- no tooltip with our line in it is
local blocks = {}

local function Block(tooltip)
    local block = CreateFrame("Frame", nil, tooltip)
    block:SetSize(1, 1)
    block:SetPoint("BOTTOMLEFT", tooltip, "BOTTOMLEFT", INSET, INSET) -- (what has no place yet has no height either)
    block:SetFrameLevel((Utils.Call(tooltip.GetFrameLevel, tooltip) or 0) + 5) -- (over its back, and an addon's border)
    block.text = block:CreateFontString(nil, "ARTWORK")
    block.text:SetFontObject(GameTooltipText) -- (the game's, which tooltip addons dress as well)
    block.text:SetPoint("BOTTOMLEFT")
    block.text:SetJustifyH("LEFT")
    block.text:SetSpacing(2)
    block.text:SetTextColor(0.88, 0.88, 0.90)
    block:Hide()
    blocks[tooltip] = block
    return block
end

-- Its words, at this width: a line or more for each kind of place. How high they are.
local function Write(block, data, wide)
    local color, groups = Color(data, (Synergy.State(Utils.Call(ItemOf, block:GetParent()), data))), {}
    for index, group in ipairs(ItemTip.Places(data)) do
        groups[index] = select(2, Pour(block.text, group, color, wide, " ", Hex(HEAD) .. group.heading .. "|r"))
    end
    block.text:SetText(table.concat(groups, "\n"))
    return math.ceil(block.text:GetStringHeight() or 0) + ABOVE
end

-- What of a tooltip's padding is ours: all of it goes whenever the game clears it, as it does each time a tooltip shows itself.
local function Ours(block, bottom)
    return block.grown and math.abs(bottom - block.bottom) < 0.5 and block.grown or 0
end

-- (In a tooltip that hangs on a nameplate the game refuses whatever an addon asks of a frame of its own there: so nothing is
-- asked of the block but through Utils.Call.)
local function Shrink(tooltip)
    local block = blocks[tooltip]
    if not block then
        return
    end
    block.shows = nil -- (written anew the next time: you may be somewhere else then)
    if block.up then
        Utils.Call(block.Hide, block)
        local right, bottom, left, top = Utils.Call(tooltip.GetPadding, tooltip)
        if right and Ours(block, bottom) > 0 then
            Utils.Call(tooltip.SetPadding, tooltip, right, bottom - block.grown, left, top)
        end
        block.up, block.grown = false, nil
    end
end

-- The places into the tooltip: those of gear that answers to `data` (nil: none, and out with what's there).
local function Inside(tooltip, data)
    local right, bottom, left, top = Utils.Call(data and tooltip.GetPadding or nil, tooltip)
    local wide = right and Utils.Call(tooltip.GetWidth, tooltip)
    if not wide then
        Shrink(tooltip)
        return
    end
    wide = math.floor(wide - left - right - 2 * INSET)
    local block = blocks[tooltip] or Block(tooltip)
    if wide < NARROW then -- (just shown, and not measured yet: as it was, or in the next frame)
        if block.shows ~= data then
            Shrink(tooltip)
            return
        end
        wide = block.wide
    end
    if not block.up then
        Utils.Call(block.Show, block) -- (before it's written: the game measures only what shows)
        block.up = true
    end
    if block.shows ~= data or block.wide ~= wide then
        block.high = Write(block, data, wide)
        block.shows, block.wide = data, wide
    end
    local ours = Ours(block, bottom)
    local base = bottom - ours
    if math.abs(ours - block.high) >= 0.5 then
        -- (noted first: an addon that hears of the new size may show the tooltip again, and that leads back here)
        block.grown, block.bottom = block.high, base + block.high
        Utils.Call(tooltip.SetPadding, tooltip, right, block.bottom, left, top)
        local _, now = Utils.Call(tooltip.GetPadding, tooltip)
        if not now or math.abs(now - block.bottom) >= 0.5 then -- (it lets nobody do that)
            Utils.Call(block.Hide, block)
            block.up, block.shows, block.grown = false, nil, nil
            return
        end
        Utils.Call(block.SetPoint, block, "BOTTOMLEFT", tooltip, "BOTTOMLEFT", INSET, INSET + base)
    end
end

-- --- while a tooltip is open ---------------------------------------------------------------------

local SETTLE = 0.25 -- where the game makes a tooltip anew it does so every 0.2 s: what the key changes in it has come by then
local LINGER = 0.1 -- from one item to the next there may be a moment without a tooltip
local FADE = 0.12

local shows -- what the panel shows the places of; nil: it isn't up
local waited, gone = 0, 0
local paired, apart = false, 0 -- something stood beside the tooltip, and how long it has been away
local broken = false

-- No key: nothing of it is to be seen.
local function Away()
    if panel and panel:IsShown() then
        panel:Hide()
    end
    shows, waited, gone, paired, apart = nil, 0, 0, false, 0
    Shrink(GameTooltip)
    Shrink(ItemRefTooltip)
end

local function Updates(owner)
    return owner.UpdateTooltip ~= nil
end

-- With the key that compares, the game sets what you wear beside the item, and may move its tooltip for that: a moment after the
-- key went down, where it makes the tooltip anew by itself (bags, worn gear), and in a link's window with the pointer on it.
-- Whether that's still to come.
local function Comparing(tooltip)
    if waited >= SETTLE or not Utils.Yes(IsModifiedClick, "COMPAREITEMS") or IsUp((Beside(tooltip))) then
        return false
    elseif tooltip == ItemRefTooltip then
        return Utils.Yes(tooltip.IsMouseOver, tooltip)
    end
    return Utils.Yes(Updates, Utils.Call(tooltip.GetOwner, tooltip))
end

local function Panel(tooltip, data, elapsed)
    waited = waited + elapsed
    -- (with every new making of the tooltip the game takes what it compares away, and brings it back a moment later: meanwhile the
    -- panel stays where it is)
    local beside = IsUp((Beside(tooltip)))
    if shows and paired and not beside and apart < LINGER then
        apart = apart + elapsed
        return
    end
    paired, apart = beside, 0
    local fresh = shows == nil
    if fresh then
        if Comparing(tooltip) then
            return
        end
        if not panel then
            Build()
        end
        panel:SetAlpha(0)
        panel:Show() -- (before it's filled: the game measures a text right only where it shows)
        panel.scene:Run(30)
    end
    if shows ~= data then
        Fill(data, fresh)
        shows = data
    end
    if not Stand(tooltip) then
        Away()
    elseif panel:GetAlpha() < 1 then
        panel:SetAlpha(math.min(1, panel:GetAlpha() + elapsed / FADE))
    end
end

local function Step(_, elapsed)
    if How() == "off" or not Down() then
        Away()
        if How() == "off" or not (IsUp(GameTooltip) or IsUp(ItemRefTooltip)) then
            watcher:Hide() -- (until one of them shows itself: OnShow)
        end
        return
    end
    local item, link = Answer(GameTooltip), Answer(ItemRefTooltip)
    if How() == "tooltip" then
        Inside(GameTooltip, item)
        Inside(ItemRefTooltip, link)
    elseif item or link then
        gone = 0
        -- (what the pointer is on goes before the window a link opened)
        Panel(item and GameTooltip or ItemRefTooltip, item or link, elapsed)
    else
        gone = gone + elapsed
        if gone > LINGER then
            Away()
        end
    end
end
Utils.Loop(watcher, "item places", Step, function() -- (a mistake in it comes once, and that's the end of it)
    broken = true
    Away()
end)

-- A tooltip shows itself: from here on the key is watched. For another item, or made anew, its padding has just been cleared, so with
-- a key down the places go in again right here, before anybody sees it without them. Also whenever it's told to show while it does:
-- some addons do that before all lines are in, and only then is it as wide as it will be.
local function OnShow(tooltip)
    if broken or How() == "off" then
        return
    end
    watcher:Show()
    if How() == "tooltip" and Down() then
        Inside(tooltip, Answer(tooltip))
    end
end

-- It goes, maybe only to be made anew: the block goes with it, and keeps its words.
local function OnHide(tooltip)
    local block = blocks[tooltip]
    if block and block.up then
        Utils.Call(block.Hide, block)
        block.up, block.grown = false, nil
    end
end

-- The setting changed: what shows goes, and comes as it's wanted now.
function ItemTip.Apply()
    Away()
    if not broken then
        watcher:Show()
    end
end

-- (once everybody's lines are in: ours come last, next to the panel)
function ItemTip.Start()
    local kinds = Enum and Enum.TooltipDataType
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and kinds and kinds.Item then
        TooltipDataProcessor.AddTooltipPostCall(kinds.Item, Utils.Protect("item tooltip", OnItem))
        for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
            local shown = Utils.Protect("item places", OnShow)
            tooltip:HookScript("OnShow", shown)
            hooksecurefunc(tooltip, "Show", shown)
            tooltip:HookScript("OnHide", Utils.Protect("item places", OnHide))
        end
    end
end
