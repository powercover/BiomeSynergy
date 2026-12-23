local _, BS = ...

-- The cinema: black bars above and below the world, and the whole interface faded. The zone card asks for it as long as it
-- shows, if that was chosen (Card.lua), and a flight for its whole length (scenic flights, on at first).
BS.Cinema = {}

local Cinema = BS.Cinema
local Utils = BS.Utils
local max, min = math.max, math.min
local MEDIA = "Interface\\AddOns\\BiomeSynergy\\Media\\"

local alone = false -- the interface may be faded now: the card and the bars don't follow it
local cardBars, cardFade = 0, 0 -- how far the card calls for each, from 0 to 1
local flight = 0 -- how far a flight does
local flying, skipped, broken = false, false, false -- in the air; ended for this flight; something failed
local runner, ears -- a flight's frames: its loop, and what hears the keys
local running = false -- that loop: until the last of the flight's cinema is gone

local function DB()
    return BiomeSynergyDB
end

local function Ease(k)
    k = max(0, min(1, k))
    return k * k * (3 - 2 * k)
end

-- ... and how far along something eased this far is.
local function Unease(a)
    return 0.5 - math.sin(math.asin(1 - 2 * max(0, min(1, a))) / 3)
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
    over = over and k > 0 -- (with the bars gone nothing stands before the interface: the card goes back under the windows)
    if k <= 0 and barsAt == 0 and not before then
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
local taken = false -- another addon has set a level meanwhile: then it's that one's to give back, until it's as it was
local lift, liftAt, resting = 0, 0, 0 -- how far it's back over a card; since when; a tooltip read there, how long
local whole = 1 -- how far it's back in a flight
local kept = false -- a card's cinema was on as you took off: it goes on as the flight's

-- `on`: it may be faded for now; `depth`: how much of it is gone.
local function Dim(on, depth)
    if alone ~= on then
        alone = on
        if on and hidden == 0 then -- (never a level we've faded it to ourselves)
            local now = UIParent:GetAlpha()
            uiAlpha = Utils.IsUsableNumber(now) and now or 1 -- (as it was: another addon's own fading kept)
            ours, taken = uiAlpha, false
        end
        BS.Card.Alone(on)
        if bars then
            bars:SetIgnoreParentAlpha(on)
        end
    end
    if depth ~= hidden then
        hidden = depth
        local now = UIParent:GetAlpha()
        taken = Utils.IsUsableNumber(now) and (math.abs(now - ours) > 0.02 or taken and math.abs(now - uiAlpha) > 0.02)
        ours = uiAlpha * (1 - depth)
        if not taken then
            UIParent:SetAlpha(ours)
        end
    end
end

-- `atOnce`: nothing glides.
local GLIDE = 0.7 -- seconds the bars take, however quickly the interface is back
local near, appliedAt = 0, 0

local function Apply(atOnce)
    if flight == 0 and cardFade == 0 and cardBars == 0 and not alone and barsAt == 0 and near == 0 then
        return -- (neither is wanted, and neither is there)
    end
    local fade = DB().uiFade
    local gone = 1 - (Utils.IsUsableNumber(fade) and max(0, min(1, fade)) or 0.25)
    -- how far the interface is away: by a flight's own rule, and by a card's. (One's cinema that was on as you took off stays,
    -- though the card leaves.)
    local fly, away, card = Ease(flight), 1 - Ease(whole), 1 - Ease(lift)
    local stays = kept and running and away or 0
    local faded = fly * away + (1 - fly) * max(cardFade * card, stays)
    Dim(faded > 0 or fly > 0 or cardFade > 0, gone * faded)
    -- (over a faded interface the bars come and go with the fading; a card without it has them behind the interface)
    local sum = fly * away + (1 - fly) * max(cardBars * (cardFade > 0 and card or 1), stays)
    local over = cardFade > 0 or faded > 0 and faded >= (1 - fly) * cardBars
    -- (half as high again in a flight, where there's nothing to click: at first just as in a wide film)
    local size, now = DB().cinemaSize or 0.65, GetTime()
    local step = max(0, min(near > 0 and 0.1 or 0.02, now - appliedAt)) / GLIDE -- (nobody may have asked for long)
    appliedAt = now
    near = atOnce and sum or sum > near and min(sum, near + step) or max(sum, near - step)
    Draw(near, over, min(max(size, 1.5), size * (1 + 0.5 * fly)))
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

-- Something to read under the pointer: the game's tooltip, or our button's popup.
local function Tip()
    return IsOpen(GameTooltip) or IsOpen(_G["BiomeSynergyMinimapPopup"])
end

-- How much the game asks of you: an invite, a summons, a ready check, a roll for loot. That's to be seen. (Counted: one more
-- is news, also while an older one is still there.)
local LOOK = 0.25 -- seconds between two looks
local ASKS = { "ReadyCheckFrame", "LFGDungeonReadyPopup", "PVPReadyPopup", "PVPReadyDialog", "LFGInvitePopup", "LFGListInviteDialog",
    "RolePollPopup", "GroupLootFrame1", "GroupLootFrame2", "GroupLootFrame3", "GroupLootFrame4", "GamepadGroupLootRollFrame",
    "EllesmereUILootRolls" } -- (its own list of rolls: the game's frames never come then)

local function Asked()
    local count = Yes(StaticPopup_IsAnyDialogShown) and 1 or 0
    for _, name in ipairs(ASKS) do
        count = count + (IsOpen(_G[name]) and 1 or 0)
    end
    return count
end

local x0, y0, turned = 0, 0, 0
local anew = true -- it counts from here on: where the pointer lay before, and a button held since, are no sign of you
local over, pressing, grabbed = false, false, false -- the pointer on the interface; a button held, and what it holds

-- Whether the pointer moved, or holds something of the interface; and whether it turns the camera.
local function Moved(now)
    local x, y = GetCursorPosition()
    if anew then
        anew, x0, y0, over, pressing, grabbed = false, x, y, false, Holds("LeftButton") or Holds("RightButton"), false
    end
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
        if grabbed and IsMouselooking and IsMouselooking() then
            grabbed = false -- (some frames let a press through to the world: it's the camera, not they)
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

-- --- for a card ----------------------------------------------------------------------------------

-- On the ground, if you've chosen it: every new land has its cinema, for as long as its card shows. The pointer lying on the
-- interface or passing over it says nothing (some interfaces are everywhere). What ends it is something done: a click on the
-- interface, a tooltip read there, typing, a window of the game's, a question of its. Then the interface is back, softly, the
-- bars glide out, and so it stays for the rest of this card: nothing comes and goes. Never in a fight, one starting brings it
-- back at once, nor in a dungeon, a raid, a battleground or an arena.
local called = false -- back, softly
local held = false -- back, at once
local barred = false -- no bars; "softly": they glide out
local READ = 0.8 -- seconds with a tooltip under the pointer
local fresh, askAt, asks, touched = false, 0, false, false
local Windows, RememberOpen -- (below: a flight asks the same)

local function Wanted(now)
    if now >= askAt then
        askAt, asks = now + LOOK, Asked() + Windows() > 0
    end
    return asks or GameMenuFrame and GameMenuFrame:IsShown() or SettingsPanel and SettingsPanel:IsShown() or Typing()
end

-- A new card. `never`: one to move about (edit mode), not a film; nor is it one as it leaves. `on`: it takes the place of
-- another one: where that one's cinema was ended, this one's glides in. In the air a card has none of its own: there it's the
-- flight's, or you've ended it for the whole flight.
function Cinema.Begin(never, on)
    if never or flying then
        local away = flying and running and flight < 1 and cardFade * (1 - Ease(lift)) or 0
        if away > 0 then
            whole, kept = min(whole, Unease(1 - away)), true -- (the last one came on the ground: its cinema is the flight's now)
        end
        held, barred = true, never and true or "softly"
        return
    end
    -- (what's open already is no sign of you, nor where the pointer is; what you opened over the card before still is)
    if not on then
        anew = true
        if DB().cardFade == true then
            RememberOpen()
        end
    end
    lift = on and flight < 1 and (held and 1 or lift) or 0 -- (in a full flight a card has no part in it yet)
    called, held, barred, fresh, askAt, touched, resting = false, false, false, not on, 0, false, 0
end

-- What the card calls for, each frame it shows: 0 to 1.
function Cinema.Card(k)
    local saved, now = DB(), GetTime()
    local fade = k > 0 and saved.cardFade == true
    if k > 0 and saved.cardBars == true and saved.cinemaCombat ~= true and Utils.InFight() then
        barred = true
    end
    if fade and not held and (Utils.InFight() or Utils.InInstance()) then
        held, barred = true, barred or called -- (ended already: a fight doesn't bring the bars back)
    end
    cardBars = k > 0 and saved.cardBars == true and not barred and k or 0
    cardFade = fade and not held and k or 0
    if cardFade > 0 and (not flying or skipped) then
        local passed = max(0, min(0.1, now - liftAt))
        touched = Moved(now) or touched
        resting = touched and over and not pressing and Tip() and resting + passed or 0
        called = called or pressing and grabbed and Holds("LeftButton") or resting >= READ or Wanted(now)
        if called then
            lift = fresh and 1 or min(1, lift + passed * 3) -- (a third of a second; from the start, nothing goes at all)
        else
            lift = max(0, lift - passed / 1.2)
        end
        fresh = false
    else
        resting = 0
    end
    liftAt = now
    Apply(not running and (k == 0 or barred == true))
end

-- Whether the card's own cinema is to be seen: Escape skips it then.
function Cinema.Playing()
    if cardFade > 0 then
        return lift < 1
    end
    return cardBars > 0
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

local wholeUntil, lookAt = 0, 0
local pressed, camera = false, false -- a key or a gamepad's button; the camera zoomed, or turned with a stick
local open, asked, askedAt = 0, 0, 0 -- how many windows, how many questions, since when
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

-- How many windows are open: the game's own, an addon's that Escape closes, a bag, a menu, or ours to move things. `all`: also
-- those that were open before the flight, or before the card.
function Windows(all)
    local count = (BS.Edit.IsOn() and 1 or 0) + (Yes(AnyMenu) and 1 or 0)
    for _, name in ipairs(OTHERS) do
        count = count + (Counts(name, all) and 1 or 0)
    end
    for name in pairs(UIPanelWindows or NONE) do
        count = count + (Counts(name, all) and 1 or 0)
    end
    for _, name in ipairs(UISpecialFrames or NONE) do
        count = count + (type(name) == "string" and name ~= "BiomeSynergyCinema" and Counts(name, all) and 1 or 0)
    end
    return count
end

local function Remember(name)
    if type(name) == "string" and IsOpen(_G[name]) then
        old[name] = true
    end
end

function RememberOpen()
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

local function Letters(frame)
    return frame:GetNumLetters()
end

-- What isn't there every frame: windows, questions, words, a fight. Whether it's a sign of you.
local function Look(now)
    local sign, was = false, open
    open = Windows()
    if open > was then
        sign, wholeUntil = true, now + READING
    elseif was > 0 and open == 0 then
        wholeUntil = min(wholeUntil, now + STILL)
    end
    local ask = Asked()
    if ask > asked then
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
    if asked > 0 and now - askedAt < ANSWER or typing and now - typedAt < PAUSE or Utils.InFight() then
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
            if key == "ESCAPE" and not InCombatLockdown() and Windows(true) == 0 and Asked() == 0 then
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
    flight, whole, flying, pressed, kept, running = 0, 1, false, false, false, false
    runner:SetScript("OnUpdate", nil)
    Apply(cardBars == 0)
    Listen(false)
end

local function Failed()
    broken = true -- (not tried again until the next login)
    flight, whole, kept, cardFade, cardBars, flying, near, running = 0, 1, false, 0, 0, false, 0, false
    Dim(false, 0)
    Draw(0, false, 1)
    Listen(false)
end

local function Toward(value, goal, step)
    return value < goal and min(goal, value + step) or max(goal, value - step)
end

local function Step(_, elapsed)
    local now, dt = GetTime(), min(elapsed, 0.1)
    if whole < 1 and Utils.InInstance() then
        Cinema.Whole() -- (carried off into a dungeon or a battleground)
    end
    if flying and not skipped then
        local moved, turning = Moved(now)
        local sign = moved or pressed
        if sign then
            wholeUntil = now + ((open > 0 or over and Tip()) and READING or STILL)
        end
        if now >= lookAt then
            lookAt = now + LOOK
            sign = Look(now) or sign
            if not ears:IsShown() and not InCombatLockdown() then
                Listen(true) -- (it began in a fight, when nobody may listen)
            end
        end
        if DB().flightEnds == true and (sign or turning or camera) then
            if whole < 1 then
                Cinema.Skip(true)
            else
                wholeUntil = max(wholeUntil, now + STILL) -- (it hasn't begun: this only puts it off)
            end
        end
        pressed, camera = false, false
        local wanted = now < wholeUntil
        -- (back for the card on the screen too, for the rest of it: it doesn't go again as you land)
        called = called or wanted
        lift, fresh = called and (fresh and 1 or min(1, lift + dt / BACK)) or lift, false
        whole = Toward(whole, wanted and 1 or 0, dt / (wanted and BACK or AWAY))
    end
    if skipped or kept and not flying then
        whole = Toward(whole, 1, dt / BACK)
    end
    local on = flying and not skipped
    flight = Toward(flight, on and 1 or 0, dt / (on and COME or GO))
    if not on and flight <= 0 and (near <= 0 or cardBars > 0) and (whole >= 1 or not kept) then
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
        skipped, pressed, camera, open, asked, lookAt, anew = false, false, false, 0, 0, 0, true
        box, letters, typedAt = nil, nil, 0
        RememberOpen()
        -- (a card may have it faded, or the last flight, a moment ago: then it goes on)
        local goes = Ease(flight) * (1 - Ease(whole)) > 0.5
        if flight <= 0 then
            local away = cardFade * (1 - Ease(lift))
            whole, kept = Unease(1 - away), away > 0 and not called and not BS.Card.IsLeaving()
            goes = kept
        end
        wholeUntil = goes and now or now + STILL
        if not runner then
            runner = CreateFrame("Frame", nil, UIParent)
            -- (the interface was hidden, by Alt+Z or a film of the game's: you've done something, or have something to see)
            runner:SetScript("OnShow", function()
                wholeUntil = max(wholeUntil, GetTime() + STILL)
            end)
        end
        running = true
        Utils.Loop(runner, "flight", Step, Failed)
    else
        kept = kept and flight < 1 -- (down again before it was the flight's altogether: back as from Escape)
        skipped = skipped or kept
        if cardFade == 0 and flight > 0 then
            barred = barred or "softly" -- (a card up as you land: its bars, behind the interface, don't take over from the flight's)
        end
    end
    Listen(on)
end

function Cinema.IsFlying()
    return flying
end

-- Not on this flight. By Escape a card on the screen goes with it; `softly`: it stays.
function Cinema.Skip(softly)
    skipped, called, barred = true, true, barred or "softly" -- (nor by the card that's up)
    Listen(false)
    if not softly then
        BS.Card.Hide()
    end
end

-- A fight is starting: the interface back at once.
function Cinema.Whole()
    held, barred = true, barred or called or DB().cinemaCombat ~= true
    cardFade, cardBars, lift, resting = 0, barred and 0 or cardBars, 0, 0
    whole, wholeUntil = 1, GetTime() + STILL
    Apply(true)
end
