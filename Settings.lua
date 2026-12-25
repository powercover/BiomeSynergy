local _, BS = ...

-- The settings: one page inside the game's Options, AddOns, with links on the left that glide to its
-- sections. It's made the first time it's opened; at login the game only gets its empty frame.
BS.Settings = {}

local Utils = BS.Utils
local L = BS.L
local Pixel = Utils.Pixel

local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"
local FRAME_W, FRAME_H = 720, 460
local LEFT_W = 188
local PAD = 22
local TEXT_W = FRAME_W - LEFT_W - PAD * 2 - 16
local BUTTON_H = 24

-- Where to find the addon online, listed in About. One without an address yet shows "Coming soon".
BS.Settings.LINKS = {
    { name = "CurseForge", url = "https://www.curseforge.com/wow/addons/biome-synergy" },
    { name = "Wago", url = "https://addons.wago.io/addons/biome-synergy" },
}

local panel, scroll, child, category, editText
local links, sections, widgets, layout = {}, {}, {}, {}
local glide = { from = 0, to = 0, t = 0 }
local moving = {} -- live pictures on the page: { frame, scene, rate }
local contentReady, building = false, false

local function DB()
    return BiomeSynergyDB
end

-- --- accents -------------------------------------------------------------------------------------

local accents = {}

local function Accent(texture, alpha)
    accents[#accents + 1] = { texture = texture, alpha = alpha or 1 }
    return texture
end

local function PaintAccent()
    local color = Utils.AccentColor()
    for _, item in ipairs(accents) do
        item.texture:SetVertexColor(color[1], color[2], color[3], item.alpha)
    end
end

-- --- the links and the scroll --------------------------------------------------------------------

local function SelectLink(id)
    for index, link in ipairs(links) do
        link.selected = index == id
        local tone = link.selected and 0.96 or 0.46
        link.label:SetTextColor(tone, tone, link.selected and tone or 0.48)
        link.bar:SetShown(link.selected)
    end
end

-- A live picture moves only while it's in view.
local function MoveInView()
    local top, bottom = scroll:GetTop(), scroll:GetBottom()
    for _, item in ipairs(moving) do
        local itemTop, itemBottom = item.frame:GetTop(), item.frame:GetBottom()
        local seen = panel:IsVisible() and top and itemTop and itemBottom < top and itemTop > bottom and true or false
        if seen ~= item.on then
            item.on = seen
            if seen then
                item.scene:Run(item.rate)
            else
                item.scene:Halt()
            end
        end
    end
end

-- The scroll bar on the right: a thin rail, a thumb as tall as the part in view, where it is. Drag it, or click
-- the rail to go there. Only when the page is taller than the window.
local rail, thumb
local THUMB_MIN = 28

local function PaintBar()
    if not rail then
        return
    end
    local range, view = scroll:GetVerticalScrollRange() or 0, scroll:GetHeight() or 0
    local tall = rail:GetHeight() or 0
    if range <= 1 or view <= 0 or tall <= 0 then
        rail:Hide()
        return
    end
    rail:Show()
    local size = math.max(THUMB_MIN, tall * view / (view + range))
    thumb:SetHeight(size)
    thumb:SetPoint("TOP", rail, "TOP", 0, -(tall - size) * math.min(1, scroll:GetVerticalScroll() / range))
end

local function PaintThumb()
    if thumb.held or thumb:IsMouseOver() then
        local color = Utils.AccentColor()
        thumb.fill:SetVertexColor(color[1], color[2], color[3], 0.9)
    else
        thumb.fill:SetVertexColor(1, 1, 1, 0.30)
    end
end

local function Follow()
    MoveInView()
    PaintBar()
    local offset = scroll:GetVerticalScroll()
    for index = #sections, 1, -1 do
        if offset + 28 >= sections[index] or index == 1 then
            SelectLink(index)
            return
        end
    end
end

local function GlideStep(self, elapsed)
    glide.t = glide.t + elapsed
    local k = math.min(1, glide.t / 0.24)
    if k >= 1 then
        self:SetScript("OnUpdate", nil)
    end
    k = k * k * (3 - 2 * k)
    self:SetVerticalScroll(glide.from + (glide.to - glide.from) * k)
    Follow()
end

local function ScrollTo(id)
    if contentReady and sections[id] then
        SelectLink(id)
        glide.from, glide.t = scroll:GetVerticalScroll(), 0
        glide.to = math.max(0, math.min(sections[id], scroll:GetVerticalScrollRange()))
        Utils.Loop(scroll, "settings", GlideStep)
    end
end

-- `bottom`: at the foot of the menu.
local function MakeLink(parent, text, bottom)
    local id = #links + 1
    local link = CreateFrame("Button", nil, parent)
    link:SetSize(LEFT_W - 28, 28)
    link.bottom = bottom
    if bottom then
        link:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 18, 16)
    end
    link.bar = Accent(Pixel(link, "ARTWORK", 1, 1, 1, 1))
    link.bar:SetSize(2, 14)
    link.bar:SetPoint("LEFT", link, "LEFT", 0, 0)
    link.label = Utils.FontString(link, "OVERLAY", "Highlight")
    link.label:SetPoint("LEFT", link, "LEFT", 12, 0)
    link.label:SetJustifyH("LEFT")
    link.text = text
    link:SetScript("OnClick", function()
        ScrollTo(id)
    end)
    link:SetScript("OnEnter", function()
        link.label:SetTextColor(0.96, 0.96, 0.96)
    end)
    link:SetScript("OnLeave", function()
        if not link.selected then
            link.label:SetTextColor(0.46, 0.46, 0.48)
        end
    end)
    links[id] = link
end

-- --- what a page is made of ----------------------------------------------------------------------

-- Pointing at an option shows a sketch of where it applies (SettingsPreview.lua).
local function Sketch(frame, key, title)
    if key and BS.SettingsPreview then
        BS.SettingsPreview.Attach(frame, key, title)
    end
end

-- `item.branch`: how many steps in the option hangs under another; a thin line runs down from that one to it,
-- with a short arm to a box (`item.arm`), so a group reads as one.
local function Lay(item)
    if item.branch and item.branch > 0 then
        item.guide = Pixel(child, "ARTWORK", 1, 1, 1, 0.10)
        item.guide:SetWidth(1)
        if item.arm then
            item.armLine = Pixel(child, "ARTWORK", 1, 1, 1, 0.10)
            item.armLine:SetSize(10, 1)
        end
    end
    layout[#layout + 1] = item
    if item.widget and item.widget.Refresh then
        widgets[#widgets + 1] = item.widget
    end
    BS.Queue.Rest()
    return item.widget
end

local function Gap(size)
    Lay({ gap = size or 18 })
end

local function Header(text)
    if #sections > 0 then
        Gap(18)
    end
    sections[#sections + 1] = 0
    local header = Utils.FontString(child, "OVERLAY", "NormalLarge")
    header:SetJustifyH("LEFT")
    header:SetText(text)
    header:SetTextColor(0.96, 0.96, 0.96)
    local rule = Accent(Pixel(child, "ARTWORK", 1, 1, 1, 0.9), 0.9)
    rule:SetSize(36, 2)
    rule:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
    Lay({ widget = header, x = PAD, height = 36, section = #sections })
end

-- `indent`: a small heading inside a group (a slider's name under its checkbox).
local function Subheader(text, indent)
    if not layout[#layout].section and not indent then
        Gap(8)
    end
    local label = Utils.FontString(child, "OVERLAY", "NormalSmall")
    label:SetJustifyH("LEFT")
    label:SetText(Utils.Upper(text))
    label:SetTextColor(0.62, 0.62, 0.66)
    Lay({ widget = label, x = PAD + 28 * (indent or 0), height = 22, branch = indent })
end

-- Help text: `depth` steps in (1, under a checkbox's label; 0, at the section's edge).
-- (`font`: another than usual. A text has its font before its words: set the other way round, the game can leave Cyrillic in
-- a font without its letters, as boxes.)
local function Note(text, depth, font)
    local note = Utils.FontString(child, "OVERLAY", font or "Disable")
    note:SetJustifyH("LEFT")
    note:SetJustifyV("TOP")
    note:SetWordWrap(true)
    note:SetText(text)
    note:SetTextColor(0.58, 0.58, 0.6)
    return Lay({ widget = note, x = PAD + 28 * (depth or 1), note = true, branch = (depth or 1) - 1 })
end

local function Enabled(row, options)
    local on = not options.requires or options.requires()
    row:SetAlpha(on and 1 or 0.4)
    return on
end

-- options: indent (steps in), requires (a check that turns it on), apply (what to do after).
local function Checkbox(key, label, options)
    options = options or {}
    local row = CreateFrame("Button", nil, child)
    row:SetSize(TEXT_W, 22)
    local box = Pixel(row, "BACKGROUND", 0.16, 0.16, 0.17, 1)
    box:SetSize(18, 18)
    box:SetPoint("LEFT", row, "LEFT", 0, 0)
    Utils.Border(row, 0.22, 0.22, 0.24, 1, box)
    local fill = Accent(Pixel(row, "ARTWORK", 1, 1, 1, 1))
    fill:SetSize(10, 10)
    fill:SetPoint("CENTER", box, "CENTER", 0, 0)
    local text = Utils.FontString(row, "OVERLAY", "Highlight")
    text:SetPoint("LEFT", box, "RIGHT", 10, 0)
    text:SetJustifyH("LEFT")
    text:SetText(label)
    text:SetTextColor(0.92, 0.92, 0.92)
    function row:Refresh()
        fill:SetShown(DB()[key] == true)
        self:EnableMouse(Enabled(self, options))
    end
    row:SetScript("OnClick", Utils.Protect("settings", function()
        DB()[key] = DB()[key] ~= true
        if options.apply then
            options.apply()
        end
        BS.Settings.Refresh()
    end))
    row:SetScript("OnEnter", function()
        text:SetTextColor(1, 1, 1)
    end)
    row:SetScript("OnLeave", function()
        text:SetTextColor(0.92, 0.92, 0.92)
    end)
    Sketch(row, options.sketch or key, label)
    local item = { widget = row, x = PAD + 28 * (options.indent or 0), height = 26, stretch = true, branch = options.indent, arm = true }
    -- (a long label takes two lines, and the row grows with it)
    function item.resize(offset)
        text:SetWidth(row:GetWidth() - 32)
        local height = math.max(22 + offset, math.ceil(text:GetStringHeight() or 0) + 4)
        row:SetHeight(height)
        item.height = height + 4 - offset
    end
    return Lay(item)
end

-- For what can't be undone: the first click asks, a second within a few seconds does it.
local function ConfirmClicks(button, text, question, action)
    local armed, turn = false, 0
    local function Disarm()
        armed = false
        button:SetText(text)
        button:GetFontString():SetTextColor(1, 1, 1)
    end
    button:SetScript("OnClick", function()
        if armed then
            Disarm()
            Utils.Protect("settings", action)()
            return
        end
        armed, turn = true, turn + 1
        local mine = turn
        button:SetText(question)
        button:GetFontString():SetTextColor(1, 0.38, 0.32)
        C_Timer.After(4, function()
            if armed and turn == mine then
                Disarm()
            end
        end)
    end)
    button:SetScript("OnHide", Disarm)
end

-- The most a button says: one that asks again has two texts.
local function Widest(button)
    local label, question = button:GetFontString(), button.spec.confirm
    local wide = label:GetUnboundedStringWidth() or 0
    if question then
        local says = label:GetText()
        label:SetText(question)
        wide = math.max(wide, label:GetUnboundedStringWidth() or 0)
        label:SetText(says)
    end
    return wide
end

-- A row of flat buttons, { text, onClick, confirm, picked }; they wrap to more lines when they must.
-- `picked`: a check that marks the button as the chosen one.
local function Buttons(specs, options)
    options = options or {}
    local row = CreateFrame("Frame", nil, child)
    row.buttons = {}
    for index, spec in ipairs(specs) do
        local button = Utils.CreateFlatButton(row, 60, BUTTON_H)
        button:SetText(spec.text)
        if spec.confirm then
            ConfirmClicks(button, spec.text, spec.confirm, spec.onClick)
        else
            button:SetScript("OnClick", Utils.Protect("settings", function()
                spec.onClick(button)
                BS.Settings.Refresh()
            end))
        end
        button.mark = Accent(Pixel(button, "ARTWORK", 1, 1, 1, 1))
        button.mark:SetHeight(2)
        button.mark:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 1, 1)
        button.mark:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        button.mark:Hide()
        button.spec = spec
        Sketch(button, spec.sketch or options.sketch, options.title or spec.text)
        row.buttons[index] = button
    end
    function row:Refresh()
        local on = Enabled(self, options)
        for _, button in ipairs(self.buttons) do
            button:EnableMouse(on)
            local picked = button.spec.picked and button.spec.picked()
            button.mark:SetShown(picked and true or false)
            if button.spec.picked then
                local tone = picked and 1 or 0.66
                button:GetFontString():SetTextColor(tone, tone, tone)
            end
        end
    end
    local item = { widget = row, x = PAD + 28 * (options.indent or 0), height = BUTTON_H + 10, stretch = true,
        branch = options.indent }
    function item.resize(offset)
        local height, room = BUTTON_H + offset, row:GetWidth()
        local x, y = 0, 0
        for _, button in ipairs(row.buttons) do
            local width = math.max(options.width or 64, math.ceil(Widest(button) + 24))
            if x > 0 and x + width > room then
                x, y = 0, y + height + 6
            end
            button:SetSize(width, height)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", row, "TOPLEFT", x, -y)
            x = x + width + 6
        end
        row:SetHeight(y + height)
        item.height = y + BUTTON_H + 10
    end
    return Lay(item)
end

-- One saved value out of a few: { value, text } each.
local function Choice(key, values, options)
    local specs = {}
    for index, value in ipairs(values) do
        specs[index] = { text = value[2], sketch = value[3], picked = function()
            return DB()[key] == value[1]
        end, onClick = function()
            DB()[key] = value[1]
            if options and options.apply then
                options.apply()
            end
        end }
    end
    return Buttons(specs, options)
end

-- A slider. spec: key, min, max, step, rest (the default, marked on it), format, apply. What's saved
-- is the slider's number times `unit`.
local SLIDER_W, THUMB_W = 220, 10

local function Slider(spec)
    local row = CreateFrame("Frame", nil, child)
    row:SetSize(TEXT_W, 28)
    local slider = CreateFrame("Slider", nil, row)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(SLIDER_W, 20)
    slider:SetPoint("LEFT", row, "LEFT", 0, 0)
    slider:SetMinMaxValues(spec.min, spec.max)
    slider:SetValueStep(spec.step or 1)
    slider:SetObeyStepOnDrag(true)
    slider:EnableMouse(true)
    slider:EnableMouseWheel(false) -- the wheel scrolls the page, over a slider too
    local function X(value)
        return THUMB_W / 2 + (value - spec.min) / (spec.max - spec.min) * (SLIDER_W - THUMB_W)
    end
    local track = Pixel(slider, "BACKGROUND", 0.26, 0.26, 0.28, 1)
    track:SetHeight(4)
    track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
    local tick = Pixel(slider, "BORDER", 0.42, 0.42, 0.46, 1)
    tick:SetSize(1, 12)
    tick:SetPoint("CENTER", slider, "LEFT", X(spec.rest), 0)
    local fill = Accent(Pixel(slider, "ARTWORK", 1, 1, 1, 1))
    fill:SetHeight(4)
    local thumb = Accent(slider:CreateTexture(nil, "OVERLAY"))
    thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
    thumb:SetSize(THUMB_W, 18)
    slider:SetThumbTexture(thumb)
    local value = Utils.FontString(row, "OVERLAY", "Highlight")
    value:SetPoint("LEFT", slider, "RIGHT", 14, 0)
    local unit, quiet = spec.unit or 1, false
    local function Saved()
        return math.floor((DB()[spec.key] or spec.rest * unit) / unit + 0.5)
    end
    local function Paint(current)
        local from, to = X(spec.rest), X(current)
        fill:ClearAllPoints()
        fill:SetPoint("LEFT", slider, "LEFT", math.min(from, to), 0)
        fill:SetWidth(math.max(1, math.abs(to - from)))
        fill:SetShown(current ~= spec.rest)
        value:SetText(spec.format(current))
    end
    slider:SetScript("OnValueChanged", Utils.Protect("settings", function(_, raw)
        local current = math.floor(raw + 0.5)
        Paint(current)
        if not quiet and current ~= Saved() then
            DB()[spec.key] = current * unit
            spec.apply()
        end
    end))
    function row:Refresh()
        quiet = true
        slider:SetValue(Saved())
        quiet = false
        Paint(Saved())
        slider:EnableMouse(Enabled(self, spec))
    end
    Sketch(slider, spec.sketch or spec.key, spec.title)
    return Lay({ widget = row, x = PAD + 4 + 28 * (spec.indent or 0), height = 30, stretch = true, branch = spec.indent })
end

local function ColorRow()
    local row = CreateFrame("Frame", nil, child)
    row:SetSize(TEXT_W, 22)
    local label = Utils.FontString(row, "OVERLAY", "Highlight")
    label:SetPoint("LEFT", row, "LEFT", 28, 0)
    label:SetText(L["Custom"])
    label:SetTextColor(0.92, 0.92, 0.92)
    local swatch = CreateFrame("Button", nil, row)
    swatch:SetSize(168, 18)
    swatch:SetPoint("LEFT", label, "RIGHT", 16, 0)
    local color = Pixel(swatch, "ARTWORK", 1, 1, 1, 1)
    color:SetAllPoints()
    Utils.Border(swatch, 0.22, 0.22, 0.24, 1)
    local Get = Utils.PickedColor
    local function Set(r, g, b)
        DB().accentColor = { r = r, g = g, b = b }
        color:SetVertexColor(r, g, b)
        PaintAccent()
    end
    swatch:SetScript("OnClick", Utils.Protect("settings", function()
        if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then
            return
        end
        local r, g, b = Get()
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b, hasOpacity = false,
            swatchFunc = function()
                Set(ColorPickerFrame:GetColorRGB())
            end,
            cancelFunc = function()
                Set(r, g, b)
            end,
        })
    end))
    function row:Refresh()
        color:SetVertexColor(Get())
        swatch:EnableMouse(Enabled(self, { requires = function()
            return not DB().placeAccent
        end }))
    end
    Sketch(swatch, "accent", L["Custom"])
    return Lay({ widget = row, x = PAD + 28, height = 28, stretch = true, branch = 1 })
end

-- --- the live picture ----------------------------------------------------------------------------

local TRY = {
    { "Forest", { forest = true } },
    { "Mountains", { mountain = true } },
    { "Snowy mountains", { mountain = true, snow = true } },
    { "Desert", { desert = true } },
    { "Marsh", { marsh = true } },
    { "Wasteland", { waste = true } },
    { "Haunted", { haunted = true } },
    { "Cave", { cave = true } },
    { "Volcano", { volcanic = true, mountain = true } },
    { "City", { city = true } },
}
local trying = { biomes = {}, night = false, water = 0, glow = 0 }
local preview

local function Try(instant)
    if preview then
        preview:SetLook(trying.biomes, trying.night, trying.water, instant, trying.glow)
    end
end

local PREVIEW_H = 92

local function Preview()
    local row = CreateFrame("Frame", nil, child)
    row:SetSize(TEXT_W, PREVIEW_H)
    preview = BS.Scene.New(row, { width = TEXT_W / PREVIEW_H * 120, height = 120, mask = "Pane", density = 0.6, spread = 0.74 })
    preview.canvas:SetScale(PREVIEW_H / 120)
    preview.canvas:SetPoint("TOPLEFT")
    Lay({ widget = row, x = PAD, height = PREVIEW_H + 10, stretch = true, resize = function()
        preview:Resize(row:GetWidth() / PREVIEW_H * 120)
    end })
    moving[#moving + 1] = { frame = row, scene = preview, rate = 60 }
    local specs = {}
    for index, item in ipairs(TRY) do
        specs[index] = { text = L[item[1]], onClick = function()
            trying.biomes = item[2]
            Try()
        end, picked = function()
            return trying.biomes == item[2]
        end }
    end
    specs[#specs + 1] = { text = L["Night"], onClick = function()
        -- (two steps: the evening's light, then night)
        if trying.night then
            trying.night, trying.glow = false, 0
        elseif trying.glow == 1 then
            trying.night = true
        else
            trying.glow = 1
        end
        Try()
    end, picked = function()
        return trying.night or trying.glow == 1
    end }
    specs[#specs + 1] = { text = L["Water"], onClick = function()
        trying.water = (trying.water + 1) % 3
        Try()
    end, picked = function()
        return trying.water > 0
    end }
    Buttons(specs)
    Note(L["Click a place to see how the picture travels there."] .. " "
        .. L["Night has two steps: the evening's light, then the dark. Water too: swimming, then under water."], 0)
end

-- The emblem: the minimap's little window, going from place to place.
local function AboutCard()
    local card = CreateFrame("Frame", nil, child)
    card:SetHeight(64)
    local scene = BS.Scene.New(card, { width = 40, height = 40, mask = "Round", parts = "mini", density = 0.22, grain = 0.42, sweep = 1.4,
        small = true })
    scene.canvas:SetScale(1.4)
    scene.canvas:SetPoint("LEFT", card, "LEFT", 0, 0)
    local front = CreateFrame("Frame", nil, card)
    front:SetFrameLevel(card:GetFrameLevel() + 4)
    front:SetSize(56, 56)
    front:SetPoint("LEFT", card, "LEFT", 0, 0)
    local ring = front:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(MEDIA .. "Small\\Ring", "CLAMP", "CLAMP", "TRILINEAR")
    ring:SetAllPoints()
    local name = Utils.FontString(card, "OVERLAY", "NormalLarge")
    name:SetPoint("TOPLEFT", front, "TOPRIGHT", 14, -11)
    name:SetText("Biome Synergy")
    name:SetTextColor(0.85, 0.65, 0.2)
    local meta = Utils.FontString(card, "OVERLAY", "HighlightSmall")
    meta:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -6)
    meta:SetText(string.format(L["Version %s  •  by %s"], BS.VERSION, BS.AUTHOR))
    meta:SetTextColor(0.62, 0.62, 0.66)
    -- the version opens What's new (News.lua), as /biome news does
    local version = CreateFrame("Button", nil, card)
    version:SetAllPoints(meta)
    version:SetScript("OnClick", Utils.Protect("settings", BS.News.Show))
    version:SetScript("OnEnter", function(self)
        meta:SetTextColor(0.96, 0.96, 0.96)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["What's new"], 1, 1, 1)
        GameTooltip:Show()
    end)
    version:SetScript("OnLeave", function()
        meta:SetTextColor(0.62, 0.62, 0.66)
        GameTooltip:Hide()
    end)
    panel.version = version
    local item = { frame = card, scene = scene, rate = 30 }
    moving[#moving + 1] = item
    local turn = 2
    scene:SetLook(TRY[turn][2], false, 0, true)
    local ticker
    local function Travel()
        ticker = ticker or C_Timer.NewTicker(5, Utils.Protect("settings", function()
            if item.on then
                turn = turn % #TRY + 1
                scene:SetLook(TRY[turn][2], turn % 4 == 0, 0)
            end
        end))
    end
    panel:HookScript("OnShow", Travel)
    if panel:IsVisible() then
        Travel() -- (the page is made as it's first opened)
    end
    BS.SettingsPreview.SetPage(panel)
    panel:HookScript("OnHide", BS.SettingsPreview.Hide)
    panel:HookScript("OnHide", function()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
    end)
    Lay({ widget = card, x = PAD, height = 76, stretch = true })
end

-- The addresses have letters of their own: a box can't shrink its text, so these are as big as the text size says, or as
-- the longest address needs to be seen whole.
local letters, ruler

local function FitLetters(room)
    local source = Utils.Font("HighlightSmall")
    source = source.GetFontObjectForAlphabet and source:GetFontObjectForAlphabet("roman") or source
    local file, height, flags = source:GetFont()
    for size = math.max(6, math.floor((height or 0) + 0.5)), 6, -1 do
        letters:SetFont(file, size, flags or "")
        if (ruler:GetUnboundedStringWidth() or 0) <= room then
            return
        end
    end
end

-- The game can't open a browser: the address sits in a box to copy it from.
local function LinkRow(link)
    local row = CreateFrame("Frame", nil, child)
    row:SetHeight(BUTTON_H)
    local name = Utils.FontString(row, "OVERLAY", "Highlight")
    name:SetPoint("LEFT", row, "LEFT", 0, 0)
    name:SetText(link.name)
    name:SetTextColor(0.92, 0.92, 0.92)
    link.label = name
    local item = { widget = row, x = PAD, height = BUTTON_H + 6, stretch = true }
    if link.url then
        local box = CreateFrame("EditBox", nil, row)
        box:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        box:SetHeight(BUTTON_H)
        if not letters then
            letters = CreateFont("BiomeSynergyFontAddress")
            letters:CopyFontObject(GameFontHighlightSmall)
            ruler = Utils.FontString(row, "OVERLAY", "HighlightSmall")
            ruler:SetFontObject(letters)
            ruler:Hide()
        end
        if #link.url > #(ruler:GetText() or "") then
            ruler:SetText(link.url)
        end
        box:SetFontObject(letters)
        box:SetAutoFocus(false)
        box:SetTextInsets(8, 8, 0, 0)
        box:SetText(link.url)
        box:SetCursorPosition(0)
        Pixel(box, "BACKGROUND", 0.12, 0.12, 0.135, 1):SetAllPoints()
        Utils.Border(box, 0.22, 0.22, 0.24, 1)
        box:SetScript("OnEditFocusGained", function(self)
            self:HighlightText()
        end)
        box:SetScript("OnTextChanged", function(self, typed)
            if typed then
                self:SetText(link.url)
                self:HighlightText()
            end
        end)
        box:SetScript("OnEscapePressed", box.ClearFocus)
        box:SetScript("OnEnterPressed", box.ClearFocus)
        function item.resize()
            -- (the boxes stand under each other, right after the longest name)
            local at = 0
            for _, other in ipairs(BS.Settings.LINKS) do
                at = math.max(at, other.label and other.label:GetUnboundedStringWidth() or 0)
            end
            at = math.ceil(at) + 16
            box:SetPoint("LEFT", row, "LEFT", at, 0)
            FitLetters(row:GetWidth() - at - 16 - 4)
            box:SetCursorPosition(0)
        end
    else
        local soon = Utils.FontString(row, "OVERLAY", "HighlightSmall")
        soon:SetPoint("LEFT", row, "LEFT", 110, 0)
        soon:SetText(L["Coming soon"])
        soon:SetTextColor(0.5, 0.5, 0.53)
    end
    Lay(item)
end

-- --- the page ------------------------------------------------------------------------------------

local function CardOn()
    return DB().card == true
end

local function ButtonOn()
    return DB().showMinimap == true
end

local MODES = { { "gear", "With matching gear" }, { "always", "Always" }, { "never", "Never" } }

local function Modes(key, title)
    local values = {}
    for index, mode in ipairs(MODES) do
        values[index] = { mode[1], L[mode[2]] }
    end
    return Choice(key, values, { requires = CardOn, sketch = key, title = title })
end

local function CinemaOn()
    return DB().cardBars == true and CardOn()
end

local function BarsOn()
    return CinemaOn() or DB().flights == true
end

local function BuildCard()
    Header(L["Zone card"])
    Preview()
    Gap(4)
    Checkbox("card", L["Show the card in a new place"], { apply = BS.ApplySettings })
    Note(L["The place's name over a living picture of it, with the gear that wakes there."])
    Checkbox("replaceText", L["In place of the game's zone text"], { indent = 1, requires = CardOn, apply = BS.ApplySettings })
    Note(L["Off: the game's own text shows too. Small places inside a zone keep the game's text either way."], 2)
    Checkbox("territory", L["Whose land it is, above the name"], { indent = 1, requires = CardOn })
    Checkbox("subzones", L["Also for parts of a zone with a biome of their own"], { indent = 1, requires = CardOn })
    Checkbox("atLogin", L["Also when you log in or reload"], { indent = 1, requires = CardOn })
    Checkbox("fights", L["Also in combat"], { indent = 1, requires = CardOn })
    Note(L["Outdoors only: never in a fight in a dungeon, a raid, a battleground or an arena."], 2)
    Subheader(L["Time on screen"], 1)
    Slider({ key = "cardTime", min = 4, max = 14, rest = 7, indent = 1, requires = CardOn, title = L["Time on screen"],
        format = function(value)
            return string.format(L["%d seconds"], value)
        end, apply = function() end })
    Gap(6)
    Buttons({
        { text = L["Show it now"], onClick = function()
            BS.Settings.Hide()
            BS.ShowPlace()
        end },
    }, { sketch = "card" })
    Note(L["Its look, the cinema's bars and the interface fading: Appearance. To move it: Edit mode, on the left."], 0)
end

local function BuildSynergy()
    Header(L["Synergy"])
    Subheader(L["On the card"])
    Checkbox("lines", L["A line of story when gear wakes"], { requires = CardOn })
    Note(string.format(L["Such as \"%s\"."], L["The frost wakes your gear"]))
    Checkbox("showAsleep", L["Also show gear that goes to rest"], { requires = CardOn })
    Note(L["What was awake in the last place and isn't in this one, in gray."])
    Checkbox("bags", L["Also gear in your bags"], { apply = BS.BagsSoon }) -- (the button's popup and the map show it too)
    Note(L["Gear you carry that would wake where you are, marked \"in your bags\"."])
    Subheader(L["More cards"])
    Checkbox("onEquip", L["Show the card when you put on gear that is awake here"], { requires = CardOn })
    Checkbox("auras", L["Show buffs and debuffs the place gives you"], { requires = CardOn })
    Note(L["New ones that come as the place changes and that nobody cast. Not in combat: the game hides them then."])
    Subheader(L["Where an item wakes"])
    Choice("itemPlaces", { { "panel", L["Own panel"], "tipPanel" }, { "tooltip", L["Inside the tooltip"], "tipInside" },
        { "off", L["Off"], "tipOff" } }, { apply = BS.ItemTip.Apply })
    Note(L["Its tooltip says whether it's awake here. Hold Shift, Ctrl or Alt on it for every place that wakes it."], 0)
end

local THINGS = {
    forest = "Forest", mountain = "Mountains", snow = "Snow", desert = "Desert", waste = "Wasteland", marsh = "Marsh",
    haunted = "Haunted", cave = "Cave", volcanic = "Volcano", city = "City", night = "Nightfall", day = "Daybreak",
    water = "Into the water", land = "Back on land", gear = "Gear wakes",
}

local function SoundOn()
    return DB().sound == true
end

-- One thing's sound: what it's for, the sound it has (a click opens the list), and a button to hear it.
local function SoundRow(thing)
    local row = CreateFrame("Frame", nil, child)
    row:SetSize(TEXT_W, BUTTON_H)
    local label = Utils.FontString(row, "OVERLAY", "Highlight")
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    label:SetTextColor(0.92, 0.92, 0.92)
    local pick = Utils.CreateFlatButton(row, 190, BUTTON_H)
    pick:SetPoint("LEFT", row, "LEFT", 130, 0)
    -- play: an icon that lights in the accent color while the sound plays
    local hear = Utils.CreateFlatButton(row, BUTTON_H, BUTTON_H)
    hear:SetPoint("LEFT", pick, "RIGHT", 6, 0)
    local icon = hear:CreateTexture(nil, "OVERLAY")
    icon:SetTexture(MEDIA .. "Play", "CLAMP", "CLAMP", "TRILINEAR")
    icon:SetPoint("CENTER")
    icon:SetSize(16, 16)
    icon:SetVertexColor(0.86, 0.86, 0.88)
    local playing = 0
    hear:SetScript("OnClick", Utils.Protect("settings", function()
        BS.Sound.Try(BS.Sound.Of(thing))
        playing = playing + 1
        local mine = playing
        local color = Utils.AccentColor()
        icon:SetVertexColor(color[1], color[2], color[3])
        C_Timer.After(1.6, function()
            if playing == mine then
                icon:SetVertexColor(0.86, 0.86, 0.88)
            end
        end)
    end))

    pick:SetScript("OnClick", Utils.Protect("settings", function()
        if not (MenuUtil and MenuUtil.CreateContextMenu) then
            return
        end
        MenuUtil.CreateContextMenu(pick, function(_, root)
            local function Add(file)
                root:CreateRadio(BS.Sound.Name(file), function()
                    return BS.Sound.Of(thing) == file
                end, function()
                    BS.Sound.Choose(thing, file)
                    BS.Sound.Try(file)
                    row:Refresh()
                end)
            end
            Add("none")
            for _, item in ipairs(BS.Sound.LIST) do
                Add(item[1])
            end
        end)
    end))
    function row:Refresh()
        local on, file = Enabled(self, { requires = SoundOn }), BS.Sound.Of(thing)
        Utils.Fit(pick:GetFontString(), BS.Sound.Name(file), 190 - 16)
        pick:EnableMouse(on)
        hear:EnableMouse(on and file ~= "none")
        hear:SetAlpha(file ~= "none" and 1 or 0.4)
    end
    local item = { widget = row, x = PAD + 28, height = BUTTON_H + 5, stretch = true, branch = 1 }
    function item.resize(offset)
        row:SetHeight(BUTTON_H + offset)
        pick:SetHeight(BUTTON_H + offset)
        hear:SetSize(BUTTON_H + offset, BUTTON_H + offset)
        Utils.Fit(label, L[THINGS[thing]], 130 - 8)
        Utils.Fit(pick:GetFontString(), BS.Sound.Name(BS.Sound.Of(thing)), 190 - 16)
    end
    return Lay(item)
end

local function BuildSounds()
    Header(L["Sounds"])
    Checkbox("sound", L["Play sounds with the card"], { apply = BS.Sound.Stop })
    Note(L["Each kind of place has its own. Click a sound to choose another, or none; the arrow plays it."])
    Subheader(L["Places"], 1)
    for index, thing in ipairs(BS.Sound.THINGS) do
        if thing[1] == "night" then
            Subheader(L["Day, night and water"], 1)
        elseif index == #BS.Sound.THINGS then
            Subheader(L["Your gear"], 1)
        end
        SoundRow(thing[1])
    end
    Gap(4)
    Buttons({ { text = L["Every sound back to its own"], onClick = function()
        wipe(DB().sounds)
    end } }, { requires = SoundOn, indent = 1 })
    Subheader(L["Loudness"], 1)
    local channels = {}
    for index, channel in ipairs(BS.Sound.CHANNELS) do
        channels[index] = { channel[1], L[channel[2]] }
    end
    Choice("soundChannel", channels, { requires = SoundOn, indent = 1, sketch = "sound", title = L["Loudness"] })
    Note(L["Which of the game's own volume sliders these sounds follow."], 2)
end

local function BuildConditions()
    Header(L["Day, night and water"])
    Subheader(L["Nightfall and daybreak"])
    Modes("time", L["Nightfall and daybreak"])
    Subheader(L["Swimming"])
    Modes("water", L["Swimming"])
    Note(L["With matching gear: only when something you wear works at that time, or in water."], 0)
end

local function BuildMaps()
    Header(L["Maps"])
    Subheader(L["World map"])
    Checkbox("mapText", L["Biomes under the zone's name"], { apply = BS.MapText.Apply })
    Note(L["Point at a zone on the map. Works with the game's map and with map addons that keep its label."])
    Checkbox("mapGear", L["The gear of yours that would wake there"], { indent = 1, requires = function()
        return DB().mapText == true
    end, apply = BS.MapText.Apply })
    Subheader(L["Minimap"])
    Checkbox("miniText", L["Biomes under the place's name"], { apply = BS.MiniText.Refresh })
    Note(L["Wherever your minimap shows the name: the game's own, or a minimap addon's. Move it in Edit mode."])
    Checkbox("showMinimap", L["A button on the minimap"], { apply = BS.ApplySettings })
    Note(L["Left-click: this place again. Right-click: these settings."])
    Checkbox("minimapPopup", L["Everything about the place on hover"], { indent = 1, requires = ButtonOn })
    Checkbox("lockMinimap", L["Lock position"], { indent = 1, requires = ButtonOn })
    Checkbox("fadeMinimap", L["Fade until hovered"], { indent = 1, requires = ButtonOn, apply = BS.ApplySettings })
    Subheader(L["Moving picture"], 1)
    Choice("minimapMotion", { { "always", L["Always"] }, { "hover", L["While hovered"] }, { "never", L["Never"] } },
        { indent = 1, requires = ButtonOn, apply = BS.ApplySettings, sketch = "minimapMotion", title = L["Moving picture"] })
    Buttons({ { text = L["Reset position"], onClick = BS.Minimap.ResetPosition } },
        { indent = 1, requires = ButtonOn, sketch = "showMinimap" })
end

local languageInUse

local function LanguageLabel()
    local choice = BS.Locale.Choice()
    if choice == "auto" then
        return string.format(L["Game language: %s"], BS.Locale.Name(type(GetLocale) == "function" and GetLocale() or "enUS"))
    end
    return BS.Locale.Name(choice)
end

local function BuildAppearance()
    Header(L["Appearance"])
    Subheader(L["The card"])
    Subheader(L["Size"], 1)
    Slider({ key = "cardScale", min = 60, max = 150, rest = 100, step = 5, unit = 0.01, indent = 1, requires = CardOn,
        title = L["Size"], format = function(value)
            return value .. "%"
        end, apply = BS.Card.Place })
    Subheader(L["Width"], 1)
    Slider({ key = "cardWidth", min = 60, max = 150, rest = 100, step = 5, unit = 0.01, indent = 1, requires = CardOn,
        title = L["Width"], format = function(value)
            return value == 100 and L["Fits your screen"] or value .. "%"
        end, apply = BS.Card.Place })
    Subheader(L["Picture opacity"], 1)
    Slider({ key = "cardAlpha", min = 0, max = 100, rest = 90, step = 5, unit = 0.01, indent = 1, requires = CardOn,
        title = L["Picture opacity"], format = function(value)
            return value == 0 and L["Words only"] or value .. "%"
        end, apply = BS.Card.Repaint })
    Note(L["100% is a solid picture. Click \"Show it now\" to see it over the game."], 2)
    Checkbox("calm", L["Calmer pictures"], { indent = 1, apply = BS.Card.Rebuild })
    Note(L["Less snow, leaves and sparks, and fewer frames a second. For older computers, or quieter eyes."], 2)

    Subheader(L["Cinema"])
    Checkbox("flights", L["Scenic flights"])
    Note(L["On a flight path, for the whole flight: black bars, and the interface faded."] .. " "
        .. L["Move the mouse, press a key or type, and it's back at once."])
    Checkbox("flightEnds", L["Any input ends it"], { indent = 1, requires = function()
        return DB().flights == true
    end })
    Note(L["Turning or zooming the camera too: an ordinary flight from then on. Off: the interface only comes back for some seconds."], 2)
    local function Off()
        BS.Cinema.Card(0)
    end
    Subheader(L["On the ground, while the card shows"])
    Checkbox("cardBars", L["Black bars above and below the world"], { requires = CardOn, apply = Off })
    Checkbox("cinemaCombat", L["Also in a fight"], { indent = 1, requires = CinemaOn })
    Checkbox("cardFade", L["Fade the interface while the card shows"], { requires = CardOn, apply = Off })
    Note(L["Windows stay open and work; a click on the interface brings it back whole. Never in a fight, a dungeon or a raid."])
    Subheader(L["Height"])
    Slider({ key = "cinemaSize", min = 40, max = 150, rest = 65, step = 5, unit = 0.01, requires = BarsOn, title = L["Height"],
        format = function(value)
            return value .. "%"
        end, apply = function() end })
    Subheader(L["How much stays"])
    Slider({ key = "uiFade", min = 0, max = 75, rest = 25, step = 5, unit = 0.01, requires = function()
        return DB().cardFade == true and CardOn() or DB().flights == true
    end, title = L["How much stays"], sketch = "flights", format = function(value)
        return value == 0 and L["Nothing"] or value .. "%"
    end, apply = function() end })

    Subheader(L["These settings"])
    Checkbox("hints", L["Show where an option applies when you point at it"])
    Subheader(L["Text size"], 1)
    Slider({ key = "fontSize", min = -5, max = 5, rest = 0, indent = 1, title = L["Text size"], format = function(value)
        return value == 0 and L["Default"] or (value > 0 and "+" or "") .. value
    end, apply = function()
        Utils.ApplyFontSize()
        BS.Settings.Relayout()
    end })
    Note(L["The item texts, the popup and these settings. The card's title follows the card's size."], 2)
    Subheader(L["Accent color"], 1)
    Checkbox("placeAccent", L["The color of the place you're in"], { indent = 1, apply = PaintAccent, sketch = "accent" })
    ColorRow()
    if #BS.Locale.LANGUAGES > 1 and BS.Locale.Ready then
        languageInUse = BS.Locale.Current()
        Subheader(L["Language"])
        local row
        row = Buttons({ { text = LanguageLabel(), onClick = function(button)
            if not (MenuUtil and MenuUtil.CreateContextMenu) then
                return
            end
            MenuUtil.CreateContextMenu(button, function(_, root)
                local function Add(text, code)
                    root:CreateRadio(text, function()
                        return BS.Locale.Choice() == code
                    end, function()
                        DB().language = code
                        row.buttons[1]:SetText(LanguageLabel())
                        BS.Settings.Refresh()
                        BS.Settings.Relayout()
                    end)
                end
                Add(L["Game language"], "auto")
                for _, language in ipairs(BS.Locale.LANGUAGES) do
                    Add(language.name, language.code)
                end
            end)
        end } }, { width = 220 })
        Buttons({ { text = L["Reload now"], onClick = function()
            if InCombatLockdown() then
                Utils.Print(L["Reloading waits until the fight is over."])
                return
            end
            ReloadUI()
        end } }, { requires = function()
            return BS.Locale.Current() ~= languageInUse
        end })
    end
end

local function BuildTools()
    Header(L["Tools"])
    Buttons({
        { text = L["See every place"], onClick = function()
            BS.Settings.Hide()
            BS.Tour.Start()
        end },
        { text = L["Print status"], onClick = BS.PrintStatus },
        { text = L["Reset settings"], confirm = L["Click again to reset"], onClick = BS.ResetSettings },
    })
    Note(L["A tour of every kind of place on the card, a minute and a half long."] .. " "
        .. L["Status lists the place, its biomes and your gear in chat: good to add to a bug report."], 0)
    Subheader(L["Other addons"])
    Buttons({ { text = L["Look for zone addons"], onClick = BS.Choice.Again } })
    Note(L["If another addon shows its own message for a new zone, choose which to keep. Asked by itself only once."], 0)
    Subheader(L["Chat commands"])
    Note("|cffe6e6e6/biome|r   " .. L["these settings"] .. "\n|cffe6e6e6/biome show|r   " .. L["this place again"]
        .. "\n|cffe6e6e6/biome tour|r   " .. L["every kind of place, on the card"]
        .. "\n|cffe6e6e6/biome edit|r   " .. L["edit mode: move what's on the screen"] .. "\n|cffe6e6e6/biome status|r   "
        .. L["the place and your gear, in chat"] .. "\n|cffe6e6e6/biome news|r   " .. L["what's new in the addon"], 0)
end

local function BuildAbout()
    Header(L["About"])
    AboutCard()
    local text = Note(L["Some gear in WoW Forever only wakes in the right place: in snow, in haunted lands, at night, in the water."]
        .. " " .. L["Biome Synergy paints the place you enter and shows which of your items just woke, and what they give."],
        0, "Highlight")
    text:SetTextColor(0.84, 0.84, 0.86)
    Subheader(L["Links"])
    for _, link in ipairs(BS.Settings.LINKS) do
        LinkRow(link)
    end
end

local function Fit()
    if not contentReady then
        return
    end
    local offset = Utils.FontOffset()
    for id, link in ipairs(links) do
        link:SetHeight(28 + offset)
        Utils.Fit(link.label, link.text, LEFT_W - 28 - 12)
        if not link.bottom then
            link:ClearAllPoints()
            link:SetPoint("TOPLEFT", link:GetParent(), "TOPLEFT", 18, -72 - (id - 1) * (31 + offset))
        end
    end
    Utils.Fit(editText, L["Edit mode"], LEFT_W - 28 - 16)
    local width = scroll:GetWidth()
    if not width or width < 80 then
        width = FRAME_W - LEFT_W - 24
    end
    child:SetWidth(width)
    local y = 20
    for _, item in ipairs(layout) do
        if item.section then
            sections[item.section] = math.max(0, y - 20)
        end
        local top = y
        if item.gap then
            y = y + item.gap
        else
            item.widget:ClearAllPoints()
            item.widget:SetPoint("TOPLEFT", child, "TOPLEFT", item.x, -y)
            if item.note then
                item.widget:SetWidth(math.max(140, width - item.x - 28))
                y = y + math.max(16, item.widget:GetStringHeight() or 16) + 14
            else
                if item.stretch then
                    item.widget:SetWidth(math.max(160, width - item.x - 24))
                end
                if item.resize then
                    item.resize(offset)
                end
                y = y + item.height + offset
            end
        end
        if item.guide then
            local x = PAD + 28 * (item.branch - 1) + 9
            item.guide:ClearAllPoints()
            item.guide:SetPoint("TOPLEFT", child, "TOPLEFT", x, -top)
            item.guide:SetHeight(math.max(1, y - top))
            if item.armLine then
                item.armLine:ClearAllPoints()
                item.armLine:SetPoint("TOPLEFT", child, "TOPLEFT", x, -(top + item.widget:GetHeight() / 2))
            end
        end
    end
    -- the last section can stand at the top too
    child:SetHeight(y + math.max(40, (panel:GetHeight() or FRAME_H) - (y - sections[#sections])))
    PaintBar()
end

local function BuildContent()
    local left = CreateFrame("Frame", nil, panel)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(LEFT_W)
    Pixel(left, "BACKGROUND", 0.05, 0.05, 0.06, 0.65):SetAllPoints()
    local divider = Pixel(panel, "BORDER", 0.18, 0.18, 0.2, 1)
    divider:SetWidth(1)
    divider:SetPoint("TOP", left, "TOPRIGHT", 0, -1)
    divider:SetPoint("BOTTOM", left, "BOTTOMRIGHT", 0, 1)
    local title = Utils.FontString(left, "OVERLAY", "Normal")
    title:SetPoint("TOPLEFT", left, "TOPLEFT", 18, -22)
    title:SetText("Biome Synergy")
    title:SetTextColor(0.85, 0.65, 0.2)
    for _, text in ipairs({ "Zone card", "Synergy", "Day, night and water", "Sounds", "Maps", "Appearance", "Tools" }) do
        MakeLink(left, L[text])
    end
    local rule = Pixel(left, "ARTWORK", 1, 1, 1, 0.07)
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 18, 52)
    rule:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -18, 52)
    MakeLink(left, L["About"], true)
    -- not a part of the page: it puts the pieces on the screen to be moved
    local edit = CreateFrame("Button", nil, left)
    edit:SetSize(LEFT_W - 28, 28)
    edit:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 18, 62)
    local mark = Accent(Pixel(edit, "ARTWORK", 1, 1, 1, 1))
    mark:SetSize(8, 8)
    mark:SetPoint("LEFT", edit, "LEFT", 0, 0)
    editText = Utils.FontString(edit, "OVERLAY", "Highlight")
    editText:SetPoint("LEFT", edit, "LEFT", 16, 0)
    editText:SetTextColor(0.85, 0.85, 0.87)
    edit:SetScript("OnClick", Utils.Protect("settings", function()
        BS.Edit.Start("settings")
    end))
    edit:SetScript("OnEnter", function()
        editText:SetTextColor(1, 1, 1)
    end)
    edit:SetScript("OnLeave", function()
        editText:SetTextColor(0.85, 0.85, 0.87)
    end)

    scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", left, "TOPRIGHT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 8)
    scroll:EnableMouseWheel(true)
    child = CreateFrame("Frame", nil, scroll)
    child:SetSize(FRAME_W - LEFT_W, 10)
    scroll:SetScrollChild(child)
    BuildCard()
    BuildSynergy()
    BuildConditions()
    BuildSounds()
    BuildMaps()
    BuildAppearance()
    BuildTools()
    BuildAbout()
    contentReady = true
    -- the scroll bar
    rail = CreateFrame("Button", nil, panel)
    rail:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -5, -12)
    rail:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -5, 12)
    rail:SetWidth(8)
    local line = Pixel(rail, "BACKGROUND", 1, 1, 1, 0.05)
    line:SetPoint("TOP")
    line:SetPoint("BOTTOM")
    line:SetWidth(2)
    thumb = CreateFrame("Button", nil, rail)
    thumb:SetWidth(8)
    thumb.fill = Pixel(thumb, "ARTWORK", 1, 1, 1, 0.30)
    thumb.fill:SetPoint("TOP")
    thumb.fill:SetPoint("BOTTOM")
    thumb.fill:SetWidth(4)
    local function ScrollToCursor(grip)
        local _, y = GetCursorPosition()
        local scale = rail:GetEffectiveScale()
        local top, tall = rail:GetTop(), rail:GetHeight()
        local range = scroll:GetVerticalScrollRange() or 0
        local size = thumb:GetHeight()
        if not (top and tall and tall > size) then
            return
        end
        local k = (top - y / scale - grip) / (tall - size)
        scroll:SetScript("OnUpdate", nil)
        scroll:SetVerticalScroll(math.max(0, math.min(1, k)) * range)
        Follow()
    end
    thumb:SetScript("OnMouseDown", function(self)
        local _, y = GetCursorPosition()
        self.held = (self:GetTop() or 0) - y / self:GetEffectiveScale()
        PaintThumb()
        Utils.Loop(self, "settings", function()
            ScrollToCursor(self.held)
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self)
        self.held = nil
        self:SetScript("OnUpdate", nil)
        PaintThumb()
    end)
    thumb:SetScript("OnHide", thumb:GetScript("OnMouseUp"))
    thumb:SetScript("OnEnter", PaintThumb)
    thumb:SetScript("OnLeave", PaintThumb)
    rail:SetScript("OnMouseDown", function()
        ScrollToCursor(thumb:GetHeight() / 2)
    end)
    rail:Hide()
    -- the game knows how far the page scrolls only a moment after it's laid out (the first opening): the bar then
    rail:SetScript("OnSizeChanged", PaintBar)
    scroll:SetScript("OnScrollRangeChanged", PaintBar)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetScript("OnUpdate", nil)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScroll() - delta * 48, self:GetVerticalScrollRange())))
        Follow()
    end)
end

local function Build()
    if panel then
        return panel
    end
    panel = CreateFrame("Frame", "BiomeSynergySettings", UIParent)
    panel:SetSize(FRAME_W, FRAME_H)
    panel:EnableMouse(true)
    panel:Hide()
    -- closed: nothing in it moves, and after a while its pictures are let go
    local function Shut()
        for _, item in ipairs(moving) do
            item.on = false
            item.scene:Idle()
        end
    end
    -- (as the page has just been made, in a job, it rests between its steps, and may be closed by then)
    local function Open()
        if not contentReady or not panel:IsVisible() then
            return
        end
        Fit()
        BS.Queue.Rest()
        BS.Settings.Refresh()
        BS.Queue.Rest()
        if not panel:IsVisible() then
            return
        end
        -- the picture opens on the place you're in
        local now = BS.Place.now
        trying.biomes, trying.night, trying.water, trying.glow = {}, now.night, now.water, now.glow
        for biome in pairs(now.biomes) do
            trying.biomes[biome] = true
        end
        Try(true)
        scroll:SetVerticalScroll(0)
        Follow()
    end
    -- the page is made the first time it's opened, over a few frames
    panel:SetScript("OnShow", Utils.Protect("settings", function()
        if not contentReady and not building then
            building = true
            BS.Queue.Add("settings", function()
                BuildContent()
                local now = BS.Place.now
                preview:Prepare(now.biomes, now.night, now.water)
                BS.Queue.Rest()
                Open()
                if not panel:IsVisible() then
                    Shut()
                end
            end)
        end
        Open()
    end))
    panel:SetScript("OnHide", Utils.Protect("settings", function()
        if contentReady then
            Shut()
        end
    end))
    panel:SetScript("OnSizeChanged", Utils.Protect("settings", function()
        Fit()
    end))
    return panel
end

function BS.Settings.Relayout()
    if panel then
        Fit()
    end
end

function BS.Settings.Refresh()
    if contentReady then
        PaintAccent()
        for _, widget in ipairs(widgets) do
            widget:Refresh()
            BS.Queue.Rest()
        end
    end
end

-- --- in the game's options -----------------------------------------------------------------------

-- The game won't let an addon open or close its Options in a fight: asked for then, they open once it's over,
-- and a line in the chat says so (once a fight).
local after = CreateFrame("Frame")
local waiting = false
after:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    waiting = false
    Utils.Protect("settings", BS.Settings.Open)()
end)

local function AfterFight()
    if waiting then
        return
    end
    waiting = true
    after:RegisterEvent("PLAYER_REGEN_ENABLED")
    Utils.Print(L["The settings open when the fight is over."])
end

-- Closed, unless settings changed elsewhere in it wait to be applied: then it stays for its own buttons.
function BS.Settings.Hide()
    if not (SettingsPanel and SettingsPanel:IsShown()) or InCombatLockdown() then
        return -- (in a fight Esc still closes it)
    end
    if SettingsPanel.HasUnappliedSettings and SettingsPanel:HasUnappliedSettings() then
        return
    end
    if type(HideUIPanel) == "function" then
        HideUIPanel(SettingsPanel)
    else
        SettingsPanel:Hide()
    end
end

-- (tests) the links on the left, where each section starts, the scroll, and its bar
function BS.Settings.Parts()
    return links, sections, scroll, rail, thumb
end

function BS.Settings.Open()
    if InCombatLockdown() then
        AfterFight()
        return
    end
    BS.Settings.Register()
    if category then
        Settings.OpenToCategory(category:GetID())
    end
end

function BS.Settings.Toggle()
    BS.Settings.Register()
    if not category then
        return
    end
    if panel:IsVisible() then
        BS.Settings.Hide()
    else
        BS.Settings.Open()
    end
end

function BS.Settings.Register()
    if category or not (Settings and Settings.RegisterCanvasLayoutCategory) then
        return
    end
    category = Settings.RegisterCanvasLayoutCategory(Build(), "Biome Synergy")
    Settings.RegisterAddOnCategory(category)
end
