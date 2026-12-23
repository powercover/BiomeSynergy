local _, BS = ...

-- What a scene is made of (Scene.lua moves it). A part:
--   file      a picture in Media ("WHITE": a plain color)
--   x, y      where it stands: x from the middle, y its foot from the bottom; w, h its size
--   z         0 to 63, back to front
--   want      whether it belongs, from the place (Scene.lua's Read)
--   enter     how it comes: "rise", "grow", "fall", "side"; else it fades in
--   leave     how it goes: "part" (aside, `go` far), "sink", "lift"; else it fades out
--   time, wait, leaveTime, leaveWait   seconds; reach: how far it rises, falls or sinks
--   light     colored by the light: "land", or the sky's "top" and "low"; color: its own color
--   on        lies on another part (by its name): moves with it
--   low       where it is with the sun low (Place.Glow): y further down, size, its color and alpha then
--   depth     how much it drifts as the view wanders; sway, pulse, drift, flow: how it moves at rest
local Scene = BS.Scene

local function Always()
    return true
end

-- --- the wide strip: 900 by 120 --------------------------------------------------------------------

local strip = {
    { file = "WHITE", x = 0, y = 0, w = 900, h = 120, z = 0, light = "top", want = Always, alpha = 0.96 },
    { file = "Horizon", x = 0, y = 0, w = 900, h = 124, z = 1, light = "low", want = Always },
    { file = "Stars", x = 0, y = 26, w = 520, h = 94, z = 2, depth = 0.1, pulse = 0.7, time = 2.6, wait = 0.6, leaveTime = 1.2,
        want = function(look) return look.night and look.open end },
    { file = "Aurora", x = -60, y = 34, w = 620, h = 84, z = 3, add = true, color = { 0.34, 0.86, 0.66 }, alpha = 0.42,
        pulse = 0.5, depth = 0.2, time = 3.2, wait = 1.2, leaveTime = 1,
        want = function(look) return look.night and look.snow and look.open end },
    { file = "Glow", x = 168, y = -14, w = 250, h = 190, z = 4, add = true, color = { 1.0, 0.80, 0.52 }, alpha = 0.42,
        low = { y = 6, size = 1.12, color = { 1.0, 0.57, 0.27 }, alpha = 0.80 },
        enter = "rise", leave = "sink", reach = 90, time = 2.6, wait = 0.3, leaveTime = 1.7,
        want = function(look) return not look.night and look.open and not look.haunted end },
    { file = "Sun", x = 168, y = 48, w = 66, h = 66, z = 5, color = { 1.0, 0.93, 0.76 }, enter = "rise", leave = "sink",
        reach = 90, time = 2.6, wait = 0.3, leaveTime = 1.7, depth = 0.1, low = { y = -26, size = 1.22, color = { 1.0, 0.76, 0.46 } },
        want = function(look) return not look.night and look.open and not look.haunted end },
    { file = "Moon", x = 176, y = 52, w = 56, h = 56, z = 5, enter = "rise", leave = "sink", reach = 90, time = 2.6, wait = 0.8,
        leaveTime = 1.7, depth = 0.1, want = function(look) return look.open and (look.night or look.haunted) end },
    { file = "Cloud", x = -210, y = 72, w = 190, h = 44, z = 6, drift = 3.2, alpha = 0.72, light = "land", time = 2,
        want = function(look) return look.open and not look.volcanic and not look.night end },
    { file = "CloudTwo", x = 120, y = 82, w = 150, h = 34, z = 6, drift = 2.1, alpha = 0.6, light = "land", time = 2.4,
        want = function(look) return look.open and not look.volcanic end },
}

local function Add(part)
    strip[#strip + 1] = part
end

-- The ranges: each half is rock, with snow on its peaks and snow all over lying on it.
for index, range in ipairs({
    { "Far", 205, 570, 122, 0.25, 130, 8, 1.7, 0.0 },
    { "Mid", 268, 590, 118, 0.5, 260, 13, 1.7, 0.25 },
    { "Near", 316, 560, 112, 0.8, 430, 16, 1.6, 0.5 },
}) do
    local name, x, w, h, depth, go, z, time, wait = unpack(range)
    for _, side in ipairs({ { "L", -1 }, { "R", 1 } }) do
        local host = "Peak" .. name .. side[1]
        local function Part(suffix, step, want, extra)
            local part = { file = host .. suffix, x = side[2] * x, y = index == 1 and 6 or 0, w = w, h = h, z = z + step,
                depth = depth, light = "land", want = want, enter = "rise", reach = 34 + index * 14, leave = "part", go = go,
                time = time, wait = wait, leaveTime = 2.7 - index * 0.2, leaveWait = 0.1 }
            for key, value in pairs(extra or {}) do
                part[key] = value
            end
            Add(part)
        end
        -- (bare rock is darker than the light on it: snow has something to change)
        Part("", 0, function(look) return look.peaks end, { name = host, color = { 0.70, 0.67, 0.64 } })
        -- snow settles from the peaks down; it melts from the foot up
        Part("Caps", 1, function(look) return look.peaks and look.snow end,
            { on = host, time = 1.8, wait = 0.5 + index * 0.1, leaveTime = 1.8, leaveWait = 0.9 })
        Part("Snow", 2, function(look) return look.peaks and look.snow end,
            { on = host, time = 2.8, wait = 1.5 + index * 0.15, leaveTime = 1.6, leaveWait = 0 })
    end
end

for _, side in ipairs({ { "L", -1 }, { "R", 1 } }) do
    local letter, way = side[1], side[2]
    Add({ file = "Mesa" .. letter, x = way * 250, y = 0, w = 560, h = 116, z = 13, depth = 0.4, light = "land", enter = "rise",
        leave = "part", go = 240, time = 1.8, leaveTime = 2.3, want = function(look) return look.desert and look.open end })
    Add({ name = "City" .. letter, file = "City" .. letter, x = way * 268, y = 12, w = 330, h = 116, z = 20, depth = 0.5,
        light = "land", enter = "rise", leave = "part", go = 260, time = 1.9, wait = 0.3, leaveTime = 2.2,
        want = function(look) return look.city end })
    Add({ file = "CityLights" .. letter, on = "City" .. letter, x = way * 268, y = 12, w = 330, h = 116, z = 21, depth = 0.5,
        time = 1.6, wait = 1.4, leaveTime = 0.8, pulse = 1.7,
        want = function(look) return look.city and (look.night or look.cave or look.haunted) end })
end
Add({ name = "Volcano", file = "Volcano", x = 196, y = 0, w = 400, h = 118, z = 11, depth = 0.4, light = "land", enter = "rise",
    leave = "part", go = 260, time = 2, wait = 0.2, leaveTime = 2.2,
    want = function(look) return look.volcanic and look.open end })
Add({ file = "VolcanoLava", on = "Volcano", x = 196, y = 0, w = 400, h = 118, z = 12, depth = 0.4, pulse = 1.3, time = 1.6,
    wait = 1.2, want = function(look) return look.volcanic and look.open end })

Add({ file = "Mist", x = 0, y = 14, w = 1000, h = 42, z = 19, flow = 0.012, tiles = 1.6, alpha = 0.34, light = "low", time = 2.2,
    want = function(look) return look.open and (look.mountain or look.forest or look.snow) and not look.haunted end })

-- Somewhere deeper in, something glows.
Add({ file = "Glow", x = -150, y = -34, w = 420, h = 170, z = 4, add = true, color = { 0.24, 0.62, 0.66 }, alpha = 0.55, pulse = 0.5,
    depth = 0.2, time = 2.4, wait = 0.6, leaveTime = 0.9, want = function(look) return look.cave and not look.volcanic end })
Add({ file = "Glow", x = 210, y = -40, w = 360, h = 150, z = 4, add = true, color = { 0.42, 0.40, 0.74 }, alpha = 0.50, pulse = 0.4,
    depth = 0.3, time = 2.4, wait = 0.9, leaveTime = 0.9, want = function(look) return look.cave and not look.volcanic end })
Add({ file = "CaveRoof", x = 0, y = 45, w = 940, h = 70, z = 25, depth = 0.5, light = "land", enter = "fall", leave = "lift",
    reach = 62, time = 1.7, leaveTime = 1.5, want = function(look) return look.cave end })

-- The ground. The new one comes in under your feet before the old one is gone.
for _, ground in ipairs({ "Grass", "Snow", "Sand", "Marsh", "Waste", "Stone", "Ash", "Gloom" }) do
    local word = ground:lower()
    Add({ file = "Ground" .. ground, x = 0, y = 0, w = 960, h = 56, z = 24, depth = 0.9, light = "land", time = 1.0,
        leaveTime = 1.5, leaveWait = 0.5, want = function(look) return look.ground == word end })
end

-- Trees stand to the sides and leave the middle to the words.
local function Tree(file, x, y, h, wait, want, extra)
    local wide = file:find("^Pine") or file == "Cactus" or file == "Kelp"
    local part = { file = file, x = x, y = y, w = wide and h / 2 or h, h = h, z = h > 74 and 30 or 28, depth = h / 80,
        light = "land", enter = "grow", leave = "part", go = 60 + h * 3, time = 1.0, wait = wait, leaveTime = 1.7,
        flip = x > 0, sway = h * 0.012, want = want }
    for key, value in pairs(extra or {}) do
        part[key] = value
    end
    Add(part)
end

local function Oaks(look)
    return look.forest and look.open and not (look.mountain or look.snow or look.haunted or look.city)
end
Tree("Oak", -330, 10, 92, 0.9, Oaks)
Tree("OakTwo", -252, 20, 66, 1.15, Oaks)
Tree("Oak", -186, 25, 46, 1.4, Oaks)
Tree("OakTwo", 342, 9, 94, 1.0, Oaks)
Tree("Oak", 262, 21, 62, 1.25, Oaks)
Tree("OakTwo", 204, 26, 44, 1.5, Oaks)

local function Pines(look)
    return look.open and not look.city and (look.snow or (look.forest and (look.mountain or look.haunted)))
end
for index, spot in ipairs({ { -292, 15, 82, 0.8 }, { -214, 22, 60, 1.05 }, { -386, 6, 104, 1.3 }, { 304, 14, 86, 0.9 },
    { 232, 23, 58, 1.2 }, { 394, 6, 100, 1.4 } }) do
    local file = index % 2 == 0 and "PineTwo" or "Pine"
    local host = "Tree" .. index
    Tree(file, spot[1], spot[2], spot[3], spot[4], Pines, { name = host, sway = spot[3] * 0.006 })
    -- its own snow, a step nearer
    Tree(file .. "Snow", spot[1], spot[2], spot[3], 1.4 + index * 0.12, function(look) return Pines(look) and look.snow end,
        { on = host, sway = spot[3] * 0.006, z = spot[3] > 74 and 31 or 29, enter = "", leave = "", time = 1.8, leaveTime = 1.2 })
end

local function Dead(look)
    return look.open and (look.haunted or (look.waste and not look.desert and not look.forest))
end
Tree("Dead", -344, 6, 100, 0.8, Dead, { sway = 0.4 })
Tree("DeadTwo", -238, 20, 62, 1.1, Dead, { sway = 0.3 })
Tree("DeadTwo", 356, 6, 98, 1.0, Dead, { sway = 0.4 })
Tree("Dead", 250, 20, 60, 1.3, Dead, { sway = 0.3 })

local function Swamp(look)
    return look.marsh and look.open and not look.haunted
end
Tree("Willow", -296, 8, 96, 0.9, Swamp)
Tree("Willow", 300, 10, 88, 1.1, Swamp)

local function Dry(look)
    return look.desert and look.open and not look.city
end
Tree("Cactus", -300, 10, 74, 0.8, Dry, { sway = 0 })
Tree("Cactus", -214, 20, 44, 1.1, Dry, { sway = 0 })
Tree("Cactus", 276, 14, 60, 1.0, Dry, { sway = 0 })

local function Prop(file, x, y, w, h, wait, want, extra)
    local part = { file = file, x = x, y = y, w = w, h = h, z = 33, depth = 1, light = "land", enter = "rise", reach = 26,
        leave = "sink", time = 1.1, wait = wait, leaveTime = 0.9, want = want, flip = x > 0 }
    for key, value in pairs(extra or {}) do
        part[key] = value
    end
    Add(part)
end
Prop("Tufts", -250, 0, 260, 26, 1.0, function(look) return look.ground == "grass" and look.open end)
Prop("Tufts", 262, -1, 260, 24, 1.2, function(look) return look.ground == "grass" and look.open end)
Prop("Reeds", -226, 2, 230, 50, 1.0, function(look) return look.marsh end)
Prop("Reeds", 232, 1, 230, 46, 1.2, function(look) return look.marsh end)
Prop("Graves", -258, 10, 210, 46, 1.2, function(look) return look.haunted and look.open and not look.city end, { z = 27 })
Prop("Graves", 262, 11, 200, 42, 1.4, function(look) return look.haunted and look.open and not look.city end, { z = 27 })
Prop("CaveFloor", 0, 0, 940, 50, 0.3, function(look) return look.cave and not look.city end, { z = 32 })
Prop("Mushrooms", -262, 8, 92, 44, 1.2, function(look) return look.cave and not look.volcanic and not look.city end,
    { light = false, enter = "grow" })
Prop("Mushrooms", 274, 6, 80, 38, 1.4, function(look) return look.cave and not look.volcanic and not look.city end,
    { light = false, enter = "grow" })

Add({ file = "Rays", x = 70, y = 6, w = 640, h = 114, z = 36, add = true, color = { 1.0, 0.86, 0.60 }, alpha = 0.26, pulse = 0.6,
    depth = 0.4, time = 2.4, wait = 1.3, leaveTime = 0.8,
    want = function(look) return look.open and look.forest and not look.night and not look.haunted and not look.snow end })
Add({ file = "Mist", x = 0, y = -4, w = 1000, h = 50, z = 37, flow = -0.018, tiles = 1.5, alpha = 0.40, light = "low", time = 2.4,
    wait = 0.6, want = function(look) return look.haunted or look.marsh end })

-- In the water: what's only seen from below.
Add({ file = "Shafts", x = -30, y = 0, w = 760, h = 120, z = 41, add = true, color = { 0.55, 0.85, 0.92 }, alpha = 0.34,
    pulse = 0.8, depth = 0.6, time = 1.8, wait = 0.8, leaveTime = 0.7, want = function(look) return look.under end })
for index, spot in ipairs({ { -318, 96, 0.9 }, { -248, 66, 1.1 }, { 296, 88, 1.0 }, { 236, 58, 1.3 } }) do
    Add({ file = "Kelp", x = spot[1], y = -4, w = spot[2] / 2, h = spot[2], z = 42, depth = 1, enter = "grow", leave = "sink",
        reach = 40, sway = 4.5, flip = index > 2, time = 1.3, wait = spot[3], leaveTime = 0.8,
        want = function(look) return look.swim end })
end
Add({ file = "Fish", x = -140, y = 24, w = 26, h = 13, z = 43, drift = -13, time = 1.2, wait = 1.2, leaveTime = 0.5, alpha = 0.85,
    want = function(look) return look.swim end })
Add({ file = "Fish", x = 190, y = 38, w = 18, h = 9, z = 43, drift = -9, time = 1.2, wait = 1.5, leaveTime = 0.5, alpha = 0.7,
    want = function(look) return look.swim end })
Add({ file = "Fish", x = 260, y = 13, w = 22, h = 11, z = 43, drift = -11, time = 1.2, wait = 1.7, leaveTime = 0.5, alpha = 0.8,
    want = function(look) return look.swim end })

-- Something alive in the sky.
Add({ file = "Bird", x = -60, y = 92, w = 15, h = 7.5, z = 7, drift = 9, sway = 0, alpha = 0.7, time = 1.4, wait = 1.6,
    want = function(look) return look.open and not look.night and not look.haunted and not look.volcanic end })
Add({ file = "Bird", x = -84, y = 98, w = 11, h = 5.5, z = 7, drift = 9, alpha = 0.6, time = 1.4, wait = 1.8,
    want = function(look) return look.open and not look.night and not look.haunted and not look.volcanic end })
Add({ file = "Bat", x = 60, y = 88, w = 24, h = 12, z = 7, drift = -15, sway = 1.2, alpha = 0.85, time = 1.4, wait = 1.4,
    want = function(look) return look.haunted or (look.cave and not look.city) end })
Add({ file = "BatTwo", x = 118, y = 98, w = 17, h = 8.5, z = 7, drift = -12, sway = 0.9, alpha = 0.7, time = 1.4, wait = 1.7,
    want = function(look) return look.haunted or (look.cave and not look.city) end })

-- --- the minimap button: a round window, 40 by 40 --------------------------------------------------

local mini = {
    { file = "WHITE", x = 0, y = 0, w = 40, h = 40, z = 0, light = "top", want = Always },
    { file = "Horizon", x = 0, y = 0, w = 40, h = 40, z = 1, light = "low", want = Always },
    { file = "Stars", x = 0, y = 14, w = 110, h = 27, z = 2, want = function(look) return look.night and look.open end, time = 2 },
    { file = "Sun", x = 7, y = 21, w = 17, h = 17, z = 5, color = { 1, 0.93, 0.76 }, enter = "rise", leave = "sink", reach = 26,
        low = { y = -5, size = 1.15, color = { 1.0, 0.72, 0.40 } }, time = 2.2, leaveTime = 1.5,
        want = function(look) return look.open and not look.night and not look.haunted end },
    { file = "Moon", x = 7, y = 20, w = 17, h = 17, z = 5, enter = "rise", leave = "sink", reach = 26, time = 2.2, wait = 0.5,
        leaveTime = 1.5, want = function(look) return look.open and (look.night or look.haunted) end },
}

local function Mini(part)
    part.light = part.light == nil and "land" or part.light
    mini[#mini + 1] = part
end

Mini({ name = "MiniL", color = { 0.70, 0.67, 0.64 }, file = "PeakFarL", x = -14, y = 5, w = 84, h = 25, z = 8, enter = "rise",
        reach = 20, leave = "part",
    go = 42, time = 1.6, leaveTime = 1.8, want = function(look) return look.peaks end })
Mini({ file = "PeakFarLSnow", on = "MiniL", x = -14, y = 5, w = 84, h = 25, z = 9, time = 2.2, wait = 0.6,
    want = function(look) return look.peaks and look.snow end })
Mini({ name = "MiniR", color = { 0.70, 0.67, 0.64 }, file = "PeakMidR", x = 24, y = 2, w = 84, h = 24, z = 10, enter = "rise",
        reach = 20, leave = "part",
    go = 54, time = 1.6, wait = 0.2, leaveTime = 1.8, want = function(look) return look.peaks end })
Mini({ file = "PeakMidRSnow", on = "MiniR", x = 24, y = 2, w = 84, h = 24, z = 11, time = 2.2, wait = 0.9,
    want = function(look) return look.peaks and look.snow end })
Mini({ file = "MesaL", x = 6, y = 4, w = 84, h = 24, z = 11, enter = "rise", reach = 20, leave = "part", go = 50, time = 1.6,
    want = function(look) return look.desert and look.open end })
Mini({ name = "MiniV", file = "Volcano", x = 0, y = 4, w = 62, h = 25, z = 12, enter = "rise", reach = 20, leave = "sink",
    time = 1.6, want = function(look) return look.volcanic and look.open end })
Mini({ file = "VolcanoLava", on = "MiniV", x = 0, y = 4, w = 62, h = 25, z = 13, light = false, pulse = 1.3, time = 1.4,
    want = function(look) return look.volcanic and look.open end })
Mini({ name = "MiniC", file = "CityL", x = 9, y = 4, w = 64, h = 32, z = 14, enter = "rise", reach = 24, leave = "sink", time = 1.6,
    want = function(look) return look.city end })
Mini({ file = "CityLightsL", on = "MiniC", x = 9, y = 4, w = 64, h = 32, z = 15, light = false, pulse = 1.7, time = 1.4,
    want = function(look) return look.city and (look.night or look.cave or look.haunted) end })
Mini({ file = "CaveRoof", x = 0, y = 21, w = 280, h = 19, z = 25, enter = "fall", leave = "lift", reach = 20, time = 1.4,
    want = function(look) return look.cave end })
for _, ground in ipairs({ "Grass", "Snow", "Sand", "Marsh", "Waste", "Stone", "Ash", "Gloom" }) do
    local word = ground:lower()
    Mini({ file = "Ground" .. ground, x = 0, y = 0, w = 260, h = 15, z = 24, time = 0.9, leaveTime = 1.4, leaveWait = 0.4,
        want = function(look) return look.ground == word end })
end
local function Sprout(file, x, y, h, wait, want, extra)
    local wide = file:find("^Pine") or file == "Cactus"
    local part = { file = file, x = x, y = y, w = wide and h / 2 or h, h = h, z = 30, enter = "grow", leave = "sink", reach = 24,
        time = 1.0, wait = wait, leaveTime = 0.9, sway = h * 0.012, want = want }
    for key, value in pairs(extra or {}) do
        part[key] = value
    end
    Mini(part)
end
Sprout("Oak", -7, 4, 25, 0.7, Oaks)
Sprout("Pine", -10, 4, 27, 0.7, Pines, { name = "MiniP" })
Sprout("PineSnow", -10, 4, 27, 1.2, function(look) return Pines(look) and look.snow end, { on = "MiniP", z = 31, enter = "",
    leave = "", time = 1.6 })
Sprout("Dead", -6, 3, 29, 0.7, Dead, { sway = 0 })
Sprout("Willow", -5, 4, 27, 0.7, Swamp)
Sprout("Cactus", -8, 5, 22, 0.7, Dry, { sway = 0 })
Sprout("Mushrooms", 2, 4, 14, 0.7, function(look) return look.cave and not look.volcanic and not look.city end,
    { w = 28, light = false })

Scene.PARTS = { strip = strip, mini = mini }

-- Pictures with a small copy (Media/Small, make_media.py's list) for a scene as small as the button: it's always
-- there, and the full ones, made for the card on a 4K screen, would keep ten times the memory for it.
Scene.SMALL = {}
for file in ("CaveRoof PeakFarL PeakFarLSnow PeakMidR PeakMidRSnow MesaL Volcano VolcanoLava CityL CityLightsL GroundGrass "
    .. "GroundSnow GroundSand GroundMarsh GroundWaste GroundStone GroundAsh GroundGloom Stars Sun Moon Oak Pine PineSnow Dead "
    .. "Willow Cactus Mushrooms Wave WaveBack Glow Round"):gmatch("%a+") do
    Scene.SMALL[file] = "Small\\" .. file
end

-- --- weather ---------------------------------------------------------------------------------------

-- vx, vy: how fast it goes (points a second, up is positive); wander, sweep: how it strays; hover:
-- stays about its height instead; twinkle: comes and goes; long: how much wider than high.
Scene.WEATHER = {
    { file = "Flake", count = 34, size = 3.4, color = { 1, 1, 1 }, alpha = 0.9, vx = 7, vy = -15, wander = 0.7, sweep = 9,
        want = function(look) return look.snow and look.open and not look.under end },
    { file = "Leaf", count = 7, size = 6, color = { 1, 0.95, 0.85 }, alpha = 0.85, vx = 14, vy = -9, wander = 1.0, sweep = 14, spin = 0.9,
        want = function(look) return look.forest and look.open and not look.snow and not look.haunted and not look.swim end },
    { file = "Streak", count = 9, size = 3.2, long = 22, color = { 0.98, 0.86, 0.64 }, alpha = 0.34, vx = 74, vy = 0, wander = 0.6,
        sweep = 6, hover = 3, want = function(look) return look.desert and look.open and not look.swim end },
    { file = "Glow", count = 9, size = 3, color = { 0.94, 0.86, 0.70 }, alpha = 0.5, vx = 6, vy = 0, wander = 0.4, sweep = 10, hover = 6,
        twinkle = 0.9, want = function(look) return look.waste and look.open and not look.desert and not look.haunted end },
    { file = "Glow", count = 16, size = 5, add = true, color = { 1.0, 0.56, 0.22 }, alpha = 0.95, vx = 7, vy = 17, wander = 1.1, sweep = 9,
        want = function(look) return look.volcanic and not look.swim end },
    { file = "Glow", count = 11, size = 6, add = true, color = { 0.86, 0.95, 0.46 }, alpha = 0.95, vx = 2, vy = 0, wander = 0.35,
        sweep = 24, hover = 9, twinkle = 1.4,
        want = function(look) return look.night and look.open and (look.forest or look.marsh) and not look.snow and not look.haunted end },
    { file = "Glow", count = 9, size = 8, add = true, color = { 0.56, 0.78, 0.95 }, alpha = 0.55, vx = 2, vy = 0, wander = 0.3, sweep = 26,
        hover = 10, twinkle = 0.8, want = function(look) return look.haunted and not look.swim end },
    { file = "Glow", count = 9, size = 5, add = true, color = { 0.45, 0.90, 0.88 }, alpha = 0.6, vx = 1, vy = 3, wander = 0.4, sweep = 12,
        want = function(look) return look.cave and not look.volcanic and not look.city and not look.swim end },
    { file = "Bubble", count = 12, size = 6, color = { 1, 1, 1 }, alpha = 0.8, vx = 0, vy = 17, wander = 1.6, sweep = 4,
        want = function(look) return look.under end },
}

-- --- light -----------------------------------------------------------------------------------------

-- By day: the sky above, the sky at the horizon, and the light on the land.
local DAY = {
    { "cave", { 0.10, 0.12, 0.16 }, { 0.22, 0.29, 0.34 }, { 0.92, 0.98, 1.10 } },
    { "volcanic", { 0.20, 0.14, 0.14 }, { 0.62, 0.32, 0.19 }, { 0.80, 0.66, 0.60 } },
    { "haunted", { 0.19, 0.23, 0.30 }, { 0.45, 0.49, 0.50 }, { 0.62, 0.68, 0.72 } },
    { "snow", { 0.50, 0.63, 0.78 }, { 0.87, 0.92, 0.96 }, { 0.96, 0.98, 1.00 } },
    { "desert", { 0.52, 0.66, 0.72 }, { 0.95, 0.84, 0.64 }, { 1.00, 0.97, 0.91 } },
    { "marsh", { 0.38, 0.48, 0.47 }, { 0.72, 0.73, 0.58 }, { 0.86, 0.90, 0.84 } },
    { "waste", { 0.52, 0.50, 0.47 }, { 0.86, 0.74, 0.57 }, { 0.96, 0.90, 0.84 } },
    { "forest", { 0.42, 0.60, 0.70 }, { 0.90, 0.86, 0.69 }, { 1.00, 1.00, 0.96 } },
    { "mountain", { 0.44, 0.58, 0.73 }, { 0.84, 0.86, 0.86 }, { 0.98, 0.99, 1.00 } },
    { "city", { 0.42, 0.58, 0.71 }, { 0.90, 0.83, 0.70 }, { 0.98, 0.97, 0.95 } },
}
local PLAIN = { "", { 0.42, 0.58, 0.71 }, { 0.88, 0.84, 0.72 }, { 1, 1, 1 } }

-- With the sun low (look.glow, 0 to 1) the sky goes to violet, the horizon to orange, and the land catches it: the nine
-- numbers it turns to, and how far each goes.
local GOLD = { 0.40, 0.31, 0.44, 1.04, 0.57, 0.22, 1.08, 0.75, 0.48 }
local TAKES = { 0.60, 0.60, 0.60, 0.82, 0.82, 0.82, 0.60, 0.60, 0.60 }

-- The light of a place, into `out`: nine numbers, three colors.
function Scene.Light(look, out)
    local pick = PLAIN
    for _, day in ipairs(DAY) do
        if look[day[1]] then
            pick = day
            break
        end
    end
    local top, low, land = pick[2], pick[3], pick[4]
    if look.night and look.open then
        -- night keeps a little of the day's color
        local red = look.volcanic and 0.20 or 0
        out[1], out[2], out[3] = 0.035 + top[1] * 0.06 + red * 0.3, 0.055 + top[2] * 0.08, 0.13 + top[3] * 0.11
        out[4], out[5], out[6] = 0.11 + low[1] * 0.12 + red, 0.17 + low[2] * 0.13 + red * 0.2, 0.30 + low[3] * 0.14
        out[7], out[8], out[9] = land[1] * 0.45, land[2] * 0.51, land[3] * 0.63
        return
    end
    for index = 1, 3 do
        out[index], out[index + 3], out[index + 6] = top[index], low[index], land[index]
    end
    local glow = (look.glow or 0) * (look.volcanic and 0.5 or 1)
    if glow > 0 then
        for index = 1, 9 do
            out[index] = out[index] + (GOLD[index] - out[index]) * TAKES[index] * glow
        end
    end
end
