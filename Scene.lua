local _, BS = ...

-- The living picture: sky, land, trees, water and weather in layers, from the biomes you're in.
--
-- A scene is made of parts (SceneParts.lua). Each part says when it belongs. What two places share
-- stays where it stands and only the rest moves: snow settles on the mountains you already see; a
-- pass opens between them and trees come up behind it; the sun goes down and the moon comes up.
--
-- What it costs: a texture is made the first time its part is needed, and kept. While a scene is on
-- screen one OnUpdate moves what's in it, making no tables and no strings, and tells the game only what
-- changed enough to see; a hidden scene does nothing, and after a while without it lets its pictures go (Idle).
BS.Scene = {}

local Scene = {}
Scene.__index = Scene

local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local LAYERS = { "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }
local TAU = 2 * math.pi
local LIGHT_TIME = 2.4 -- seconds the light takes to change
local WATER_TIME = 1.8
local STEP, SHADE = 0.05, 0.002 -- less than this can't be seen: in points (a seventh of a pixel on a 4K screen), in opacity
local BLINK = 0.01 -- ... in the opacity of a snowflake or a spark
local IDLE = 300 -- seconds a hidden scene keeps its pictures

local sin, min, max, abs, floor = math.sin, math.min, math.max, math.abs, math.floor

local function Smooth(k)
    return k * k * (3 - 2 * k)
end

-- Grows a little past its size, then settles.
local function Settle(k)
    local r = k - 1
    return 1 + 2.1 * r * r * r + 1.1 * r * r
end

-- Gives a texture its picture: as it's made, or again after its scene let it go. `wrap`: it goes on and on sideways.
local function Load(scene, texture, file, wrap)
    if file == "WHITE" then
        texture:SetTexture(WHITE)
    else
        -- (TRILINEAR: the pictures are made for 4K, and hold smaller sizes for smaller screens)
        file = scene.small and BS.Scene.SMALL[file] or file
        texture:SetTexture(MEDIA .. file, wrap and "REPEAT" or "CLAMP", "CLAMP", "TRILINEAR")
    end
end

-- `z`, 0 to 63: the four draw layers, 16 steps in each.
local function Texture(scene, file, z, wrap)
    local texture = scene.canvas:CreateTexture(nil, LAYERS[floor(z / 16) + 1], nil, z % 16 - 8)
    Load(scene, texture, file, wrap)
    -- held to whole pixels, slow things would move in steps
    if texture.SetSnapToPixelGrid then
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
    end
    texture:AddMaskTexture(scene.mask)
    texture:Hide()
    return texture
end

-- --- parts ---------------------------------------------------------------------------------------

local function Make(scene, part)
    local def = part.def
    local texture = Texture(scene, def.file, def.z, def.flow)
    if def.add then
        texture:SetBlendMode("ADD")
    end
    if def.flip then
        texture:SetTexCoord(1, 0, 0, 1)
    end
    part.texture, part.loaded = texture, true
    part.sway = def.sway and type(texture.SetVertexOffset) == "function"
end

-- A part's texture with its picture in it: made, or given it again.
local function Ready(scene, part)
    if not part.texture then
        Make(scene, part)
    elseif not part.loaded then
        Load(scene, part.texture, part.def.file, part.def.flow)
        part.loaded = true
    end
end

-- A part's color: its own, times the light on the land; or one of the sky's two.
local function Paint(scene, part)
    local def, light = part.def, scene.light
    local kind, color = def.light, def.color
    if kind == "top" then
        part.texture:SetVertexColor(light[1], light[2], light[3])
    elseif kind == "low" then
        part.texture:SetVertexColor(light[4], light[5], light[6])
    else
        local r, g, b = 1, 1, 1
        if color then
            r, g, b = color[1], color[2], color[3]
        end
        if kind == "land" then
            r, g, b = r * light[7], g * light[8], b * light[9]
        elseif def.low then
            local low, k = def.low.color, scene.glow
            r, g, b = r + (low[1] - r) * k, g + (low[2] - g) * k, b + (low[3] - b) * k
        end
        part.texture:SetVertexColor(r, g, b)
    end
end

-- Where a part comes in from: x, y and size, against its place.
local function From(def)
    local way = def.enter
    if way == "rise" then
        return 0, -(def.reach or 60), 0.94
    elseif way == "grow" then
        return 0, -def.h * 0.08, 0.35
    elseif way == "fall" then
        return 0, def.reach or 50, 1
    elseif way == "side" then
        return (def.x < 0 and -1 or 1) * (def.reach or 90), 0, 1
    end
    return 0, 0, 1
end

-- Where it leaves to. "part": the way opens; the nearer it stands, the farther and larger it goes by.
local function Away(def)
    local way = def.leave
    if way == "part" then
        return (def.x < 0 and -1 or 1) * def.go, -def.go * 0.05, 1 + def.go / 800
    elseif way == "sink" then
        return 0, -(def.reach or 60), 1
    elseif way == "lift" then
        return 0, def.reach or 50, 1
    end
    return 0, 0, 1
end

local function Put(part, x, y, size, alpha)
    part.ox, part.oy, part.os, part.oa = x, y, size, alpha
    part.moving = false
end

local function Send(part, x, y, size, alpha, time, wait)
    part.fx, part.fy, part.fs, part.fa = part.ox, part.oy, part.os, part.oa
    part.tx, part.ty, part.ts, part.ta = x, y, size, alpha
    part.clock, part.time, part.wait, part.moving = 0, time, wait, true
end

local function Leave(part)
    part.shown, part.riding = false, false
    part.texture:Hide()
end

local function Turn(scene, part, want, instant)
    local def, host = part.def, part.host
    part.want = want
    if want then
        Ready(scene, part)
        local fresh = not part.shown
        part.riding = false
        if instant or (host and not host.settled) then
            -- (on something that's only now coming in, it comes with it)
            Put(part, 0, 0, 1, 1)
        else
            if fresh then
                local x, y, size = From(def)
                Put(part, x, y, size, 0)
            end
            Send(part, 0, 0, 1, 1, def.time or 1.4, def.wait or 0)
        end
        if fresh then
            part.shown, part.px, part.ps, part.pa = true, nil, nil, nil
            Paint(scene, part)
            part.texture:Show()
        end
    elseif part.shown then
        if instant then
            Leave(part)
        elseif host and not host.want then
            part.riding = true -- what it lies on is leaving: it goes along as it is
        else
            part.riding = false
            local x, y, size = Away(def)
            Send(part, x, y, size, 0, def.leaveTime or def.time or 1.2, def.leaveWait or 0)
        end
    end
end

-- One frame of a part's way in or out.
local function Advance(part, dt)
    if part.wait > 0 then
        part.wait = part.wait - dt
        return
    end
    part.clock = part.clock + dt
    local k = min(1, part.clock / part.time)
    local e = part.want and part.def.enter == "grow" and Settle(k) or Smooth(k)
    -- seen early on the way in, and until late on the way out
    local a = part.want and min(1, k * 1.7) or max(0, (k - 0.3) / 0.7)
    part.ox = part.fx + (part.tx - part.fx) * e
    part.oy = part.fy + (part.ty - part.fy) * e
    part.os = part.fs + (part.ts - part.fs) * e
    part.oa = part.fa + (part.ta - part.fa) * Smooth(a)
    if k >= 1 then
        part.moving = false
    end
end

local function StepPart(scene, part, dt)
    local def, host = part.def, part.host
    if part.moving then
        Advance(part, dt)
    end
    if not part.want and (part.riding and not host.shown or not part.riding and not part.moving) then
        Leave(part)
        return
    end
    local texture, time = part.texture, scene.time
    local ox, oy, size, alpha = part.ox, part.oy, part.os, part.oa
    if host then
        ox, oy, size, alpha = host.ox, host.oy, host.os, alpha * host.oa
    end
    local still = def.alpha or 1
    if def.low then
        -- the sun, and its light at the horizon, by the hour
        local low, k = def.low, scene.glow
        oy, size, still = oy + low.y * k, size * (1 + (low.size - 1) * k), still + ((low.alpha or still) - still) * k
    end
    alpha = alpha * still
    if def.pulse then
        alpha = alpha * (0.78 + 0.22 * sin(time * def.pulse + def.x))
    end
    local x, y = def.x * scene.spread + ox + scene.camera * (def.depth or 0), def.y + oy
    if def.drift then
        -- across the sky and round again
        local span = scene.width + part.w
        x = (def.x * scene.spread + time * def.drift + span / 2) % span - span / 2
    end
    if not part.px or abs(x - part.px) > STEP or abs(y - part.py) > STEP then
        part.px, part.py = x, y
        texture:SetPoint("BOTTOM", scene.canvas, "BOTTOM", x, y)
    end
    if part.ps ~= size then
        part.ps = size
        texture:SetSize(part.w * size, def.h * size)
    end
    if not part.pa or abs(alpha - part.pa) > SHADE then
        part.pa = alpha
        texture:SetAlpha(alpha)
    end
    if def.flow then
        local left = (time * def.flow) % 1
        texture:SetTexCoord(left, left + (def.tiles or 1), 0, 1)
    end
    if part.sway then
        local bend = (sin(time * 1.1 + def.x * 0.05) + 0.3 * sin(time * 2.3 + def.x)) * def.sway
        if not part.bend or abs(bend - part.bend) > STEP then
            part.bend = bend
            texture:SetVertexOffset(1, bend, 0)
            texture:SetVertexOffset(3, bend, 0)
        end
    end
end

-- --- weather -------------------------------------------------------------------------------------

-- A sort of weather: { its bits' textures; a, b, c: each one's chance; x, y, seen: what the game was last told; count:
-- how many are in use }.
local function MakeWeather(scene, sort)
    local def = sort.def
    sort.count = max(2, floor(def.count * scene.density + 0.5))
    if not sort.a then
        sort.a, sort.b, sort.c, sort.x, sort.y, sort.seen = {}, {}, {}, {}, {}, {}
    end
    for index = #sort + 1, sort.count do
        local texture = Texture(scene, def.file, 50)
        if def.add then
            texture:SetBlendMode("ADD")
        end
        -- even steps and a little chance: never in clumps, never in rows
        sort.a[index] = (index * 0.618034 + math.random() * 0.05) % 1
        sort.b[index] = (index * 0.754878 + math.random() * 0.05) % 1
        sort.c[index] = (index * 0.324718 + math.random() * 0.3) % 1
        local size = def.size * (0.55 + 0.75 * sort.c[index]) * scene.grain
        texture:SetSize(size * (def.long or 1), size)
        texture:SetVertexColor(def.color[1], def.color[2], def.color[3])
        sort[index] = texture
    end
    if sort.loaded == nil then
        sort.loaded = true -- (more of it, made while the rest is let go: ReadyWeather sees to all of it)
    end
end

local function ReadyWeather(scene, sort)
    if not sort.count then
        MakeWeather(scene, sort)
    elseif not sort.loaded then
        for index = 1, #sort do
            Load(scene, sort[index], sort.def.file)
        end
        sort.loaded = true
    end
end

local function ShowWeather(sort, shown)
    sort.shown = shown
    for index = 1, sort.count do
        sort[index]:SetShown(shown)
    end
end

-- Each bit of weather is where a formula puts it at this moment: there's nothing to keep or add up.
local function StepWeather(scene, sort, dt)
    local def = sort.def
    if sort.want and sort.power < 1 then
        sort.power = min(1, sort.power + dt / 2)
    elseif not sort.want then
        sort.power = sort.power - dt / 1.1
        if sort.power <= 0 then
            sort.power = 0
            ShowWeather(sort, false)
            return
        end
    end
    local time, width, height, canvas = scene.time, scene.width, scene.height, scene.canvas
    local power = sort.power * def.alpha
    for index = 1, sort.count do
        local texture, a, b, c = sort[index], sort.a[index], sort.b[index], sort.c[index]
        local x = (a * width + time * def.vx * (0.6 + 0.8 * b) + sin(time * def.wander + c * TAU) * def.sweep) % width
        local rise = (b + time * def.vy * (0.6 + 0.8 * c) / height) % 1
        local y, alpha = rise * height, power
        if def.hover then
            y = (0.10 + 0.55 * b) * height + sin(time * 0.9 + a * TAU) * def.hover
        end
        if def.twinkle then
            alpha = alpha * (0.5 + 0.5 * sin(time * def.twinkle * (0.6 + a) + b * TAU))
        elseif def.vy ~= 0 then
            alpha = alpha * min(1, rise * 6, (1 - rise) * 6) -- softly in and out at both ends
        end
        local px = sort.x[index]
        if not px or abs(x - px) > STEP or abs(y - sort.y[index]) > STEP then
            sort.x[index], sort.y[index] = x, y
            texture:SetPoint("CENTER", canvas, "BOTTOMLEFT", x, y)
        end
        local seen = sort.seen[index]
        if not seen or abs(alpha - seen) > BLINK then
            sort.seen[index] = alpha
            texture:SetAlpha(alpha)
        end
        if def.spin then
            texture:SetRotation(time * def.spin * (0.5 + a) + c * TAU)
        end
    end
end

-- --- water ---------------------------------------------------------------------------------------

local WAVE_H, DEEP = 24, 8 -- the crest's height, and how many of it the water's picture is tall

local function ReadyWater(scene)
    local water, grain = scene.water, scene.grain
    if water.loaded then
        return
    end
    water.loaded = true
    if water.wave then
        Load(scene, water.back, "WaveBack", true)
        Load(scene, water.wave, "Wave", true)
        return
    end
    water.back = Texture(scene, "WaveBack", 39, true)
    water.back:SetSize(scene.width, WAVE_H * grain)
    water.back:SetAlpha(0.6)
    water.wave = Texture(scene, "Wave", 40, true)
    water.wave:SetSize(scene.width, WAVE_H * DEEP * grain)
end

local function ShowWater(water, shown)
    water.shown = shown
    water.back:SetShown(shown)
    water.wave:SetShown(shown)
end

-- The surface rises over the scene as you go in, and drains as you come out.
local function StepWater(scene, dt)
    local water, time = scene.water, scene.time
    if water.clock < WATER_TIME then
        water.clock = min(WATER_TIME, water.clock + dt)
        water.level = water.from + (water.to - water.from) * Smooth(water.clock / WATER_TIME)
    end
    if water.level <= 0.5 and water.to == 0 then
        ShowWater(water, false)
        return
    end
    local crest = WAVE_H * scene.grain
    local lift = water.level + sin(time * 1.3) * 1.1 * scene.grain
    water.wave:SetPoint("BOTTOM", scene.canvas, "BOTTOM", 0, lift - crest * (DEEP - 1))
    water.back:SetPoint("BOTTOM", scene.canvas, "BOTTOM", 0, lift + crest * 0.14)
    local flow = (time * 0.035) % 1
    water.wave:SetTexCoord(flow, flow + scene.width / (512 * scene.grain), 0, 1)
    flow = 1 - (time * 0.022) % 1
    water.back:SetTexCoord(flow, flow + scene.width / (430 * scene.grain), 0, 1)
end

local function SetWater(scene, amount, instant)
    local water = scene.water
    local goal = amount == 2 and scene.height * 1.3 or amount == 1 and scene.height * 0.46 or 0
    if water.to == goal then
        return
    end
    ReadyWater(scene)
    water.from, water.to, water.clock = water.level, goal, 0
    if instant then
        water.level, water.clock = goal, WATER_TIME
    end
    ShowWater(water, true)
end

-- --- the scene -----------------------------------------------------------------------------------

-- What the parts ask about a place, worked out once a change.
local function Read(look, biomes, night, water, glow)
    for _, biome in ipairs(BS.Place.BIOMES) do
        look[biome] = biomes[biome] and true or false
    end
    look.night, look.swim, look.under = night and true or false, water > 0, water == 2
    look.open = not look.cave
    look.glow = look.open and not look.night and not look.haunted and glow or 0
    -- a desert's mountains are its mesas
    look.peaks = look.mountain and not look.desert and look.open
    local ground = "grass"
    if look.snow then
        ground = "snow"
    elseif look.volcanic then
        ground = "ash"
    elseif look.cave then
        ground = look.marsh and "marsh" or "stone"
    elseif look.desert then
        ground = "sand"
    elseif look.city and not look.haunted then
        ground = "stone"
    elseif look.marsh then
        ground = "marsh"
    elseif look.haunted then
        ground = "gloom"
    elseif look.waste then
        ground = "waste"
    end
    look.ground = ground
end

local function PaintAll(scene)
    for _, part in ipairs(scene.parts) do
        if part.shown and (part.def.light or part.def.low) then
            Paint(scene, part)
        end
    end
end

-- Makes what this place will need, before it's shown: in a job, a few pictures a frame.
function Scene:Prepare(biomes, night, water)
    local look = {}
    Read(look, biomes, night, water or 0)
    for _, part in ipairs(self.parts) do
        if not part.loaded and part.def.want(look) then
            Ready(self, part)
            BS.Queue.Rest()
        end
    end
    for _, sort in ipairs(self.weather) do
        if not sort.loaded and sort.def.want(look) then
            ReadyWeather(self, sort)
            BS.Queue.Rest()
        end
    end
    if (water or 0) > 0 then
        ReadyWater(self)
    end
end

-- Its owner is hidden, maybe for long (a raid, an evening in a city): after a while its pictures are let go, tens of
-- megabytes of them. What it showed stays set up, and gets its pictures back as the scene is used again (Wake).
function Scene:Idle()
    self:Halt()
    self.rests = (self.rests or 0) + 1
    local mine = self.rests
    C_Timer.After(IDLE, function()
        if mine ~= self.rests then
            return
        end
        self.empty = true
        for _, part in ipairs(self.parts) do
            if part.loaded then
                part.texture:SetTexture(nil)
                part.loaded = false
            end
        end
        for _, sort in ipairs(self.weather) do
            if sort.loaded then
                for index = 1, #sort do
                    sort[index]:SetTexture(nil)
                end
                sort.loaded = false
            end
        end
        if self.water.loaded then
            self.water.back:SetTexture(nil)
            self.water.wave:SetTexture(nil)
            self.water.loaded = false
        end
    end)
end

-- In use again: what it still shows has its pictures.
local function Wake(scene)
    scene.rests = (scene.rests or 0) + 1
    if not scene.empty then
        return
    end
    scene.empty = false
    for _, part in ipairs(scene.parts) do
        if part.shown then
            Ready(scene, part)
        end
    end
    for _, sort in ipairs(scene.weather) do
        if sort.shown then
            ReadyWeather(scene, sort)
        end
    end
    if scene.water.shown then
        ReadyWater(scene)
    end
end

-- Turns the scene into this place, over a couple of seconds; `instant`: at once. `glow`: how low the sun stands (Place.Glow).
function Scene:SetLook(biomes, night, water, instant, glow)
    Wake(self)
    water = water or 0
    local sun = self.look.open and not self.look.night
    for _, part in ipairs(self.parts) do
        sun = sun or part.def.low and part.shown -- (night was called for, and it's still on its way down)
    end
    Read(self.look, biomes, night, water, glow)
    -- (the sun goes down from where it stands, and comes up where it belongs)
    if self.look.open and not self.look.night then
        self.glowTo = self.look.glow
        self.glowFrom = sun and not instant and self.glow or self.glowTo
        self.glow = self.glowFrom
    else
        self.glowFrom, self.glowTo = self.glow, self.glow
    end
    for _, part in ipairs(self.parts) do
        part.settled = part.shown and part.want
    end
    for _, part in ipairs(self.parts) do
        local want = part.def.want(self.look) and true or false
        -- (snow that was riding away on a mountain, and the mountain is wanted again: the snow leaves by itself)
        if want ~= part.want or part.riding and part.host.want then
            Turn(self, part, want, instant)
        end
    end
    for _, sort in ipairs(self.weather) do
        sort.want = sort.def.want(self.look) and true or false
        if sort.want then
            ReadyWeather(self, sort)
            if not sort.shown then
                ShowWeather(sort, true)
            end
        end
        if instant then
            sort.power = sort.want and 1 or 0
        end
    end
    SetWater(self, water, instant)
    local light, from = self.light, self.lightFrom
    for index = 1, 9 do
        from[index] = light[index]
    end
    BS.Scene.Light(self.look, self.lightTo)
    self.lightClock = 0
    if instant then
        self.lightClock = LIGHT_TIME
        for index = 1, 9 do
            light[index] = self.lightTo[index]
        end
        PaintAll(self)
        self:Step(0)
    end
end

function Scene:Step(dt)
    self.time = self.time + dt
    self.camera = sin(self.time * 0.16) * self.sweep
    if self.lightClock < LIGHT_TIME then
        self.lightClock = min(LIGHT_TIME, self.lightClock + dt)
        local k = Smooth(self.lightClock / LIGHT_TIME)
        local light, from, to = self.light, self.lightFrom, self.lightTo
        for index = 1, 9 do
            light[index] = from[index] + (to[index] - from[index]) * k
        end
        self.glow = self.glowFrom + (self.glowTo - self.glowFrom) * k
        PaintAll(self)
    end
    -- (what others lie on stands before them in the list: it has moved by now)
    for index = 1, #self.parts do
        local part = self.parts[index]
        if part.shown then
            StepPart(self, part, dt)
        end
    end
    for index = 1, #self.weather do
        local sort = self.weather[index]
        if sort.shown then
            StepWeather(self, sort, dt)
        end
    end
    if self.water.shown then
        StepWater(self, dt)
    end
end

-- Moves while it's on screen, `rate` frames a second at most, however many the game draws.
function Scene:Run(rate)
    Wake(self)
    local gap, due, since = 1 / rate, 0, 0
    BS.Utils.Loop(self.canvas, "picture", function(_, elapsed)
        due, since = due + elapsed, since + elapsed
        if due >= gap then
            due = due % gap -- (what's left counts for the next one: on any screen it comes to `rate`)
            self:Step(min(since, 0.1))
            since = 0
        end
    end)
end

-- More weather or less, from now on. What was made for more is kept.
function Scene:SetDensity(density)
    if density == self.density then
        return
    end
    self.density = density
    for _, sort in ipairs(self.weather) do
        if sort.count then
            local shown = sort.shown
            ShowWeather(sort, false)
            MakeWeather(self, sort)
            ShowWeather(sort, shown)
        end
    end
end

-- How wide each part is: ranges, ground and sky stretch with the scene, trees and towers never do.
local function Stretch(scene, stretch)
    for _, part in ipairs(scene.parts) do
        part.w = part.def.w * (part.def.w >= 500 and stretch or 1)
        part.px, part.ps = nil, nil
    end
end

-- Another width. `stretch`: how much wider the land in it gets and how much farther apart it all
-- stands (none: it stays as it is, and more or less of it shows); `spread`: how far apart, where that's another measure.
function Scene:Resize(width, stretch, spread)
    if math.abs(width - self.width) < 1 then
        return
    end
    self.width = width
    self.canvas:SetWidth(width)
    if stretch then
        self.spread = spread or stretch
        Stretch(self, stretch)
    end
    local water = self.water
    if water.wave then
        water.back:SetWidth(width)
        water.wave:SetWidth(width)
    end
end

function Scene:Halt()
    self.canvas:SetScript("OnUpdate", nil)
end

-- options: width, height; mask (a picture in Media); parts ("strip", or "mini" for the button);
-- density (how much weather); spread (how far apart parts stand); grain (how large small things
-- are); sweep (how far the view wanders); small (it's as small as the button: small pictures do).
function BS.Scene.New(parent, options)
    local scene = setmetatable({
        width = options.width, height = options.height, spread = options.spread or 1, density = options.density or 1,
        grain = options.grain or 1, sweep = options.sweep or 5, small = options.small,
        time = math.random() * 40, camera = 0, look = {}, parts = {},
        glow = 0, glowFrom = 0, glowTo = 0, weather = {},
        light = { 0.4, 0.5, 0.6, 0.8, 0.8, 0.8, 1, 1, 1 }, lightFrom = {}, lightTo = {}, lightClock = LIGHT_TIME,
        water = { level = 0, from = 0, to = 0, clock = WATER_TIME, shown = false },
    }, Scene)
    local canvas = CreateFrame("Frame", nil, parent)
    canvas:SetSize(options.width, options.height)
    scene.canvas = canvas
    scene.mask = canvas:CreateMaskTexture()
    scene.mask:SetTexture(MEDIA .. (options.small and BS.Scene.SMALL[options.mask] or options.mask), "CLAMPTOBLACKADDITIVE",
        "CLAMPTOBLACKADDITIVE", "TRILINEAR")
    scene.mask:SetAllPoints(canvas)
    local byName = {}
    for index, def in ipairs(BS.Scene.PARTS[options.parts or "strip"]) do
        local part = { def = def, ox = 0, oy = 0, os = 1, oa = 0, want = false, shown = false, moving = false }
        if def.name then
            byName[def.name] = part
        end
        part.host = def.on and byName[def.on]
        scene.parts[index] = part
    end
    Stretch(scene, 1)
    for index, def in ipairs(BS.Scene.WEATHER) do
        scene.weather[index] = { def = def, power = 0, want = false, shown = false }
    end
    return scene
end
