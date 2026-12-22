local _, BS = ...

-- A short sound for each kind of place, for night, day and water, and for gear that wakes. Which one goes
-- with what is the player's choice; what they haven't touched isn't saved, and has its own.
BS.Sound = {}

local Sound = BS.Sound
local Utils = BS.Utils

local FOLDER = "Interface\\AddOns\\BiomeSynergy\\Media\\Sound\\"
local FADE = 700 -- milliseconds, for one that's cut off by the next

-- What can have a sound, and the one it has of its own (Media/Sound).
Sound.THINGS = {
    { "forest", "Forest" }, { "mountain", "Mountains" }, { "snow", "Snow" }, { "desert", "Desert" }, { "waste", "Wasteland" },
    { "marsh", "Marsh" }, { "haunted", "Haunted" }, { "cave", "Cave" }, { "volcanic", "Volcano" }, { "city", "City" },
    { "night", "Nightfall" }, { "day", "Daybreak" }, { "water", "IntoWater" }, { "land", "BackOnLand" }, { "gear", "Chime" },
}
-- Every sound there is, and its name.
Sound.LIST = {
    { "Chime", "Chime" }, { "Harp", "Harp" }, { "Bell", "Deep bell" }, { "Crystals", "Crystals" },
    { "Forest", "Birds and a flute" }, { "Mountains", "Wind and a far horn" }, { "Snow", "Ice bells" }, { "Desert", "Reed over the sand" },
    { "Wasteland", "Hollow wind" }, { "Marsh", "Frogs and bubbles" }, { "Haunted", "Ghostly voices" }, { "Cave", "Drops in the dark" },
    { "Volcano", "Rumble and embers" }, { "City", "Town bells" }, { "Nightfall", "Owl and crickets" }, { "Daybreak", "Morning harp" },
    { "IntoWater", "Under the surface" }, { "BackOnLand", "Out of the water" },
}
Sound.CHANNELS = { { "SFX", "Effects" }, { "Ambience", "Ambience" }, { "Master", "Master" } }

local own, names = {}, {}
for _, thing in ipairs(Sound.THINGS) do
    own[thing[1]] = thing[2]
end
for _, item in ipairs(Sound.LIST) do
    names[item[1]] = item[2]
end

-- A place of several biomes sounds like the one you'd notice first.
local FIRST = { "haunted", "volcanic", "cave", "city", "snow", "desert", "marsh", "waste", "mountain", "forest" }

function Sound.OfPlace(biomes)
    for _, biome in ipairs(FIRST) do
        if biomes[biome] then
            return biome
        end
    end
end

-- The sound a thing has now: a file's name, or "none".
function Sound.Of(thing)
    local choice = BiomeSynergyDB.sounds[thing]
    if choice == "none" or names[choice] then
        return choice
    end
    return own[thing]
end

function Sound.Name(file)
    return BS.L[names[file] or "None"]
end

function Sound.Choose(thing, file)
    BiomeSynergyDB.sounds[thing] = file ~= own[thing] and file or nil
end

local playing -- the last place's, by the game's number for it

local function Start(file)
    if file == "none" then
        return nil
    end
    local _, handle = Utils.Call(PlaySoundFile, FOLDER .. file .. ".ogg", BiomeSynergyDB.soundChannel or "SFX")
    return Utils.IsUsableNumber(handle) and handle or nil
end

function Sound.Stop()
    if playing then
        Utils.Call(StopSound, playing, FADE)
        playing = nil
    end
end

-- Gear sounds over its place; one place's sound gives way to the next one's.
function Sound.Play(thing)
    if BiomeSynergyDB.sound == false or not thing then
        return
    end
    if thing == "gear" then
        Start(Sound.Of(thing))
    else
        Sound.Stop()
        playing = Start(Sound.Of(thing))
    end
end

-- From the settings: one at a time, whatever it's for.
function Sound.Try(file)
    Sound.Stop()
    playing = Start(file)
end
