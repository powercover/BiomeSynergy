-- A small World of Warcraft for the tests: frames, textures, fonts, timers, events and the game
-- functions the addon calls, in plain Lua. Only the methods written here exist: calling another
-- fails, as a mistyped one would in the game. Mock.Boot loads the addon as the game does (the TOC's
-- files in order, then its loading events). Frames keep what they're told, for screens.py to draw.
Mock = { made = {}, calls = 0 }
dofile("tests/kit/game_texts.lua") -- (what the game itself says, in its languages)
dofile("tests/kit/area_names.lua") -- (and what it calls its places)

local function Class(parent)
    local class = {}
    class.__index = class
    if parent then
        setmetatable(class, { __index = parent })
    end
    return class
end

local Region = Class()
local Frame = Class(Region)
local Button, EditBox, Slider, Scroll, Tooltip = Class(Frame), Class(Frame), Class(Frame), Class(Frame), Class(Frame)
local Texture, FontString, Mask = Class(Region), Class(Region), Class(Region)
local Font = Class()

local serial = 0
local function New(class, kind, parent)
    serial = serial + 1
    Mock.made[kind] = (Mock.made[kind] or 0) + 1
    return setmetatable({ kind = kind, parent = parent, shown = true, alpha = 1, anchors = {}, serial = serial, scripts = {},
        hooks = {}, scale = 1 }, class)
end

local function Num(value, what)
    if type(value) ~= "number" or value ~= value or math.abs(value) > 1e7 then
        error(what .. " needs a number, got " .. tostring(value), 3)
    end
end

-- --- regions -------------------------------------------------------------------------------------

function Region:SetSize(w, h)
    Num(w, "SetSize"); Num(h, "SetSize")
    local changed = w ~= self.w or h ~= self.h
    self.w, self.h = w, h
    if changed and self.scripts then Mock.Run(self, "OnSizeChanged", w, h) end
end
function Region:SetWidth(w) Num(w, "SetWidth"); self.w = w end
function Region:SetHeight(h) Num(h, "SetHeight"); self.h = h end
function Region:SetPoint(point, ...)
    Mock.calls = Mock.calls + 1
    assert(type(point) == "string", "SetPoint needs a point")
    local to, at, x, y = ...
    if type(to) == "number" then
        to, at, x, y = nil, nil, to, at
    elseif type(at) == "number" then
        at, x, y = nil, at, x
    end
    x, y = x or 0, y or 0
    Num(x, "SetPoint")
    Num(y, "SetPoint")
    local anchor = self.anchors[point]
    if not anchor then
        anchor = {}
        self.anchors[point] = anchor
    end
    anchor.to, anchor.at, anchor.x, anchor.y = to, at or point, x, y
end
function Region:ClearAllPoints() self.anchors = {} end
function Region:SetAllPoints(to)
    self.anchors = { TOPLEFT = { to = to, at = "TOPLEFT", x = 0, y = 0 }, BOTTOMRIGHT = { to = to, at = "BOTTOMRIGHT", x = 0, y = 0 } }
end
function Region:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Region:IsShown() return self.shown end
function Region:IsVisible()
    local region = self
    while region do
        if not region.shown then return false end
        region = region.parent
    end
    return true
end
function Region:SetAlpha(a) Num(a, "SetAlpha"); if a < -0.001 or a > 1.001 then error("SetAlpha out of range: " .. a, 2) end self.alpha = a end
function Region:GetAlpha() return self.alpha end
function Region:GetEffectiveAlpha() return (self.alpha or 1) * (self.parent and not self.ignoreAlpha and self.parent:GetEffectiveAlpha() or 1) end
function Region:IsMouseOver() return Mock.hover == self end
function Region:SetIgnoreParentAlpha(on) self.ignoreAlpha = on and true or false end
function Region:GetObjectType() return self.kind end
function Region:GetEffectiveScale() return Mock.Scale(self) end
function Region:GetPoint()
    local point, anchor = next(self.anchors)
    if point then return point, anchor.to or self.parent, anchor.at, anchor.x, anchor.y end
end
function Region:GetParent() return self.parent end
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false end
function Region:SetDrawLayer(layer, sublevel) self.layer, self.sublevel = layer, sublevel end

-- where things are: the game's own rules, in screen points
local POINTS = { TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
    BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 } }
Mock.width, Mock.height = 1366, 768

function Mock.Scale(region)
    local scale = 1
    while region do
        scale = scale * (region.scale or 1)
        region = region.parent
    end
    return scale
end

local function Span(at, size)
    if at[0] and at[1] then return at[0], at[1] end
    if at[0] then return at[0], at[0] + size end
    if at[1] then return at[1] - size, at[1] end
    if at[0.5] then return at[0.5] - size / 2, at[0.5] + size / 2 end
end

-- left, bottom, right, top; nil without a place
function Mock.Rect(region)
    if region == UIParent or region == WorldFrame then return 0, 0, Mock.width, Mock.height end
    if region.solving then return nil end
    region.solving = true
    local scale, xs, ys = Mock.Scale(region), {}, {}
    for point, anchor in pairs(region.anchors) do
        local to = anchor.to or region.parent
        if type(to) == "string" then to = _G[to] end
        local l, b, r, t = Mock.Rect(to)
        if l then
            local from, at = POINTS[point], POINTS[anchor.at]
            assert(from and at, "bad point " .. tostring(point) .. " " .. tostring(anchor.at))
            xs[from[1]] = l + (r - l) * at[1] + anchor.x * scale
            ys[from[2]] = b + (t - b) * at[2] + anchor.y * scale
        end
    end
    region.solving = nil
    local w, h = region.w, region.h
    if region.kind == "FontString" then
        w = w or region:GetUnboundedStringWidth()
    end
    local l, r = Span(xs, (w or 0) * scale)
    if region.kind == "FontString" and not h then
        h = region:HeightAt(l and (region.w or (xs[0] and xs[1])) and (r - l) / scale or nil)
    end
    local b, t = Span(ys, (h or 0) * scale)
    if l and b then
        if region.scrollOf then
            local up = region.scrollOf.offset * scale
            return l, b + up, r, t + up
        end
        return l, b, r, t
    end
end
-- How wide a text may be, by its width or by what holds it left and right; nil: as wide as it likes.
function Mock.Room(text)
    if text.w then return text.w end
    local left, right
    for point in pairs(text.anchors) do
        left, right = left or POINTS[point][1] == 0, right or POINTS[point][1] == 1
    end
    if left and right then
        local l, _, r = Mock.Rect(text)
        return l and (r - l) / Mock.Scale(text) or nil
    end
end

-- What doesn't fit in a window: a text on another one, over a line, cut short, or outside. All of it, in words.
function Mock.Crowded(window)
    local found, all, lines = {}, {}, {}
    local function Walk(frame)
        if frame.kind == "EditBox" and frame:IsVisible() and frame.text then
            local _, wide = FontString.Lines(frame)
            local room = frame:GetWidth() - (frame.insets or 0)
            if wide > room then
                found[#found + 1] = string.format("%q is cut: %.0f wide, room for %.0f", frame.text, wide, room)
            end
        end
        for _, region in ipairs(frame.regions or {}) do
            local l, b, r, t = Mock.Rect(region)
            if region:IsVisible() and l and (region.alpha or 1) > 0 then
                if region.kind == "FontString" and region.text ~= "" then
                    local scale, room = Mock.Scale(region), Mock.Room(region)
                    local wide = region:GetUnboundedStringWidth()
                    if room and region.wrap == false and wide > room + 0.5 then
                        found[#found + 1] = string.format("%q is cut: %.0f wide, room for %.0f", region.text, wide, room)
                    end
                    -- (what shows of it, not the room it has)
                    local shows, side = region:GetStringWidth() * scale, region.justifyH or "CENTER"
                    if shows < r - l then
                        if side == "LEFT" then r = l + shows elseif side == "RIGHT" then l = r - shows
                        else l, r = (l + r - shows) / 2, (l + r + shows) / 2 end
                    end
                    all[#all + 1] = { l, b, r, t, region.text }
                elseif (region.file == "color" or region.file == "Interface\\Buttons\\WHITE8X8") and t - b < 1.6 and r - l > 60 then
                    lines[#lines + 1] = { l, b, r, t }
                end
            end
        end
        for _, child in ipairs(frame.children or {}) do
            if child.shown and child.kind ~= "ScrollFrame" then Walk(child) end
        end
    end
    Walk(window)
    local l, b, r, t = Mock.Rect(window)
    for index, one in ipairs(all) do
        if one[1] < l - 0.5 or one[2] < b - 0.5 or one[3] > r + 0.5 or one[4] > t + 0.5 then
            found[#found + 1] = string.format("%q is outside", one[5])
        end
        for _, line in ipairs(lines) do
            if one[2] < line[2] - 0.5 and one[4] > line[4] + 0.5 and one[1] < line[3] and one[3] > line[1] then
                found[#found + 1] = string.format("%q is over a line", one[5])
            end
        end
        for other = index + 1, #all do
            local two = all[other]
            if math.min(one[3], two[3]) - math.max(one[1], two[1]) > 1 and math.min(one[4], two[4]) - math.max(one[2], two[2]) > 1.5 then
                found[#found + 1] = string.format("%q is on %q", one[5], two[5])
            end
        end
    end
    return found
end

function Region:GetWidth()
    local l, _, r = Mock.Rect(self)
    return l and (r - l) / Mock.Scale(self) or self.w or 0
end
function Region:GetHeight()
    local _, b, _, t = Mock.Rect(self)
    return b and (t - b) / Mock.Scale(self) or self.h or 0
end
function Region:GetRect()
    local l, b, r, t = Mock.Rect(self)
    local scale = Mock.Scale(self)
    if self.secretRect then return Mock.SECRET, Mock.SECRET, Mock.SECRET, Mock.SECRET end -- (what hangs on something secret)
    if l then return l / scale, b / scale, (r - l) / scale, (t - b) / scale end
end
function Region:GetTop() local _, _, _, t = Mock.Rect(self); return t and t / Mock.Scale(self) end
function Region:GetBottom() local _, b = Mock.Rect(self); return b and b / Mock.Scale(self) end
function Region:GetLeft() local l = Mock.Rect(self); return l and l / Mock.Scale(self) end
function Region:GetRight() local _, _, r = Mock.Rect(self); return r and r / Mock.Scale(self) end
function Region:GetCenter()
    local l, b, r, t = Mock.Rect(self)
    local scale = Mock.Scale(self)
    if l then return (l + r) / 2 / scale, (b + t) / 2 / scale end
end

-- --- frames --------------------------------------------------------------------------------------

function Mock.Run(object, name, ...)
    if object.scripts[name] then object.scripts[name](object, ...) end
    local hooks = object.hooks[name]
    if hooks then
        for _, hook in ipairs(hooks) do hook(object, ...) end
    end
end
local SCRIPTS = {}
for name in ("OnShow OnHide OnUpdate OnEvent OnEnter OnLeave OnMouseDown OnMouseUp OnDragStart OnDragStop OnSizeChanged OnMouseWheel OnKeyDown OnGamePadButtonDown OnGamePadStick OnClick OnValueChanged OnTextChanged OnEditFocusGained OnEditFocusLost OnEscapePressed OnEnterPressed OnScrollRangeChanged"):gmatch("%a+") do
    SCRIPTS[name] = true
end
function Frame:SetScript(name, fn) assert(SCRIPTS[name], "no script " .. tostring(name)); self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:HookScript(name, fn)
    assert(SCRIPTS[name], "no script " .. tostring(name))
    self.hooks[name] = self.hooks[name] or {}
    table.insert(self.hooks[name], fn)
end
-- OnShow and OnHide come when a frame's visibility changes, its parents' included
local function Told(frame, name)
    Mock.Run(frame, name)
    for _, child in ipairs(frame.children or {}) do
        if child.shown then Told(child, name) end
    end
end
function Frame:Show()
    if self.shown then return end
    self.shown = true
    if self:IsVisible() then Told(self, "OnShow") end
end
function Frame:Hide()
    if not self.shown then return end
    local was = self:IsVisible()
    self.shown = false
    if was then Told(self, "OnHide") end
end
function Frame:SetParent(parent)
    for index, child in ipairs(self.parent and self.parent.children or {}) do
        if child == self then table.remove(self.parent.children, index) break end
    end
    self.parent = parent
    self.strata, self.level = nil, nil -- (a new parent resets both to its own)
    parent.children = parent.children or {}
    table.insert(parent.children, self)
end
-- (the events the addon uses, each looked up in the client's documentation; any other is an error, as in the game)
Mock.known = {}
for event in ([[ADDON_LOADED BAG_UPDATE_DELAYED DIEL_CYCLE_CHANGED ENCOUNTER_START LOADING_SCREEN_DISABLED
    LOADING_SCREEN_ENABLED MIRROR_TIMER_START MODIFIER_STATE_CHANGED PLAYER_ENTERING_WORLD PLAYER_EQUIPMENT_CHANGED PLAYER_LOGIN PLAYER_REGEN_DISABLED
    PLAYER_REGEN_ENABLED UNIT_AURA UNIT_SPELLCAST_SUCCEEDED ZONE_CHANGED ZONE_CHANGED_INDOORS ZONE_CHANGED_NEW_AREA]]):gmatch("%S+") do
    Mock.known[event] = true
end
function Frame:RegisterEvent(event)
    if not Mock.known[event] then error('attempt to register unknown event "' .. tostring(event) .. '"', 2) end
    Mock.events[event] = Mock.events[event] or {}
    Mock.events[event][self] = true
end
function Frame:RegisterUnitEvent(event, unit) assert(unit == "player"); self:RegisterEvent(event) end
function Frame:UnregisterEvent(event) if Mock.events[event] then Mock.events[event][self] = nil end end
local LAYERS = { BACKGROUND = 1, BORDER = 1, ARTWORK = 1, OVERLAY = 1, HIGHLIGHT = 1 }
local function Region_(frame, class, kind, layer, sublevel)
    assert(layer == nil or LAYERS[layer], "no layer " .. tostring(layer))
    assert(sublevel == nil or (sublevel >= -8 and sublevel <= 7), "sublevel " .. tostring(sublevel))
    local region = New(class, kind, frame)
    region.layer, region.sublevel = layer or "ARTWORK", sublevel or 0
    frame.regions = frame.regions or {}
    table.insert(frame.regions, region)
    return region
end
function Frame:CreateTexture(_, layer, _, sublevel) return Region_(self, Texture, "Texture", layer, sublevel) end
function Frame:CreateFontString(_, layer) local text = Region_(self, FontString, "FontString", layer); text.text = ""; return text end
function Frame:CreateMaskTexture() return New(Mask, "Mask", self) end
function Frame:GetChildren() return unpack(self.children or {}) end
function Frame:GetRegions() return unpack(self.regions or {}) end
function Frame:SetFrameStrata(strata) self.strata = strata end
function Frame:GetFrameStrata() return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
function Frame:SetFrameLevel(level) self.level = level end
function Frame:GetFrameLevel() return self.level or (self.parent and self.parent:GetFrameLevel() + 1) or 0 end
function Frame:SetClampedToScreen() end
function Frame:EnableMouse(on) assert(type(on) == "boolean", "EnableMouse needs a boolean"); self.mouse = on end
function Frame:EnableMouseWheel() end
function Frame:EnableKeyboard(on) assert(type(on) == "boolean", "EnableKeyboard needs a boolean"); self.keyboard = on end
function Frame:EnableGamePadButton(on) assert(type(on) == "boolean", "EnableGamePadButton needs a boolean"); self.pad = on end
function Frame:EnableGamePadStick(on) assert(type(on) == "boolean", "EnableGamePadStick needs a boolean"); self.stick = on end
-- (which keys a frame passes on: no addon may change it in a fight)
function Frame:SetPropagateKeyboardInput(on)
    assert(type(on) == "boolean", "SetPropagateKeyboardInput needs a boolean")
    if Mock.combat then error("ADDON_ACTION_BLOCKED: SetPropagateKeyboardInput in combat") end
    self.passes = on
end
function Frame:SetMovable(on) self.movable = on end
function Frame:RegisterForDrag() end
function Frame:StartMoving() assert(self.movable, "not movable"); self.moving = true end
function Frame:StopMovingOrSizing() self.moving = false end
function Frame:SetScale(scale) Num(scale, "SetScale"); assert(scale > 0); self.scale = scale end
function Frame:GetScale() return self.scale end
function Frame:GetEffectiveScale() return Mock.Scale(self) end
function Button:RegisterForClicks() end
function Button:IsEnabled() return true end
function Button:Click(which) Mock.Run(self, "OnClick", which or "LeftButton") end
function EditBox:SetFontObject(font) self.font = font end
function EditBox:SetAutoFocus() end
function EditBox:SetTextInsets(left, right) self.insets = left + right end
function EditBox:SetCursorPosition() end
function EditBox:HighlightText() end
function EditBox:ClearFocus() end
function EditBox:HasFocus() return Mock.focus == self end
function EditBox:GetNumLetters() return #(self.text or "") end
function EditBox:SetText(text) self.text = text; Mock.Run(self, "OnTextChanged", false) end
function Slider:SetOrientation() end
function Slider:SetMinMaxValues(low, high) self.low, self.high = low, high end
function Slider:SetValueStep(step) self.step = step end
function Slider:SetObeyStepOnDrag() end
function Slider:SetThumbTexture(thumb) self.thumb = thumb end
function Slider:SetValue(value)
    Num(value, "SetValue")
    value = math.max(self.low, math.min(self.high, value))
    self.value = value
    local k = (value - self.low) / (self.high - self.low)
    self.thumb.anchors = { CENTER = { to = self, at = "LEFT", x = self.thumb.w / 2 + k * (self.w - self.thumb.w), y = 0 } }
    Mock.Run(self, "OnValueChanged", value)
end
function Scroll:SetScrollChild(child)
    self.content, child.scrollOf, self.offset = child, self, 0
    table.insert(Mock.scrolls, self)
    child.anchors = { TOPLEFT = { to = self, at = "TOPLEFT", x = 0, y = 0 } }
end
function Scroll:GetVerticalScroll() return self.offset end
function Scroll:SetVerticalScroll(value) Num(value, "SetVerticalScroll"); self.offset = value end
-- As the game has it: how far it scrolls is known a frame after the page is laid out, then OnScrollRangeChanged.
function Scroll:GetVerticalScrollRange() return self.range or 0 end
Mock.scrolls = {}
function Mock.LayScrolls()
    for _, scroll in ipairs(Mock.scrolls) do
        local range = scroll.content and math.max(0, (scroll.content.h or 0) - scroll:GetHeight()) or 0
        if range ~= scroll.range then
            scroll.range = range
            Mock.Run(scroll, "OnScrollRangeChanged", 0, range)
        end
    end
end

-- --- textures and texts --------------------------------------------------------------------------

function Texture:SetSnapToPixelGrid(on) assert(on == false) end
function Texture:SetTexelSnappingBias(bias) assert(bias == 0) end
function Texture:SetColorTexture(r, g, b, a) Num(r, 'SetColorTexture'); self.file = 'color'; self.cr, self.cg, self.cb, self.ca = r, g, b, a or 1 end
function Texture:SetTexture(file, wrapH, wrapV, filter)
    assert(filter == nil or filter == "TRILINEAR")
    assert(file == nil or type(file) == "string" or type(file) == "number", "SetTexture needs a file, or nil for none")
    self.file, self.wrapH = file, wrapH
    if type(file) == "string" then Mock.textures[file] = true end
end
function Texture:SetTexCoord(l, r, t, b) Num(l, "SetTexCoord"); Num(b, "SetTexCoord"); self.l, self.r, self.t, self.b = l, r, t, b; Mock.calls = Mock.calls + 1 end
function Texture:SetVertexColor(r, g, b, a) Num(r, "SetVertexColor"); Num(g, "SetVertexColor"); Num(b, "SetVertexColor"); self.cr, self.cg, self.cb, self.ca = r, g, b, a end
function Texture:SetBlendMode(mode) self.blend = mode end
function Texture:SetDesaturated(on) self.gray = on and true or false end
function Texture:SetRotation(angle) Num(angle, "SetRotation"); self.angle = angle end
function Texture:SetVertexOffset(corner, x, y) Num(x, "SetVertexOffset"); self.bend = x; assert((corner == 1 or corner == 3) and y == 0) end
function Texture:AddMaskTexture(mask) assert(mask and mask.kind == "Mask"); self.mask = mask end
function Mask:SetTexture(file, h, v) assert(h == "CLAMPTOBLACKADDITIVE" and v == h); self.file = file; Mock.textures[file] = true end

-- (words set before a change of font can stay in a font that doesn't have their letters: in the game, Cyrillic showed as boxes.
-- Mock.refonted: such words, for the tests)
function FontString:SetFontObject(font)
    assert(font ~= nil, "SetFontObject(nil)")
    if self.font and self.font ~= font and self.text and self.text ~= "" then Mock.refonted = self.text end
    self.font = font
end
function FontString:SetText(text)
    assert(text == nil or type(text) == "string" or type(text) == "number", "SetText got " .. type(text))
    assert(self.font, "FontString:SetText(): Font not set")
    Mock.texts = (Mock.texts or 0) + 1
    self.text = text and tostring(text) or ""
    if Mock.said then Mock.said[self.text] = true end -- (language_smoke.lua: every text, to be looked at sign by sign)
end
function FontString:GetText() return self.text end
function FontString:SetTextColor(r, g, b, a) Num(r, "SetTextColor"); Num(g, "SetTextColor"); Num(b, "SetTextColor"); self.cr, self.cg, self.cb, self.ca = r, g, b, a end
function FontString:SetJustifyH(justify) self.justifyH = justify end
function FontString:SetJustifyV(justify) self.justifyV = justify end
function FontString:SetWordWrap(wrap) self.wrap = wrap end
function FontString:SetTextScale(scale) Num(scale, "SetTextScale"); assert(scale > 0); self.textScale = scale end
function FontString:SetSpacing(spacing) Num(spacing, "SetSpacing"); self.spacing = spacing end
-- (screens.py measures with real fonts instead)
-- A letter is 0.54 of the font's height, as the game's own font came out on a player's screen (its small sizes are spaced
-- wide); a Cyrillic one a little more; a Korean or Chinese sign is as wide as it's high.
local function Wide(words)
    local wide = 0
    for lead in words:gmatch("[%z\1-\127\194-\244]") do
        local byte = lead:byte()
        wide = wide + (byte >= 227 and 1 or byte >= 208 and byte <= 211 and 0.6 or 0.54)
    end
    return wide
end
-- Its lines at `room` (nil: as many as it was given), broken between words: how many, and the widest.
function FontString:Lines(room)
    local size, count, widest = (self.font and self.font.height or 12) * (self.textScale or 1), 0, 0
    if (self.textScale or 1) < 1 then size = size * 1.05 end -- (small letters are spaced by whole pixels: never quite as narrow as told)
    for line in (self.text:gsub("|T.-|t", "\227\129\130"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "\n"):gmatch("(.-)\n") do
        local wide = 0
        if room and self.wrap ~= false and Wide(line) * size > room then
            for gap, word in line:gmatch("(%s*)(%S+)") do
                local more = Wide(word) * size
                if wide > 0 and wide + Wide(gap) * size + more > room then
                    count, widest, wide = count + 1, math.max(widest, wide), more
                else
                    wide = wide + (wide > 0 and Wide(gap) * size or 0) + more
                end
            end
        else
            wide = Wide(line) * size
        end
        count, widest = count + 1, math.max(widest, wide)
    end
    return count, widest
end
-- As it shows, its scale with it (AutoScalingFontStringMixin in the game's own code divides by it), however little room
-- it has; and as it shows in its room: a text that's cut says how wide it is once cut.
function FontString:GetUnboundedStringWidth()
    if PyTextWidth then return PyTextWidth(self) end
    local _, widest = self:Lines()
    return widest
end
function FontString:GetStringWidth()
    local wide, room = self:GetUnboundedStringWidth(), Mock.Room(self)
    if not room or wide <= room then return wide end
    if self.wrap == false or PyTextWidth then return room end
    local _, widest = self:Lines(room)
    return math.min(room, widest)
end
function FontString:HeightAt(width)
    if PyTextHeight then return PyTextHeight(self, width) end
    local count = self:Lines(width)
    return (count * (self.font and self.font.height or 12) * 1.17 + (count - 1) * (self.spacing or 0)) * (self.textScale or 1)
end
function FontString:GetStringHeight() return self:GetHeight() end

function Font:SetFont(file, height, flags) assert(type(file) == "string"); Num(height, "SetFont"); self.file, self.height, self.flags = file, height, flags; return true end
function Font:GetFont() return self.file, self.height, self.flags end
function Font:CopyFontObject(other) self.file, self.height, self.flags = other.file, other.height, other.flags end
function Font:SetShadowColor(r, g, b, a) self.shade = a end
function Font:GetShadowColor() return 0, 0, 0, self.shade or 0 end
function Font:SetShadowOffset(x, y) self.sx, self.sy = x, y end
function Font:GetShadowOffset() return self.sx or 0, self.sy or 0 end
function Font:SetTextColor(r, g, b) self.cr, self.cg, self.cb = r, g, b end
function Font:GetTextColor() return self.cr or 1, self.cg or 1, self.cb or 1, 1 end
function Font:GetFontObjectForAlphabet(alphabet) return self.members and self.members[alphabet] or self end

local function FontObject(file, height, r, g, b)
    return setmetatable({ file = file, height = height, flags = "", cr = r or 1, cg = g or 1, cb = b or 1, sx = 1, sy = -1, shade = 1 }, Font)
end

-- --- the game's tooltips -------------------------------------------------------------------------

-- As Blizzard_SharedXMLGame has them (tooltipdatahandler.lua, gametooltip.lua): an item's own lines, then what addons put in
-- (TooltipDataProcessor), then it shows and takes its size. One whose owner has an UpdateTooltip is made anew five times a
-- second, from the start: SetOwner puts it away first. It stays on the screen by itself.
local LINE, EDGE, WRAP = 14, 10, 250

function Tooltip:IsForbidden() return false end
function Tooltip:GetOwner() return self.owner end
function Tooltip:NumLines() return self.count end
function Tooltip:GetLeftLine(index) return self.left[index] end
function Tooltip:GetRightLine(index) return self.right[index] end
function Tooltip:ClearLines()
    for index = 1, self.count do
        self.left[index]:SetText("")
        self.right[index]:SetText("")
    end
    self.count, self.info, self.says = 0, nil, nil
end
function Tooltip:SetOwner(owner, anchor, x, y)
    assert(owner and anchor, "SetOwner needs a frame and a place")
    self:Hide()
    self:ClearLines()
    self.owner, self.kindOfAnchor = owner, anchor
    self:ClearAllPoints()
    if anchor == "ANCHOR_RIGHT" then self:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", x or 0, y or 0)
    elseif anchor == "ANCHOR_LEFT" then self:SetPoint("BOTTOMRIGHT", owner, "TOPLEFT", x or 0, y or 0)
    elseif anchor == "ANCHOR_TOP" then self:SetPoint("BOTTOM", owner, "TOP", x or 0, y or 0)
    elseif anchor ~= "ANCHOR_NONE" then self:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20, 90) end
end
function Tooltip:AddDoubleLine(left, right, r, g, b, r2, g2, b2)
    assert(self.owner, "a tooltip without an owner")
    self.count = self.count + 1
    local index = self.count
    if not self.left[index] then
        self.left[index], self.right[index] = self:CreateFontString(nil, "ARTWORK"), self:CreateFontString(nil, "ARTWORK")
        self.left[index]:SetFontObject(index == 1 and GameTooltipHeaderText or GameTooltipText)
        self.right[index]:SetFontObject(GameTooltipText)
        self.left[index]:SetJustifyH("LEFT")
        self.right[index]:SetJustifyH("RIGHT")
    end
    self.left[index]:SetText(left)
    self.left[index]:SetTextColor(r or 1, g or 0.82, b or 0)
    self.left[index].wraps = false
    self.right[index]:SetText(right or "")
    self.right[index]:SetTextColor(r2 or 1, g2 or 0.82, b2 or 0)
end
function Tooltip:AddLine(text, r, g, b, wrap)
    self:AddDoubleLine(text, nil, r, g, b)
    self.left[self.count].wraps = wrap and true or false
end
function Tooltip:SetText(text, r, g, b)
    self:ClearLines()
    self:AddLine(text, r or 1, g or 1, b or 1)
    self.says = text
end
-- Its lines, as wide as the widest that isn't wrapped (or as a wrapped one may be); and it moves to stay on the screen.
function Tooltip:Lay()
    local wide = 0
    for index = 1, self.count do
        local left, right = self.left[index], self.right[index]
        left.w = nil
        local need = left:GetUnboundedStringWidth() + (right.text ~= "" and 24 + right:GetUnboundedStringWidth() or 0)
        wide = math.max(wide, left.wraps and math.min(need, WRAP) or need)
    end
    local y = EDGE
    for index = 1, #self.left do
        local left, right, on = self.left[index], self.right[index], index <= self.count
        left:SetShown(on)
        right:SetShown(on and right.text ~= "")
        if on then
            left:SetWordWrap(left.wraps == true)
            if left.wraps then left:SetWidth(wide) end
            left:SetPoint("TOPLEFT", EDGE, -y)
            right:SetPoint("TOPRIGHT", -EDGE, -y)
            y = y + math.max(LINE, left:HeightAt(left.wraps and wide or nil)) + 2
        end
    end
    self.inside = { wide + 2 * EDGE, y + EDGE - 2 }
    self:Fit()
end
-- Its size: what's in it, and the padding round that (gametooltip.lua grows a tooltip with it for things of its own). The game
-- clears the padding of GameTooltip whenever it shows itself, of any as it hides.
function Tooltip:Fit()
    local right, bottom, left, top = self:GetPadding()
    self:SetSize(self.inside[1] + left + right, self.inside[2] + top + bottom)
    local l, b, r, t = Mock.Rect(self)
    if l and self ~= ShoppingTooltip1 and self ~= ShoppingTooltip2 then
        local scale = Mock.Scale(self)
        local x = l < 0 and -l or r > Mock.width and Mock.width - r or 0
        local up = t > Mock.height and Mock.height - t or b < 0 and -b or 0
        for _, anchor in pairs(self.anchors) do anchor.x, anchor.y = anchor.x + x / scale, anchor.y + up / scale end
    end
end
function Tooltip:GetPadding()
    local pad = self.padding or { 0, 0, 0, 0 }
    return pad[1], pad[2], pad[3], pad[4]
end
function Tooltip:SetPadding(right, bottom, left, top)
    Num(right, "SetPadding")
    Num(bottom, "SetPadding")
    self.padding = { right, bottom, left or 0, top or 0 }
    if self.inside then self:Fit() end
end
function Tooltip:ClearPadding() self:SetPadding(0, 0, 0, 0) end
function Tooltip:Show()
    self:Lay()
    Frame.Show(self)
end
function Tooltip:Hide()
    Frame.Hide(self)
    self.info = nil
end
function Tooltip:GetPrimaryTooltipData() return self.info end
-- `append`: into what's there already (a worn item's, beside another's, after its "Equipped").
function Tooltip:Item(id, append)
    if not append then self:ClearLines() end
    local item = Mock.items[id] or { "Item " .. tostring(id), 2 }
    local color = ITEM_QUALITY_COLORS[item[2]]
    self.info = { type = Enum.TooltipDataType.Item, id = Mock.secretItem and Mock.SECRET or id, lines = { { leftText = item[1] } } }
    self:AddLine(item[1], color.r, color.g, color.b)
    for _, line in ipairs(Mock.tips[id] or {}) do
        self.info.lines[#self.info.lines + 1] = { leftText = line }
        self:AddLine(line, line:find("^%a+: ") and 0.12 or 1, 1, line:find("^%a+: ") and 0 or 1, #line > 30)
    end
    for _, call in ipairs(Mock.tooltipCalls) do call(self, self.info) end
    self:Show()
end
function Tooltip:SetHyperlink(link) self:Item(tonumber(link:match("%d+"))) end
function Tooltip:SetInventoryItem(unit, slot) assert(unit == "player"); if Mock.gear[slot] then self:Item(Mock.gear[slot]) return true end end
function Tooltip:SetBagItem(bag, slot) if Mock.bags[bag] and Mock.bags[bag][slot] then self:Item(Mock.bags[bag][slot]) end end

-- What the game sets beside an item while the key for it is down: `Mock.worn`, the one worn in its place. It's asked for as the
-- tooltip is made, and comes by an event: a frame later (TOOLTIP_SHOW_ITEM_COMPARISON); it goes at once with the tooltip.
local Beside
local function Compare(tooltip, beside)
    beside:Hide()
    if Mock.worn and IsModifiedClick("COMPAREITEMS") then
        local asked = tooltip.info
        C_Timer.After(0, function()
            if tooltip:IsVisible() and tooltip.info == asked and IsModifiedClick("COMPAREITEMS") then Beside(tooltip, beside) end
        end)
    end
end
function Beside(tooltip, beside)
    beside:SetOwner(tooltip, "ANCHOR_NONE")
    beside:Item(Mock.worn, true)
    beside:ClearAllPoints()
    local l, _, r = Mock.Rect(tooltip)
    if l > Mock.width - r then beside:SetPoint("TOPRIGHT", tooltip, "TOPLEFT") else beside:SetPoint("TOPLEFT", tooltip, "TOPRIGHT") end
end

-- The pointer on an item. `still`: on something that doesn't make its tooltip anew (a list of another addon's); `w`, `h`: its
-- size, a bag's button if not said. That frame.
function Mock.Over(item, x, y, still, w, h)
    local button = CreateFrame("Button", nil, UIParent)
    button:SetSize(w or 37, h or 37)
    button:SetPoint("BOTTOMLEFT", x or 900, y or 300)
    local function Tip()
        GameTooltip:SetOwner(button, (x or 900) + (w or 37) < Mock.width / 2 and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
        GameTooltip:SetHyperlink("item:" .. item)
        Compare(GameTooltip, ShoppingTooltip1)
    end
    if not still then button.UpdateTooltip = Tip end
    Mock.hover = button
    GameTooltip.due = 0.2
    Tip()
    return button
end
-- A link clicked in the chat: its window stays, wherever the pointer goes; it keeps room for its cross at the right.
function Mock.Link(item)
    ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE")
    ItemRefTooltip:SetPadding(0, 0)
    ItemRefTooltip:SetHyperlink("item:" .. item)
    ItemRefTooltip:SetPadding(16, 0)
end
function Mock.Away()
    Mock.hover = WorldFrame
    ShoppingTooltip1:Hide()
    GameTooltip:Hide()
end
-- A key that changes others (LSHIFT, RCTRL, LALT), down or up. The game tells of it, but not while a box of text has the focus
-- (warcraft.wiki.gg, MODIFIER_STATE_CHANGED), nor of one that goes up in another window.
function Mock.Hold(key)
    Mock.held[key] = true
    if not Mock.focus then Mock.Fire("MODIFIER_STATE_CHANGED", key, 1) end
end
function Mock.Release(key)
    Mock.held[key] = nil
    if not Mock.focus then Mock.Fire("MODIFIER_STATE_CHANGED", key, 0) end
end

-- --- the world -----------------------------------------------------------------------------------

Mock.SECRET = setmetatable({}, { __tostring = function() return "a secret" end })
-- some areas' names, as the game gives them; the rest are "Area 123"
Mock.areaNames = { [1] = "Dun Morogh", [12] = "Elwynn Forest", [33] = "Stranglethorn Vale", [35] = "Booty Bay", [36] = "Alterac Mountains",
    [618] = "Winterspring", [2255] = "Everlook", [10] = "Duskwood", [440] = "Tanaris", [976] = "Gadgetzan", [1519] = "Stormwind City",
    [8] = "Swamp of Sorrows", [46] = "Burning Steppes", [3] = "Badlands", [85] = "Tirisfal Glades", [215] = "Mulgore", [1537] = "Ironforge", [141] = "Teldrassil" }

local function Globals()
    -- (a new world: nothing of the last one's addon is left in it)
    for name in pairs(_G) do
        if type(name) == "string" and name:find("^BiomeSynergy") then _G[name] = nil end
    end
    Mock.location, Mock.scrolls = nil, {}
    Mock.frames, Mock.events, Mock.timers, Mock.chat, Mock.sounds = {}, {}, {}, {}, {}
    Mock.textures = Mock.textures or {}
    Mock.clock, Mock.combat, Mock.zone, Mock.subzone, Mock.hour, Mock.minute = 1000, false, "Elwynn Forest", "Goldshire", 14, 30
    Mock.swim, Mock.under, Mock.gear, Mock.auras, Mock.items = false, false, {}, {}, {}
    local KINDS = { Frame = Frame, Button = Button, EditBox = EditBox, Slider = Slider, ScrollFrame = Scroll, GameTooltip = Tooltip }
    function CreateFrame(kind, name, parent)
        assert(KINDS[kind], "no frame kind " .. tostring(kind))
        local frame = New(KINDS[kind], kind, nil)
        frame.offset = 0
        if kind == "GameTooltip" then frame.left, frame.right, frame.count, frame.shown = {}, {}, 0, false end
        if parent then
            frame:SetParent(parent)
        end
        if name then _G[name] = frame end
        table.insert(Mock.frames, frame)
        return frame
    end
    UIParent = CreateFrame("Frame", "UIParent")
    WorldFrame = CreateFrame("Frame", "WorldFrame")
    Mock.focus = nil
    function GetCurrentKeyBoardFocus() return Mock.focus end
    -- what the pointer is on (WorldFrame: the world), and turning the camera
    Mock.hover, Mock.mouselook = WorldFrame, false
    function WorldFrame:IsMouseMotionFocus() return Mock.hover == WorldFrame end
    function IsMouselooking() return Mock.mouselook end
    -- a flight path; the game's windows, by name; the bags
    Mock.taxi, Mock.bagOpen = false, false
    function UnitOnTaxi(unit) assert(unit == "player"); return Mock.taxi end
    UIPanelWindows = { CharacterFrame = { area = "left" }, WorldMapFrame = { area = "full" }, NotLoadedYet = { area = "left" } }
    CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent)
    CharacterFrame:Hide()
    -- (one of its tabs is on the list as well, and stays shown inside it when it closes)
    UIPanelWindows.TokenFrame = { area = "left" }
    TokenFrame = CreateFrame("Frame", "TokenFrame", CharacterFrame)
    -- the game's own menus, and the wheel of its gamepad interface
    Mock.menuOpen = false
    local menus = { IsAnyMenuOpen = function() return Mock.menuOpen end }
    Menu = { GetManager = function() return menus end }
    for _, name in ipairs({ "GamepadRadial", "GamepadHudMode", "GamepadActionBarEditFrame", "GamepadGroupLootRollFrame" }) do
        CreateFrame("Frame", name, UIParent):Hide()
    end
    -- (what you type in: the chat)
    ChatFrame1EditBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
    -- the game's bags: shown is what the game goes by, also where a bag addon has put them away inside a hidden frame
    -- (EllesmereUI): then nobody sees them, and they can stay "open" for good
    ContainerFrameCombinedBags = CreateFrame("Frame", "ContainerFrameCombinedBags", UIParent)
    ContainerFrameCombinedBags:Hide()
    function IsAnyBagOpen() return Mock.bagOpen or ContainerFrameCombinedBags:IsShown() end
    -- what the game asks of you: its dialogs (Mock.dialog), and frames of their own
    Mock.dialog = false
    function StaticPopup_IsAnyDialogShown() return Mock.dialog end
    for _, name in ipairs({ "ReadyCheckFrame", "GroupLootFrame1", "LFGListInviteDialog" }) do
        CreateFrame("Frame", name, UIParent):Hide()
    end
    Mock.buttons = {}
    function IsMouseButtonDown(button) return Mock.buttons[button] == true end
    function GetScreenWidth() return Mock.width end
    function GetScreenHeight() return Mock.height end
    UIParent:SetSize(Mock.width, Mock.height)
    Minimap = CreateFrame("Frame", "Minimap", UIParent)
    Minimap:SetSize(170, 170)
    Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -30, -30)
    -- the game's own name of the place, over the minimap
    MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
    MinimapCluster:SetAllPoints(Minimap)
    MinimapCluster.ZoneTextButton = CreateFrame("Button", nil, MinimapCluster)
    MinimapCluster.ZoneTextButton:SetSize(140, 16)
    MinimapCluster.ZoneTextButton:SetPoint("BOTTOM", Minimap, "TOP", 0, 4)
    MinimapZoneText = MinimapCluster.ZoneTextButton:CreateFontString("MinimapZoneText", "OVERLAY")
    MinimapZoneText:SetAllPoints()
    function GetMinimapZoneText() return (Mock.subzone ~= nil and Mock.subzone ~= "") and Mock.subzone or Mock.zone end
    ZoneTextFrame = CreateFrame("Frame", "ZoneTextFrame", UIParent)
    SubZoneTextFrame = CreateFrame("Frame", "SubZoneTextFrame", UIParent)
    ZoneTextFrame:SetFrameStrata("LOW")
    SubZoneTextFrame:SetFrameStrata("LOW")
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, text)
        table.insert(Mock.chat, text)
        if Mock.said then Mock.said[text] = true end
    end }
    SlashCmdList = {}
    local FRIZ = "Fonts\\FRIZQT__.TTF"
    GameFontHighlight, GameFontNormal = FontObject(FRIZ, 12), FontObject(FRIZ, 12, 1, 0.82, 0)
    GameFontHighlightSmall, GameFontNormalSmall = FontObject(FRIZ, 10), FontObject(FRIZ, 10, 1, 0.82, 0)
    GameFontNormalLarge, GameFontDisable = FontObject(FRIZ, 16, 1, 0.82, 0), FontObject(FRIZ, 12, 0.5, 0.5, 0.5)
    function CreateFont(name) local font = FontObject(FRIZ, 12); _G[name] = font; return font end
    function CreateFontFamily(name, members)
        local family = FontObject(members[1].file, members[1].height)
        family.flags = members[1].flags or ""
        family.members = {}
        for _, m in ipairs(members) do
            -- (the first one speaks for the family: how big it is made is how big the texts are)
            family.members[m.alphabet] = m == members[1] and family or FontObject(m.file, m.height)
            family.members[m.alphabet].flags = m.flags or ""
        end
        _G[name] = family
        return family
    end
    -- the zone text's fonts are families, as gamefonts.xml has them: a font for each alphabet
    local function Zone(height)
        return CreateFontFamily("_zone", {
            { alphabet = "roman", file = FRIZ, height = height }, { alphabet = "russian", file = "Fonts\\FRIZQT___CYR.TTF", height = height },
            { alphabet = "korean", file = "Fonts\\K_Pagetext.TTF", height = height },
            { alphabet = "simplifiedchinese", file = "Fonts\\ARKai_T.ttf", height = height },
            { alphabet = "traditionalchinese", file = "Fonts\\bKAI00M.TTF", height = height } })
    end
    ZoneTextFont, SubZoneTextFont = Zone(102), Zone(26)
    _zone = nil
    function wipe(t) for key in pairs(t) do t[key] = nil end return t end
    C_Timer = {
        After = function(delay, fn) table.insert(Mock.timers, { at = Mock.clock + delay, fn = fn }) end,
        NewTicker = function(every, fn)
            local ticker = { at = Mock.clock + every, fn = fn, every = every }
            function ticker:Cancel() self.cancelled = true end
            table.insert(Mock.timers, ticker)
            return ticker
        end,
    }
    function GetTime() return Mock.clock end
    -- (the mock checks every call, so its time counts for less: Mock.pace = 1 measures it as it is)
    function debugprofilestop() return (PyClock and PyClock() or os.clock()) * 1000 * (Mock.pace or 0.05) end
    function CameraZoomIn(by) assert(by) end
    function CameraZoomOut(by) assert(by) end
    function hooksecurefunc(owner, name, hook)
        if type(owner) == "string" then owner, name, hook = _G, owner, name end
        local first = owner[name]
        owner[name] = function(...) first(...) hook(...) end
    end
    UISpecialFrames = {}
    Enum = { TooltipDataType = { Item = 0, Spell = 1, Unit = 2 } }
    Mock.tooltipCalls, Mock.held, Mock.worn, Mock.secretItem = {}, {}, nil, false
    TooltipDataProcessor = { AddTooltipPostCall = function(kind, call)
        assert(kind == Enum.TooltipDataType.Item and type(call) == "function")
        table.insert(Mock.tooltipCalls, call)
    end }
    function IsModifierKeyDown() return next(Mock.held) ~= nil end
    function IsModifiedClick(action) assert(action == "COMPAREITEMS"); return (Mock.held.LSHIFT or Mock.held.RSHIFT) == true end
    GameTooltipHeaderText, GameTooltipText = FontObject(FRIZ, 14, 1, 0.82, 0), FontObject(FRIZ, 12, 1, 0.82, 0)
    for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1",
        "ItemRefShoppingTooltip2" }) do
        local tip = CreateFrame("GameTooltip", name, UIParent)
        tip:SetFrameStrata("TOOLTIP")
        tip:SetScript("OnHide", function(self)
            self:ClearPadding()
            local beside = self == GameTooltip and ShoppingTooltip1 or self == ItemRefTooltip and ItemRefShoppingTooltip1
            if beside then beside:Hide() end
        end)
        if name:find("Shopping") then -- ("Equipped", on a tab over it: outside its own edges)
            tip.CompareHeader = CreateFrame("Frame", nil, tip)
            tip.CompareHeader:SetSize(100, 22)
            tip.CompareHeader:SetPoint("BOTTOMLEFT", tip, "TOPLEFT", 0, -1)
            tip.CompareHeader.Label = tip.CompareHeader:CreateFontString(nil, "ARTWORK")
            tip.CompareHeader.Label:SetFontObject(GameTooltipText)
            tip.CompareHeader.Label:SetText("Equipped")
            tip.CompareHeader.Label:SetPoint("CENTER")
        end
    end
    GameTooltip:SetScript("OnShow", GameTooltip.ClearPadding)
    -- (a link's window compares by itself, with the pointer on it: itemref.lua)
    ItemRefTooltip:SetScript("OnUpdate", function(self, elapsed)
        if Mock.hover ~= self or not (Mock.worn and IsModifiedClick("COMPAREITEMS")) then
            ItemRefShoppingTooltip1:Hide()
            return
        end
        self.due = (self.due or 0.2) - elapsed
        if self.due <= 0 then
            self.due = 0.2
            Compare(self, ItemRefShoppingTooltip1)
        end
    end)
    GameTooltip:SetScript("OnUpdate", function(self, elapsed)
        self.due = (self.due or 0.2) - elapsed
        if self.due <= 0 then
            self.due = 0.2
            if self.owner and self.owner.UpdateTooltip then self.owner:UpdateTooltip() end
        end
    end)
    GameMenuFrame = CreateFrame("Frame", "GameMenuFrame", UIParent)
    GameMenuFrame:Hide()
    EventRegistry = { callbacks = {} }
    function EventRegistry:RegisterCallback(event, fn, owner)
        assert(type(fn) == "function" and owner ~= nil)
        self.callbacks[event] = self.callbacks[event] or {}
        self.callbacks[event][owner] = fn
    end
    function EventRegistry:TriggerEvent(event, ...)
        for owner, fn in pairs(self.callbacks[event] or {}) do fn(owner, ...) end
    end
    -- Mock.addons = { { name, title, notes, loaded } }
    Mock.addons, Mock.disabled = Mock.addons or {}, {}
    C_AddOns = {
        GetNumAddOns = function() return #Mock.addons end,
        GetAddOnInfo = function(index) return unpack(Mock.addons[index], 1, 3) end,
        IsAddOnLoaded = function(index) return Mock.addons[index][4] ~= false end,
        DisableAddOn = function(name) Mock.disabled[name] = true end,
        -- the TOC's own lines, read as the game does
        GetAddOnMetadata = function(name, field)
            if name ~= "BiomeSynergy" then return nil end
            for line in io.lines("BiomeSynergy.toc") do
                local value = line:gsub("\r$", ""):match("^## " .. field .. ": (.+)$")
                if value then return value end
            end
        end,
    }
    WorldMapFrame = nil
    -- Mock.locale: the game's own language (game_texts.lua has its words)
    function GetLocale() return Mock.locale or "enUS" end
    function GetBuildInfo() return "1.60.1", "71542", "Dec 18 2026", 16001 end
    function InCombatLockdown() return Mock.combat end
    Mock.encounter = false -- a boss your group is on
    C_InstanceEncounter = { IsEncounterInProgress = function() return Mock.encounter end }
    Mock.instance = nil -- "party", "raid", "pvp", "arena"
    function IsInInstance() return Mock.instance ~= nil, Mock.instance or "none" end
    Mock.map = 0 -- the game's number for the map you're on: 0 and 1 the continents, each dungeon its own
    function GetInstanceInfo() return Mock.zone, Mock.instance or "none", 1, "Normal", 5, 0, false, Mock.map, 5, nil end
    -- the game's banner at the top (a level, a boss's end): while one shows, the game holds its zone text back
    Mock.toast = nil
    EventToastManagerFrame = { IsCurrentlyToasting = function() return Mock.toast end }
    function issecretvalue(value) return value == Mock.SECRET end
    function GetRealZoneText() return Mock.zone end
    function GetZoneText() return Mock.zone end
    function GetSubZoneText() return Mock.subzone end
    function GetGameTime() return Mock.hour, Mock.minute end
    -- day and night are the game's to say (its minimap's sun and moon ask this): by its clock, or a place's own hour
    Mock.day, Mock.dawn, Mock.dusk = nil, 5 * 60 + 30, 21 * 60
    C_DateAndTime = { IsDayTime = Mock.IsDay }
    function IsSwimming() return Mock.swim end
    function IsSubmerged() return Mock.under end
    -- (Mock.named: every place by the name the game has for it, in its language; else only some have one)
    Mock.named = false
    C_Map = {
        GetMapInfo = function(id)
            local name = Mock.named and Mock.NAMES[GetLocale()].maps[id]
            return name and { name = name } or Mock.maps[id]
        end,
        GetAreaInfo = function(id)
            assert(type(id) == "number")
            return Mock.named and Mock.NAMES[GetLocale()][id] or Mock.areaNames[id] or "Area " .. id
        end,
    }
    function strcmputf8i(one, two)
        one, two = one:lower(), two:lower()
        return one == two and 0 or one < two and -1 or 1
    end
    -- Mock.pvp: whose land it is ("none": nobody's word on it)
    Mock.pvp, Mock.faction = nil, "Alliance"
    C_PvP = { GetZonePVPInfo = function()
        if Mock.pvp == "none" then return nil, false, nil end
        return Mock.pvp or "friendly", false, ({ Alliance = FACTION_ALLIANCE, Horde = FACTION_HORDE })[Mock.faction] or Mock.faction
    end }
    for name, words in pairs(Mock.GAME[GetLocale()]) do
        if name ~= "bends" then _G[name] = words end
    end
    -- Mock.gear[slot] = item id; Mock.items[id] = { name, quality, icon }
    function GetInventoryItemID(unit, slot) assert(unit == "player"); return Mock.gear[slot] end
    function GetInventoryItemLink(_, slot) return Mock.gear[slot] and "item:" .. Mock.gear[slot] or nil end
    function GetInventoryItemTexture(_, slot) return Mock.gear[slot] and 130000 + Mock.gear[slot] or nil end
    -- Mock.tips[item id] = { its tooltip's lines }
    Mock.tips = {}
    local function Tip(itemID)
        local lines = {}
        for index, line in ipairs(Mock.tips[itemID] or {}) do lines[index] = { leftText = line } end
        return { lines = lines }
    end
    C_TooltipInfo = {
        GetInventoryItem = function(unit, slot) return Tip(Mock.gear[slot]) end,
        GetBagItem = function(bag, slot) return Tip(Mock.bags[bag] and Mock.bags[bag][slot]) end,
    }
    -- Mock.bags[bag][slot] = item id; Mock.kinds[item id] = its class (2 weapons, 4 armor; armor if not said)
    Mock.bags, Mock.kinds = {}, {}
    NUM_BAG_SLOTS, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4, 5
    C_Container = {
        GetContainerNumSlots = function(bag) assert(bag >= 0 and bag <= 5) return Mock.bags[bag] and 16 or 0 end,
        GetContainerItemID = function(bag, slot) return Mock.bags[bag] and Mock.bags[bag][slot] end,
    }
    function GetFramerate() return 60 end
    function GetAddOnMemoryUsage() return 900 end
    C_Item = { GetItemInfoInstant = function(id) assert(type(id) == "number") return id, "x", "y", "", 1, Mock.kinds[id] or 4, 0 end, GetItemIconByID = function(id) assert(type(id) == "number"); return id end, RequestLoadItemDataByID = function() end, GetItemInfo = function(link)
        local id = tonumber(tostring(link):match("%d+"))
        local item = Mock.items[id] or { "Item " .. id, 2 }
        return item[1], link, item[2]
    end }
    ITEM_QUALITY_COLORS = { [0] = { r = 0.62, g = 0.62, b = 0.62 }, { r = 1, g = 1, b = 1 }, { r = 0.12, g = 1, b = 0 }, { r = 0, g = 0.44, b = 0.87 },
        { r = 0.64, g = 0.21, b = 0.93 }, { r = 1, g = 0.5, b = 0 } }
    -- buffs are kept secret in a fight, on a boss and in a battleground: asked for one, the game answers nothing
    local function Secret() return Mock.combat or Mock.encounter or Mock.instance == "pvp" or Mock.instance == "arena" end
    C_Secrets = { ShouldSpellAuraBeSecret = function(id) assert(type(id) == "number"); return Secret() end }
    C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
        if Secret() then return end
        return Mock.auras[id] and { spellId = id } or nil
    end }
    function PlaySoundFile(file, channel)
        assert(channel == "SFX" or channel == "Master" or channel == "Ambience", "channel")
        table.insert(Mock.sounds, file)
        return true, #Mock.sounds
    end
    Mock.stopped = {}
    function StopSound(handle, fade) assert(type(handle) == "number" and type(fade) == "number"); Mock.stopped[handle] = true end
    -- the last menu opened: { text, picked, choose }
    MenuUtil = { CreateContextMenu = function(owner, build)
        Mock.menu = {}
        build(owner, { CreateRadio = function(_, text, picked, choose)
            assert(type(text) == "string" and type(picked()) == "boolean")
            table.insert(Mock.menu, { text, picked, choose })
        end })
    end }
    Mock.cursor = { 300, 300 }
    function GetCursorPosition() return Mock.cursor[1], Mock.cursor[2] end
    -- what the game forbids addons in a fight (ADDON_ACTION_BLOCKED)
    local function Allowed(what) if Mock.combat then error("ADDON_ACTION_BLOCKED: " .. what .. " in combat") end end
    function ReloadUI() Allowed("ReloadUI") Mock.reloaded = true end
    function SetUIVisibility(on) Allowed("SetUIVisibility") UIParent:SetShown(on) end
    SettingsPanel = CreateFrame("Frame", "SettingsPanel", UIParent)
    SettingsPanel:SetSize(920, 724)
    SettingsPanel:SetPoint("CENTER")
    SettingsPanel:Hide()
    function HideUIPanel(panel) Allowed("HideUIPanel") panel:Hide() end
    Settings = {
        RegisterCanvasLayoutCategory = function(panel, name)
            panel:SetParent(SettingsPanel)
            return { panel = panel, GetID = function() return name end }
        end,
        RegisterAddOnCategory = function(category) Mock.category = category end,
        OpenToCategory = function(id)
            Allowed("OpenSettingsPanel")
            assert(id == "Biome Synergy")
            local panel = Mock.category.panel
            panel:ClearAllPoints()
            panel:SetPoint("TOPLEFT", SettingsPanel, "TOPLEFT", 216, -72)
            panel:SetPoint("BOTTOMRIGHT", SettingsPanel, "BOTTOMRIGHT", -22, 46)
            panel:Show()
            SettingsPanel:Show()
        end,
    }
end

-- --- running -------------------------------------------------------------------------------------

-- Whether it's day, as the game knows it: by its clock, or by a place's own hour (Mock.day).
function Mock.IsDay()
    local time = Mock.hour * 60 + Mock.minute
    if Mock.day ~= nil then return Mock.day end
    return time >= Mock.dawn and time < Mock.dusk
end

-- A fight starting as the game has it: PLAYER_REGEN_DISABLED first, then the lock on what addons may do.
Mock.asked = {}

-- A text as the client draws it: Russian names are bent as its words ask ("|3-7(name)"), those its list has.
function Mock.Drawn(text)
    local bends = Mock.GAME[GetLocale()].bends or {}
    return (text:gsub("|3%-%d+%((.-)%)", function(name) return bends[name] or name end))
end

function Mock.Fight()
    Mock.Fire("PLAYER_REGEN_DISABLED")
    Mock.combat = true
end

-- The game closing every window, those on its Esc list too: Esc, back from Alt+Z, a loading screen, your death.
function Mock.CloseWindows()
    local found = SettingsPanel:IsShown()
    SettingsPanel:Hide()
    for _, name in pairs(UISpecialFrames) do
        local frame = _G[name]
        if frame and frame:IsShown() then
            frame:Hide()
            found = true
        end
    end
    return found
end

-- A key: who listens to the keyboard hears it, and may keep it (true). While something is typed, nobody else does.
function Mock.Key(key)
    if Mock.focus then return false end
    for index = #Mock.frames, 1, -1 do
        local frame = Mock.frames[index]
        if frame.keyboard and frame:IsVisible() then
            Mock.Run(frame, "OnKeyDown", key)
            if not frame.passes then return true end
        end
    end
    return false
end

-- A button of the gamepad: who listens hears it, and passes it on by answering true (flyoutradial.lua). True: it was kept.
function Mock.Pad(button)
    for index = #Mock.frames, 1, -1 do
        local frame = Mock.frames[index]
        if frame.pad and frame:IsVisible() and not (frame.scripts.OnGamePadButtonDown and frame.scripts.OnGamePadButtonDown(frame, button) == true) then
            return true
        end
    end
    return false
end

-- Its stick, passed on in the same way.
function Mock.Stick(which, x, y)
    for index = #Mock.frames, 1, -1 do
        local frame = Mock.frames[index]
        if frame.stick and frame:IsVisible() and not (frame.scripts.OnGamePadStick and frame.scripts.OnGamePadStick(frame, which, x, y) == true) then
            return true
        end
    end
    return false
end

-- Esc: a listener may keep it; then windows close; with none open, the game's menu opens.
function Mock.Escape()
    if Mock.Key("ESCAPE") then return end
    if not Mock.CloseWindows() then
        GameMenuFrame:SetShown(not GameMenuFrame:IsShown())
    end
end

-- Alt+Z. The game closes every window as the interface comes back, not as it goes (UIParent.lua, Game.lua). `unseen`:
-- before they can be seen again; which of the two it is isn't known, so tests try both.
function Mock.AltZ(unseen)
    if UIParent:IsShown() then
        UIParent:Hide()
        return
    end
    if unseen then Mock.CloseWindows() end
    UIParent:Show()
    if not unseen then Mock.CloseWindows() end
end

-- The clock moves on; the game says so as night falls or day breaks.
function Mock.Clock(hour, minute)
    local day = Mock.IsDay()
    Mock.hour, Mock.minute = hour, minute or 0
    if Mock.IsDay() ~= day then
        Mock.Fire("DIEL_CYCLE_CHANGED", not day)
    end
end

function Mock.Fire(event, ...)
    local list = {}
    for frame in pairs(Mock.events[event] or {}) do list[#list + 1] = frame end
    for _, frame in ipairs(list) do frame.scripts.OnEvent(frame, event, ...) end
end

-- The game's world map, made when it's first opened (Blizzard_WorldMap): its label as AreaLabelDataProvider.lua
-- has it, asked every frame. Mock.under_cursor: the name there.
Mock.maps = { [1414] = { name = "Kalimdor" }, [1415] = { name = "Eastern Kingdoms" }, [1429] = { name = "Elwynn Forest" }, [1452] = { name = "Winterspring" } }
function Mock.OpenMap(mapID, extra)
    if not WorldMapFrame then
        MAP_AREA_LABEL_TYPE = { INVASION = 1, AREA_POI_BANNER = 2, AREA_NAME = 3, POI = 4 }
        WorldMapFrame = CreateFrame("Frame", "WorldMapFrame", UIParent)
        WorldMapFrame:SetSize(700, 470)
        WorldMapFrame:SetPoint("CENTER")
        WorldMapFrame:Hide()
        WorldMapFrame.ScrollContainer = CreateFrame("Frame", nil, WorldMapFrame)
        WorldMapFrame.ScrollContainer:SetAllPoints()
        function WorldMapFrame:GetMapID() return self.mapID end
        local label = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer)
        label:SetSize(400, 128)
        label:SetScale(0.695)
        label:SetFrameStrata("HIGH")
        label:SetPoint("TOP", WorldMapFrame.ScrollContainer, "TOP", 0, -10)
        label.Name = label:CreateFontString(nil, "OVERLAY")
        label.Name:SetFontObject(FontObject("Fonts\\FRIZQT__.TTF", 30, 1, 0.82, 0))
        label.Name:SetPoint("TOP", 0, -20)
        label.Description = label:CreateFontString(nil, "OVERLAY")
        label.Description:SetFontObject(SubZoneTextFont)
        label.Description:SetPoint("TOP", label.Name, "BOTTOM", 0, -10)
        label.labelInfoByType = {}
        function label:EvaluateLabels()
            local best
            for kind = 1, 4 do best = self.labelInfoByType[kind] and self.labelInfoByType[kind].name and self.labelInfoByType[kind] or best end
            -- (Mock.suffix: what an addon adds after the name, as DaylightUI the levels)
            self.Name:SetText(best and (best.name .. (best == self.labelInfoByType[3] and Mock.suffix or "")) or "")
            self.Description:SetText(best and best.description or "")
        end
        label:SetScript("OnUpdate", function(self)
            self.labelInfoByType[3] = self.labelInfoByType[3] or {}
            self.labelInfoByType[3].name, self.labelInfoByType[3].description = Mock.under_cursor, Mock.under_words
            self.labelInfoByType[4] = self.labelInfoByType[4] or {}
            self.labelInfoByType[4].name = Mock.pin
            self:EvaluateLabels()
        end)
        WorldMapFrame.dataProviders = { [{}] = true, [{ Label = label }] = true }
        Mock.label = label
        if extra then extra(label) end
        Mock.Fire("ADDON_LOADED", "Blizzard_WorldMap")
    end
    WorldMapFrame.mapID = mapID
    if not WorldMapFrame:IsShown() then
        WorldMapFrame:Show()
    end
end

-- One frame of the game: the timers that are due, then every visible frame's OnUpdate.
function Mock.Frame(elapsed)
    Mock.clock = Mock.clock + elapsed
    Mock.LayScrolls()
    for index = #Mock.timers, 1, -1 do
        local timer = Mock.timers[index]
        if timer.cancelled then
            table.remove(Mock.timers, index)
        elseif timer.at <= Mock.clock then
            if timer.every then timer.at = timer.at + timer.every else table.remove(Mock.timers, index) end
            timer.fn()
        end
    end
    for _, frame in ipairs(Mock.frames) do
        local script = frame.scripts.OnUpdate
        if script and frame:IsVisible() then script(frame, elapsed) end
    end
end
function Mock.Play(seconds, rate)
    for _ = 1, math.floor(seconds * (rate or 30) + 0.5) do Mock.Frame(1 / (rate or 30)) end
end

function Mock.Travel(zone, subzone)
    Mock.zone, Mock.subzone = zone, subzone or ""
    if MinimapZoneText then MinimapZoneText:SetText(GetMinimapZoneText()) end
    if Mock.location then Mock.location:SetText(Mock.zone) end
    Mock.Fire("ZONE_CHANGED_NEW_AREA")
end

-- Through a loading screen into a dungeon (`kind`, its number, the name the game gives inside), or out of one.
-- `under`: seconds the loading screen stays after the game says you're in.
function Mock.Enter(map, kind, zone, under)
    Mock.Fire("LOADING_SCREEN_ENABLED")
    Mock.map, Mock.instance, Mock.zone, Mock.subzone = map, kind, zone, ""
    if MinimapZoneText then MinimapZoneText:SetText(GetMinimapZoneText()) end
    Mock.CloseWindows()
    Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
    Mock.Fire("ZONE_CHANGED_NEW_AREA")
    if under then Mock.Play(under) end
    Mock.Fire("LOADING_SCREEN_DISABLED")
end

-- A minimap addon as DaylightUI does it: the cluster faded out but shown, its own name on a frame of the minimap,
-- coordinates hung under that name.
function Mock.Daylight()
    MinimapCluster:SetAlpha(0)
    local frame = CreateFrame("Frame", nil, Minimap)
    frame:SetSize(120, 30)
    frame:SetPoint("TOP", Minimap, "TOP", 0, -4)
    Mock.location = frame:CreateFontString(nil, "OVERLAY")
    Mock.location:SetFontObject(GameFontNormal)
    Mock.location:SetPoint("TOP", frame, "TOP", 0, 0)
    Mock.location:SetText(Mock.zone)
    local coords = frame:CreateFontString(nil, "OVERLAY")
    coords:SetFontObject(GameFontNormal)
    coords:SetPoint("TOP", Mock.location, "BOTTOM", 0, -2)
    coords:SetText("45.2, 62.0")
    return frame, coords
end

-- A minimap addon as EllesmereUI does it: the game's name hidden, its own line on a frame of the minimap.
function Mock.Ellesmere()
    MinimapCluster.ZoneTextButton:Hide()
    local bar = CreateFrame("Frame", nil, Minimap)
    bar:SetSize(120, 18)
    bar:SetPoint("TOP", Minimap, "BOTTOM", 0, -2)
    Mock.location = bar:CreateFontString(nil, "OVERLAY")
    Mock.location:SetPoint("CENTER")
    Mock.location:SetFontObject(GameFontNormal)
    Mock.location:SetText(Mock.zone)
    return bar
end

function Mock.Boot(saved, setup)
    Globals()
    if setup then setup() end
    MinimapZoneText:SetFontObject(GameFontNormal)
    MinimapZoneText:SetText(GetMinimapZoneText() or "")
    BiomeSynergyDB = nil
    local BS = {}
    for raw in io.lines("BiomeSynergy.toc") do
        local line = raw:gsub("\r$", "")
        if line ~= "" and not line:find("^#") and line ~= Mock.without then -- (Mock.without: a file the running game doesn't know yet)
            local path = line:gsub("\\", "/")
            assert(loadfile(path))("BiomeSynergy", BS)
            -- every text the addon asks to translate (suite.py: each must be on locale_keys.py's list)
            if BS.L and not Mock.asking then
                Mock.asking = true
                local meta = getmetatable(BS.L)
                local find = meta.__index
                meta.__index = function(self, text)
                    Mock.asked[text] = true
                    return find(self, text)
                end
            end
        end
    end
    Mock.asking = nil
    BiomeSynergyDB = saved -- (as the game has it: what's saved comes after the files have run)
    Mock.Fire("ADDON_LOADED", "BiomeSynergy")
    Mock.Fire("PLAYER_LOGIN")
    Mock.Fire("PLAYER_ENTERING_WORLD", true, false)
    Mock.Fire("LOADING_SCREEN_DISABLED")
    return BS
end
