local _, BS = ...

-- The cinema: black bars above and below the world, and the whole interface faded. The zone card asks for it as long as it
-- shows (Card.lua), and a flight for its whole length (scenic flights, off at first).
BS.Cinema = {}

local Cinema = BS.Cinema
local Utils = BS.Utils
local max, min = math.max, math.min
local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"

local alone = false -- the interface may be faded now: the card and the bars don't follow it
local cardBars, cardFade = 0, 0 -- how far the card calls for each, from 0 to 1
local flight = 0 -- how far a flight does
local runner, ears -- a flight's frames: its loop, and what hears the keys

local function DB()
    return BiomeSynergyDB
end

local function Ease(k)
    k = max(0, min(1, k))
    return k * k * (3 - 2 * k)
end

-- --- the bars ------------------------------------------------------------------------------------

-- As in a wide film (2.39 to 1, times the bars' size; on a screen that wide already, thin ones). Their inner edges melt
-- into the world, a hairline in the place's color along them. Over a faded interface they stand before it, and the card before
-- them. A whole one they'd cover: they stand behind it, under every window, and only the world goes dark.
local RATIO, THINNEST, MELT = 2.39, 0.06, 26
local bars, barsAt, sizeAt, redAt, greenAt = nil, 0, 0, 0, 0
local before = false -- where they stand

local function Edge(top)
    local edge = {}
    edge.solid = Utils.Pixel(bars, "BACKGROUND", 0, 0, 0, 1)
    edge.melt = bars:CreateTexture(nil, "BACKGROUND")
    edge.melt:SetTexture(MEDIA .. "Horizon")
    edge.melt:SetVertexColor(0, 0, 0, 1)
    edge.line = bars:CreateTexture(nil, "BORDER")
    edge.line:SetTexture(MEDIA .. "Rule")
    edge.line:SetBlendMode("ADD")
    local side = top and "TOP" or "BOTTOM"
    edge.solid:SetPoint(side .. "LEFT")
    edge.solid:SetPoint(side .. "RIGHT")
    -- Horizon is dark at its foot: the right way up under the top bar, turned over above the bottom one
    if top then
        edge.melt:SetTexCoord(0, 1, 1, 0)
        edge.melt:SetPoint("TOPLEFT", edge.solid, "BOTTOMLEFT")
        edge.melt:SetPoint("TOPRIGHT", edge.solid, "BOTTOMRIGHT")
        edge.line:SetPoint("CENTER", edge.solid, "BOTTOM", 0, 0)
    else
        edge.melt:SetPoint("BOTTOMLEFT", edge.solid, "TOPLEFT")
        edge.melt:SetPoint("BOTTOMRIGHT", edge.solid, "TOPRIGHT")
        edge.line:SetPoint("CENTER", edge.solid, "TOP", 0, 0)
    end
    return edge
end

-- `k`: how far they're in; `over`: before the interface; `size`: their height, by a wide film's.
local function Draw(k, over, size)
    if k <= 0 and barsAt == 0 then
        return
    end
    if over ~= before then
        before = over
        if bars then
            bars:SetFrameStrata(over and "FULLSCREEN" or "BACKGROUND")
        end
        BS.Card.Raise(over)
    end
    local color = Utils.AccentColor()
    if k == barsAt and size == sizeAt and color[1] == redAt and color[2] == greenAt then
        return
    end
    barsAt, sizeAt, redAt, greenAt = max(0, k), size, color[1], color[2]
    if not bars then
        bars = CreateFrame("Frame", nil, UIParent)
        bars:SetAllPoints()
        bars:SetFrameStrata(before and "FULLSCREEN" or "BACKGROUND")
        bars:SetFrameLevel(0)
        bars:EnableMouse(false)
        bars:SetIgnoreParentAlpha(alone)
        bars.edges = { Edge(true), Edge(false) }
    end
    if k <= 0 then
        bars:Hide()
        return
    end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local tall = max(height * THINNEST, (height - width / RATIO) / 2) * size * k
    for index = 1, 2 do
        local edge = bars.edges[index]
        edge.solid:SetHeight(max(0.5, tall - MELT * k))
        edge.melt:SetHeight(max(0.5, MELT * k))
        edge.line:SetSize(width * 0.62, 10)
        edge.line:SetVertexColor(color[1], color[2], color[3], 0.30 * k)
    end
    bars:Show()
end

-- --- the interface -------------------------------------------------------------------------------

-- It fades to a see-through level (uiFade, a quarter at first). Only faded, never hidden: open windows stay open and work.
local hidden, uiAlpha, ours = 0, 1, 1 -- how much is gone; its own level, and the one we gave it last
local lift, liftAt, resting = 0, 0, 0 -- the pointer rests on it, over a card
local whole = 1 -- ... it's wanted whole, in a flight

-- `on`: it may be faded for now; `depth`: how much of it is gone.
local function Dim(on, depth)
    if alone ~= on then
        alone = on
        if on then
            local now = UIParent:GetAlpha()
            uiAlpha = Utils.IsUsableNumber(now) and now or 1 -- (as it was: another addon's own fading kept)
            ours = uiAlpha
        end
        BS.Card.Alone(on)
        if bars then
            bars:SetIgnoreParentAlpha(on)
        end
    end
    if depth ~= hidden then
        hidden = depth
        -- (another addon has taken it over meanwhile: then it's that one's to give back)
        local now = UIParent:GetAlpha()
        local taken = Utils.IsUsableNumber(now) and math.abs(now - ours) > 0.02
        ours = uiAlpha * (1 - depth)
        if not taken then
            UIParent:SetAlpha(ours)
        end
    end
end

local function Apply()
    if flight == 0 and cardFade == 0 and cardBars == 0 and not alone and barsAt == 0 then
        return -- (neither is wanted, and neither is there)
    end
    local fade = DB().uiFade
    local gone = 1 - (Utils.IsUsableNumber(fade) and max(0, min(1, fade)) or 0.25)
    -- how far the interface is away: by a flight's own rule, and by a card's
    local fly = Ease(flight)
    local byFlight, byCard = fly * (1 - Ease(whole)), (1 - fly) * cardFade * (1 - Ease(lift))
    Dim(fly > 0 or cardFade > 0, gone * (byFlight + byCard))
    -- (over a faded interface the bars come and go with the fading; a card without it has them behind the interface)
    local own = (1 - fly) * cardBars * (cardFade > 0 and 1 - Ease(lift) or 1)
    -- (half as high again in a flight, where there's nothing to click: at first just as in a wide film)
    local size = DB().cinemaSize or 0.65
    local sum = byFlight + own
    Draw(sum, cardFade > 0 or byFlight > own, min(max(size, 1.5), size * (1 + (sum > 0 and 0.5 * byFlight / sum or 0))))
end

-- The pointer on the interface, not on the world.
local function Pointing()
    if WorldFrame.IsMouseMotionFocus then
        return not WorldFrame:IsMouseMotionFocus()
    end
    if GetMouseFocus then
        local focus = GetMouseFocus()
        return focus ~= nil and focus ~= WorldFrame
    end
    return false
end

local function Holds(button)
    return IsMouseButtonDown and IsMouseButtonDown(button) or false
end

local function Turning()
    return IsMouselooking and IsMouselooking() or Holds("RightButton")
end

-- Something being typed: a box to type in has the keyboard, not a frame that only listens. (One we may not look at counts too.)
local function IsBox(frame)
    return frame.HasFocus ~= nil
end

local function Typing()
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    return focus ~= nil and focus ~= ears and Utils.Call(IsBox, focus) ~= false
end

-- A plain yes: no answer the client keeps secret, and none from another addon's function that fails.
local function Yes(ask, ...)
    local answer = Utils.Call(ask, ...)
    return not Utils.IsSecret(answer) and answer == true
end

local function IsOpen(frame)
    if type(frame) ~= "table" then
        return false
    end
    local closed = frame.IsForbidden and frame:IsForbidden()
    if Utils.IsSecret(closed) or closed then
        return false
    end
    return Yes(frame.IsVisible, frame) -- (not IsShown: the currency tab stays shown inside a closed character window)
end

-- Whether the game asks something of you: an invite, a summons, a ready check, a roll for loot. That's to be seen.
local LOOK = 0.25 -- seconds between two looks
local ASKS = { "ReadyCheckFrame", "LFGDungeonReadyPopup", "PVPReadyPopup", "PVPReadyDialog", "LFGInvitePopup", "LFGListInviteDialog",
    "RolePollPopup", "GroupLootFrame1", "GroupLootFrame2", "GroupLootFrame3", "GroupLootFrame4", "GamepadGroupLootRollFrame" }

local function Asked()
    if Yes(StaticPopup_IsAnyDialogShown) then
        return true
    end
    for _, name in ipairs(ASKS) do
        if IsOpen(_G[name]) then
            return true
        end
    end
    return false
end

-- --- for a card ----------------------------------------------------------------------------------

-- Pointing at the interface brings it back whole until the pointer leaves it (turning the camera doesn't: a button held is
-- the world, and the game may let go of the pointer's place meanwhile). Never in a fight (one starting brings it back at
-- once), a dungeon, a raid, a battleground or an arena, nor while you type.
-- Once something has called for the whole screen, it's kept for the rest of this card: nothing snaps back.
local held = false -- the interface stays whole
local barred = false -- no bars
local REST = 0.3 -- how long the pointer rests on the interface before it comes back (no flash on a passing blip)
local askAt = 0

-- Whether the interface is wanted whole: the game's menu or settings up over this card, a question of the game's, a fight (a
-- boss's without you too), a place where one can start any moment and the group's frames matter, something being typed.
local function Needed()
    local now = GetTime()
    if not held and now >= askAt then
        askAt, held = now + LOOK, Asked()
    end
    held = held or (GameMenuFrame and GameMenuFrame:IsShown()) or (SettingsPanel and SettingsPanel:IsShown()) or Utils.InFight()
        or Utils.InInstance() or Typing()
    return held
end

-- A new card. `never`: one to move about (edit mode), not a film; nor is it one as it leaves.
function Cinema.Begin(never)
    held, barred, askAt = never == true, never == true, 0
end

-- What the card calls for, each frame it shows: 0 to 1.
function Cinema.Card(k)
    local saved = DB()
    if k > 0 and saved.cinema == true and saved.cinemaCombat ~= true and Utils.InFight() then
        barred = true
    end
    cardBars = k > 0 and saved.cinema == true and not barred and k or 0
    cardFade = k > 0 and saved.hideUI == true and not Needed() and k or 0
    if cardFade > 0 then
        -- (softly, a third of a second either way)
        local now = GetTime()
        local passed = max(0, now - liftAt)
        local step = min(1, passed * 3)
        liftAt = now
        resting = not Turning() and not Holds("LeftButton") and Pointing() and resting + passed or 0
        lift = resting >= REST and min(1, lift + step) or max(0, lift - step)
    else
        lift, liftAt, resting = 0, GetTime(), 0
    end
    Apply()
end

-- Whether the card's own cinema is to be seen: Escape skips it then.
function Cinema.Playing()
    return cardBars > 0 or cardFade > 0 and lift < 1
end

function Cinema.IsAlone()
    return alone
end

-- Whether the bars stand before the interface: the card stands before them then.
function Cinema.IsOver()
    return before
end

-- --- scenic flights ------------------------------------------------------------------------------

-- The bars and the faded interface, for the whole flight. Whatever you do brings the interface back at once, and the bars
-- leave: moving the mouse, holding a window, a key, a gamepad's button, typing, a window opened. So does the game as it asks
-- something of you. Some seconds after the last sign of you they're there again. Turning the camera is looking at the world,
-- and changes nothing. Escape ends it for this flight; if you like, any input does, the camera's too (flightEnds).
--
-- Nothing holds the interface for good: other addons keep windows of the game's "open" where nobody sees them, or a console of
-- their own open all day. What was open before the flight is no sign of you.
local STILL = 4 -- seconds the interface stays after the last sign of you
local READING = 20 -- ... with a window open, or a tooltip to read
local PAUSE = 30 -- ... in a pause of typing
local ANSWER = 120 -- ... as the game asks something
local COME, GO, BACK, AWAY = 2.5, 1.2, 0.3, 1.8 -- seconds: the cinema, and the interface within it
local NONE = {}

local flying, skipped, broken = false, false, false
local wholeUntil, lookAt = 0, 0
local x0, y0, turned = 0, 0, 0
local over, pressing, grabbed = false, false, false -- the pointer on the interface; a button held, and what it holds
local pressed, camera = false, false -- a key or a gamepad's button; the camera zoomed, or turned with a stick
local open, asked, askedAt = false, false, 0
local box, letters, typedAt = nil, nil, 0

-- Windows on none of the game's lists: its menu and Options, the bags (seen, not "open": see above), the gamepad's own.
local OTHERS = { "GameMenuFrame", "SettingsPanel", "ContainerFrameCombinedBags", "GamepadRadial", "GamepadHudMode",
    "GamepadActionBarEditFrame", "GamepadPetActionFlyout", "GamepadPetSpellFlyout" }
for index = 1, 13 do
    OTHERS[#OTHERS + 1] = "ContainerFrame" .. index
end

local function AnyMenu()
    return Menu.GetManager():IsAnyMenuOpen()
end

local old = {} -- by name: what was open before the flight, and has been since

local function Counts(name, all)
    if not IsOpen(_G[name]) then
        old[name] = nil
        return false
    end
    return all or not old[name]
end

-- Whether a window is open: the game's own, an addon's that Escape closes, a bag, a menu, or ours to move things. `all`: also
-- one that was open before the flight.
local function Windows(all)
    if BS.Edit.IsOn() or Yes(AnyMenu) then
        return true
    end
    for _, name in ipairs(OTHERS) do
        if Counts(name, all) then
            return true
        end
    end
    for name in pairs(UIPanelWindows or NONE) do
        if Counts(name, all) then
            return true
        end
    end
    for _, name in ipairs(UISpecialFrames or NONE) do
        if type(name) == "string" and name ~= "BiomeSynergyCinema" and Counts(name, all) then
            return true
        end
    end
    return false
end

local function Remember(name)
    if type(name) == "string" and IsOpen(_G[name]) then
        old[name] = true
    end
end

local function RememberOpen()
    wipe(old)
    for _, name in ipairs(OTHERS) do
        Remember(name)
    end
    for name in pairs(UIPanelWindows or NONE) do
        Remember(name)
    end
    for _, name in ipairs(UISpecialFrames or NONE) do
        Remember(name)
    end
end

-- Whether the pointer moved, or holds something of the interface; and whether it turns the camera.
local function Moved(now)
    local x, y = GetCursorPosition()
    local moved = math.abs(x - x0) + math.abs(y - y0) > 4 -- (a mouse trembles on its desk)
    if moved then
        x0, y0 = x, y
    end
    if Holds("LeftButton") or Holds("RightButton") then
        if not pressing then
            -- (a window to drag, or the world to look around? It counts what the pointer was on just before: the game may
            -- let go of it the moment the button goes down)
            pressing, grabbed = true, over
        end
        if grabbed then
            return true, false
        end
        turned = now
    else
        pressing, over = false, Pointing()
        if Turning() then
            turned = now
        end
    end
    return moved and now - turned > 0.2, turned == now -- (let go of, the pointer comes back where it was)
end

local function Letters(frame)
    return frame:GetNumLetters()
end

-- What isn't there every frame: windows, questions, words, a fight. Whether it's a sign of you.
local function Look(now)
    local sign, was = false, open
    open = Windows()
    if open and not was then
        sign, wholeUntil = true, now + READING
    elseif was and not open then
        wholeUntil = min(wholeUntil, now + STILL)
    end
    local ask = Asked()
    if ask and not asked then
        askedAt = now
    end
    asked = ask
    local typing = Typing()
    local focus = typing and GetCurrentKeyBoardFocus() or nil
    local count = typing and Utils.Call(Letters, focus) or nil
    if Utils.IsSecret(count) then
        count = nil
    end
    if focus ~= box or count ~= letters then
        sign, typedAt = sign or typing, now
    end
    box, letters = focus, count
    if asked and now - askedAt < ANSWER or typing and now - typedAt < PAUSE or Utils.InFight() then
        wholeUntil = max(wholeUntil, now + STILL)
    end
    return sign
end

-- Hears every key and passes it on; Escape it keeps, if there's no window for it to close and nothing to answer.
local function Listen(on)
    if on and not ears then
        ears = CreateFrame("Frame", nil, UIParent)
        ears:Hide()
        ears:SetScript("OnKeyDown", Utils.Protect("flight", function(self, key)
            if key == "ESCAPE" and not InCombatLockdown() and not Windows(true) and not Asked() then
                self:SetPropagateKeyboardInput(false)
                Cinema.Skip()
            else
                pressed = true
            end
        end))
        -- (a gamepad's button or stick is passed on by answering true)
        ears:SetScript("OnGamePadButtonDown", function()
            pressed = true
            return true
        end)
        ears:SetScript("OnGamePadStick", function(_, _, x, y)
            camera = camera or math.abs(x or 0) + math.abs(y or 0) > 0.3
            return true
        end)
        local function Zoomed()
            camera = true
        end
        if type(CameraZoomIn) == "function" and type(CameraZoomOut) == "function" then
            hooksecurefunc("CameraZoomIn", Zoomed)
            hooksecurefunc("CameraZoomOut", Zoomed)
        end
    end
    if ears then
        on = on and not InCombatLockdown() -- (in a fight no addon may change what it keeps)
        if on then
            ears:SetPropagateKeyboardInput(true)
        end
        ears:EnableKeyboard(on)
        if ears.EnableGamePadButton and ears.EnableGamePadStick then
            ears:EnableGamePadButton(on)
            ears:EnableGamePadStick(on and DB().flightEnds == true)
        end
        ears:SetShown(on)
    end
end

-- (whatever failed: the interface is given back first)
local function Over()
    flight, whole, flying, pressed = 0, 1, false, false
    runner:SetScript("OnUpdate", nil)
    Apply()
    Listen(false)
end

local function Failed()
    broken = true -- (not tried again until the next login)
    flight, cardFade, cardBars, flying = 0, 0, 0, false
    Dim(false, 0)
    Draw(0, false, 1)
    Listen(false)
end

local function Toward(value, goal, step)
    return value < goal and min(goal, value + step) or max(goal, value - step)
end

local function Step(_, elapsed)
    local now, dt = GetTime(), min(elapsed, 0.1)
    if flying and not skipped then
        local moved, turning = Moved(now)
        local sign = moved or pressed
        if sign then
            wholeUntil = now + ((open or over and IsOpen(GameTooltip)) and READING or STILL)
        end
        if now >= lookAt then
            lookAt = now + LOOK
            sign = Look(now) or sign
        end
        -- (once it has begun: what you do before only puts it off)
        if DB().flightEnds == true and whole < 1 and (sign or turning or camera) then
            Cinema.Skip(true)
        end
        pressed, camera = false, false
        local wanted = now < wholeUntil
        whole = Toward(whole, wanted and 1 or 0, dt / (wanted and BACK or AWAY))
    end
    if skipped then
        whole = Toward(whole, 1, dt / BACK)
    end
    local on = flying and not skipped
    flight = Toward(flight, on and 1 or 0, dt / (on and COME or GO))
    if not on and flight <= 0 then
        local still = flying -- (skipped, and in the air yet)
        Over()
        flying = still
        return
    end
    Apply()
end

-- Told twice a second (Core.lua): whether you're on a flight path, and want it scenic.
function Cinema.Fly(on)
    if on == flying or broken then
        return
    end
    flying = on
    if on then
        local now = GetTime()
        skipped, pressed, camera, open, asked, lookAt = false, false, false, false, false, 0
        box, letters, typedAt = nil, nil, 0
        x0, y0 = GetCursorPosition()
        RememberOpen()
        -- (a card may have it faded already: then it stays so)
        local away = cardFade * (1 - Ease(lift))
        if flight <= 0 then
            whole = 1 - away
        end
        wholeUntil = away > 0.5 and now or now + STILL
        runner = runner or CreateFrame("Frame", nil, UIParent)
        Utils.Loop(runner, "flight", Step, Failed)
    elseif cardFade == 0 then
        barred = true -- (a card up as you land: its bars, behind the interface, don't take over from the flight's)
    end
    Listen(on)
end

function Cinema.IsFlying()
    return flying
end

-- Not on this flight. By Escape a card on the screen goes with it; `softly`: it stays.
function Cinema.Skip(softly)
    skipped = true
    Listen(false)
    if not softly then
        BS.Card.Hide()
    end
end

-- A fight is starting: the interface back at once.
function Cinema.Whole()
    cardFade, lift, resting = 0, 0, 0
    whole, wholeUntil = 1, GetTime() + STILL
    Apply()
end
