-- One player's story, played frame by frame, with every rule of the cinema looked at after every frame. The rules are
-- written from what the cinema must do, not from its code: cinema_fuzz.py makes the stories up, and shortens the ones
-- that break a rule. Run(steps, settings, options) answers nil, or what broke: { rule, text, step, act, time }.
FUZZ = { seen = {} }

local ZONES = { "Winterspring", "Tanaris", "Duskwood", "Elwynn Forest", "Burning Steppes", "Mulgore" }
local INSIDE = { { 409, "raid", "Molten Core" }, { 36, "party", "Deadmines" }, { 489, "pvp", "Warsong Gulch" } }

local BS, W, S, MUTE, DT, TRACE
local peek = {}
local max, min, abs, floor = math.max, math.min, math.abs, math.floor

-- What the addon's own functions hold, those they call included.
local function Upvalues()
    peek = {}
    local been = {}
    local function Into(fn, deep)
        if been[fn] or deep > 4 then return end
        been[fn] = true
        for index = 1, 60 do
            local name, value = debug.getupvalue(fn, index)
            if not name then break end
            if not peek[name] then peek[name] = { fn, index } end
            if type(value) == "function" and debug.getinfo(value, "S").short_src:find("inema") then Into(value, deep + 1) end
        end
    end
    for _, fn in pairs(BS.Cinema) do
        if type(fn) == "function" then Into(fn, 0) end
    end
    for _, name in ipairs({ "ears", "runner", "skipped", "whole", "wholeUntil", "flight", "lift", "called", "held", "barred" }) do
        assert(peek[name], "no " .. name .. " to look at")
    end
end

local function Peek(name)
    local at = peek[name]
    if at then return (select(2, debug.getupvalue(at[1], at[2]))) end
end

local function Fail(rule, text)
    if MUTE[rule] then return end
    error({ rule = rule, text = text, step = W.step, act = W.act, time = Mock.clock - W.began }, 0)
end

local function Seen(what) FUZZ.seen[what] = (FUZZ.seen[what] or 0) + 1 end

local function Bars()
    if W.bars then return W.bars end
    for index = W.scanned + 1, #Mock.frames do
        if Mock.frames[index].edges then W.bars = Mock.frames[index] end
    end
    W.scanned = #Mock.frames
    return W.bars
end

local function Windows()
    return CharacterFrame:IsVisible() or ContainerFrameCombinedBags:IsVisible() or SettingsPanel:IsVisible() or GameMenuFrame:IsVisible()
        or BS.Edit.IsOn()
end

-- Each question the game asks, and since when.
local function Questions(now)
    local asks, latest = W.asks, nil
    asks.dialog = Mock.dialog and (asks.dialog or now) or nil
    asks.ready = ReadyCheckFrame:IsShown() and (asks.ready or now) or nil
    asks.roll = GroupLootFrame1:IsShown() and (asks.roll or now) or nil
    for _, since in pairs(asks) do latest = max(latest or since, since) end
    return latest
end

local function Question() return Mock.dialog or ReadyCheckFrame:IsShown() or GroupLootFrame1:IsShown() end

-- --- signs of the player ---------------------------------------------------------------------------------

-- Whether one was opened since the last look.
local function Opened(now)
    local new = false
    for name, frame in pairs({ C = CharacterFrame, B = ContainerFrameCombinedBags, S = SettingsPanel, G = GameMenuFrame }) do
        local there = frame:IsVisible()
        new = new or there and not W.wins[name]
        W.wins[name] = there
    end
    local edit = BS.Edit.IsOn()
    new, W.wins.edit = new or edit and not W.wins.edit, edit
    return new
end

local function Hold() return (Windows() or W.tip and W.ptr == "ui") and 20.3 or 4 end

-- Whole from 0.7 seconds after the first sign to 4 seconds after the last.
local function Must(span)
    local now = Mock.clock
    if now > W.mustUntil then W.mustFrom, W.why = now + 0.7, W.act end
    W.mustUntil = max(W.mustUntil, now + (span or 3.85))
end

local function Input(kind)
    local F, now = W.F, Mock.clock
    if not F or F.ended or W.hidden or W.loading then return end
    if S.flightEnds == true then
        if W.taken then
            F.unsure = true
        elseif W.alpha < W.base * 0.988 then
            F.ended, F.by = now, kind
            if W.card then W.card.either = true end
            Seen("a flight ended by any input")
        else
            W.may = max(W.may, now + Hold())
            if kind ~= "camera" then W.inputAt = now end
        end
    end
    if kind ~= "camera" then
        W.may = max(W.may, now + Hold())
        Must((kind == "type" or kind == "window") and 3.65 or nil)
        if W.card then W.card.deed = now end
    end
end

-- What lasts: held, typed, open, asked. Before each frame.
local function Sense()
    S = BiomeSynergyDB
    local now, F, c = Mock.clock, W.F, W.card
    W.hidden = not UIParent:IsShown()
    if W.hidden or W.loading then
        W.may = max(W.may, now + 4.6)
        W.mustUntil, W.mustFrom, W.overAt = -1, 0, nil
        W.unseen = true
        if W.landed and now - W.landed < 1.6 then W.landed = now end -- (time stands still)
        if c and c.at > now - 1 then c.at = now end
        if F and F.ended then F.back = now end
        if c then c.due, c.back = now + 2.2, c.ended and now + 1.7 or c.back end
        W.idle = nil
        return
    end
    if W.unseen then
        W.unseen = false
        if F then F.away = false end -- (Alt+Z is a key: whole for a while)
        if Windows() then W.may = max(W.may, now + 20.6) end
    end
    local held = W.L or W.R
    if held and W.grab == "ui" and F and W.pressedAt <= F.at then
        W.may, W.inputAt = max(W.may, now + 20.6), now -- (held since before the flight: either will do)
        W.mustUntil = min(W.mustUntil, now)
    elseif held and W.grab == "ui" then
        Input("held")
    elseif held or Mock.mouselook then
        if now - W.turnedAt > 2 * DT then W.turnFrom = now end
        W.turnedAt = now
        Input("camera")
    end
    if W.focus then
        if W.letters ~= W.read then
            W.read, W.typedAt = W.letters, now
            Input("type")
        end
        if now - W.typedAt < 30 then W.may = max(W.may, now + 4.6) end
        if now - W.typedAt < 29 and F and not F.ended then Must(3.65) end
    else
        W.read = nil
    end
    local question = Questions(now)
    W.askedAt = question or W.askedAt
    if question and now - W.askedAt < 120 then W.may = max(W.may, now + 4.6) end
    if question and now - W.askedAt < 119 and F and not F.ended then Must(3.65) end
    if W.combat or W.encounter then
        W.may = max(W.may, now + 4.6)
        if F then F.away = false end
    end
    if Opened(now) then
        Input("window")
        W.may = max(W.may, now + 20.6)
    end
    if not c or c.edit then return end
    -- what ends a card's cinema on the ground, for the rest of that card
    if W.tip and W.ptr == "ui" and not held and c.touched then
        c.rest = c.rest + DT
    else
        if c.rest > 0.7 and not c.ended then c.either = true end
        c.rest = 0
    end
    local ground = not F or F.ended
    if S.cardFade == true and not c.ended and ground then
        local by
        if W.L and W.grab == "ui" then
            if W.pressedAt <= c.at or W.pressedAt - W.ptrAt < 2.5 * DT or W.pressedAt - c.at < 2.5 * DT then c.either = true end
            by = "a click on the interface"
        elseif c.rest >= 0.8 + 2.5 * DT then
            by = "a tooltip read"
        elseif W.focus then
            by = "typing"
        elseif SettingsPanel:IsVisible() or GameMenuFrame:IsVisible() then
            by = "a window"
        elseif question then
            by = "a question"
        elseif CharacterFrame:IsVisible() or ContainerFrameCombinedBags:IsVisible() then
            if c.open == nil then c.either = true else by = "a window of the game's" end -- (open before it came: either will do)
        end
        c.open = false
        if by then
            c.ended, c.by = now, by
            c.back = max(now + ((by == "a question" or by == "a window of the game's") and 0.75 or 0.65), (W.landed or 0) + 1.6)
        end
    end
    if BS.Edit.IsOn() then c.either = true end
end

-- --- the rules -------------------------------------------------------------------------------------------

local function Look()
    local now, alpha, bars = Mock.clock, UIParent:GetAlpha(), Bars()
    local k = bars and bars:IsShown() and min(1, bars.edges[1].melt.h / 26) or 0
    local over = k > 0 and bars.strata == "FULLSCREEN"
    local visible = UIParent:IsShown()
    local low = W.base * (S.uiFade or 0.25)
    local fighting = W.combat or W.encounter

    if TRACE and (now >= W.traceAt) then
        W.traceAt = now + TRACE
        FUZZ.trace[#FUZZ.trace + 1] = string.format(
            "%6.2f #%s %-26s alpha %.3f bars %.2f %-6s| flight %.2f whole %.2f until %+.1f skipped %s | card %.2f/%.2f lift %.2f called %s held %s barred %s over %s%s",
            now - W.began, tostring(W.step), tostring(W.act), alpha, k, over and "before" or k > 0 and "behind" or "", Peek("flight"), Peek("whole"),
            Peek("wholeUntil") - now, tostring(Peek("skipped")), Peek("cardFade"), Peek("cardBars"), Peek("lift"), tostring(Peek("called")),
            tostring(Peek("held")), tostring(Peek("barred")), tostring(Peek("over")),
            BiomeSynergyCard and BiomeSynergyCard:IsShown() and " [" .. BiomeSynergyCard:GetFrameStrata() .. "]" or "")
    end
    if #BS.errors > 0 then Fail("an error", BS.errors[1].label .. ": " .. BS.errors[1].message) end

    -- the flight, as the addon has noticed it
    local flying = BS.Cinema.IsFlying()
    if flying and not W.F then
        local c = W.card -- (a card's cinema, on and not ended: it goes on as the flight's)
        W.F = { at = now, from = alpha, away = alpha < W.base * 0.6 and c and not c.ended and not c.either and not c.leaving and not BS.Card.IsLeaving() }
        W.may, W.mustUntil, W.mustFrom = max(W.may, now + (BS.Edit.IsOn() and 20.6 or 4)), -1, 0
        if W.focus then W.typedAt = now end
        for name in pairs(W.asks) do W.asks[name] = now end
        if alpha > W.base * 0.988 and not W.hidden and not W.taken and not (W.card and now - W.card.at < 1) then W.mustFrom, W.mustUntil, W.why = now, now + 3.85, "take-off" end
    elseif not flying and W.F then
        W.F, W.landed = nil, now
        local c = W.card
        if c and c.ended then c.back = max(c.back, now + 1.5) end
        if c and not c.edit and not c.air then c.air = true end
        if c and c.air and not W.taken then c.landedWhole = alpha > W.base * 0.988 and c.deed and now - c.deed < 3.8 end
    end
    local F, c = W.F, W.card
    if W.taxi and S.flights == true and not W.instance and visible and not W.loading then
        W.wanted = W.wanted or now
        if now - W.wanted > 0.7 and not flying then Fail("a flight not noticed", "") end
    else
        W.wanted = nil
    end
    if F and not F.begun and (Peek("whole") < 1 or alpha < W.base - 1e-6) then F.begun = now end
    if F and not F.ended and Peek("skipped") == true then
        if S.flightEnds == true and now - W.inputAt < 0.35 or F.unsure then
            F.ended, F.by = now, "the addon's word"
            if W.card then W.card.either = true end
        elseif S.flightEnds == true and (F.away or F.from < W.base * 0.999) then
            F.ended, F.by = now, "the camera, over a card"
            if W.card then W.card.either = true end
        elseif S.flightEnds == true and now - W.turnedAt < 0.05 and F.begun and W.turnFrom > F.begun + DT then
            F.ended, F.by = now, "the camera"
        elseif S.flightEnds == true and now - W.turnedAt < 0.05 then
            Fail("looking around before it begins ends the flight's cinema", "ended in its first moment")
            F.ended, F.by = now, "the camera, too early"
        else
            Fail("a flight's cinema ended by nothing", "")
            F.ended, F.by = now, "?"
        end
    end

    -- the card's end
    if c and not BS.Card.IsUp() then W.card, c = nil, nil end
    if c and not c.leaving and BiomeSynergyCard.alpha < 1 then c.leaving = now end

    -- another addon's level: its own once everything's over
    if W.taken and not BS.Cinema.IsAlone() then
        local level = W.taken
        W.taken, W.base = nil, level
        if abs(alpha - level) > 0.005 then
            W.base = alpha
            Fail("another addon's level is lost", string.format("it set %.2f, the interface ends at %.2f", level, alpha))
        end
        Seen("another addon's level kept")
    end
    local mine = not W.taken
    local whole = alpha > W.base * 0.988
    if whole and visible then W.wholeAt = W.wholeAt or now else W.wholeAt = nil end

    if visible and not W.loading then
        -- never a jump
        if W.alphaSeen and now > W.excused then
            local jump, slid = abs(alpha - W.alpha), abs(k - W.k)
            local most = 0.17 * DT * 60
            if mine and jump > most then Fail("the interface jumps", string.format("%.2f to %.2f in a frame", W.alpha, alpha)) end
            if slid > most then Fail("the bars jump", string.format("%.2f to %.2f in a frame", W.k, k)) end
        end
        -- never in a fight, nor in an instance
        if fighting then
            if mine and not whole then Fail("faded in a fight", string.format("at %.2f", alpha)) end
            if over and k > 0.06 then Fail("bars before the interface in a fight", string.format("%.2f", k)) end
            if k > 0 and not (S.cardBars == true and S.cinemaCombat == true) and not (c and c.dirty) then Fail("bars in a fight", string.format("%.2f", k)) end
            Seen("frames of a fight")
        end
        if W.instance and now - W.inside > (MUTE.slowly and 2.2 or 0.05) and mine and not whole then
            Fail("faded in an instance", string.format("at %.2f, %.1f seconds in", alpha, now - W.inside))
        end
        -- the card's layer: over everything only while bars stand before the interface
        if c and not c.edit then
            local strata, should = BiomeSynergyCard:GetFrameStrata(), over and "FULLSCREEN_DIALOG" or "LOW"
            if strata ~= should then Fail("the card's layer", strata .. " with the bars at " .. string.format("%.2f", k)) end
        end
        W.overAt = over and k > 0.06 and mine and whole and (W.overAt or now) or nil
        if W.overAt and now - W.overAt > 0.9 then
            Fail("bars before a whole interface", string.format("%.2f, for %.1f seconds", k, now - W.overAt))
        end
    end

    local quiet = visible and not W.loading and not fighting
    -- in the air
    if F and quiet then
        if not F.ended and not F.unsure then
            if now > W.may + 3 then
                if mine and alpha > low + 0.016 * W.base then Fail("a quiet flight isn't faded", string.format("at %.2f, %.1f seconds after the last sign", alpha, now - W.may + 4)) end
                if k < 0.98 or not over then Fail("a quiet flight has no bars", string.format("%.2f %s", k, over and "before" or "behind")) end
                Seen("frames of a quiet flight")
            end
            if F.away and mine and not W.instance and W.mustUntil < F.at and now < W.may and alpha > F.from + 0.15 and not (c and (c.ended or c.either)) then
                Fail("it comes back for nothing as you take off", string.format("%.2f, then %.2f", F.from, alpha))
            end
            if now >= W.mustFrom and now <= W.mustUntil then
                if mine and not whole then Fail("a deed in the air ignored", string.format("%s: at %.2f after %.1f seconds", tostring(W.why), alpha, now - W.mustFrom + 0.7)) end
                if now >= W.mustFrom + 0.4 and over and k > 0.06 and not (c and c.dirty) then Fail("the bars stay after a deed", string.format("%s: %.2f", tostring(W.why), k)) end
                Seen("frames after a deed in the air")
            end
        elseif F.ended and now > max(F.ended, F.back or 0) + 0.7 and not (c and not c.born and c.at > F.ended) then
            if mine and not whole then Fail("the flight's cinema ended, and the interface isn't whole", string.format("by %s: at %.2f after %.1f seconds", tostring(F.by), alpha, now - F.ended)) end
            if (over or k > 0 and c and c.born) and now > max(F.ended, F.back or 0) + 1.3 then Fail("the flight's cinema ended, and the bars stay", string.format("%.2f", k)) end
            Seen("frames of an ended flight")
        end
    end
    -- down again, with a card from the air
    if c and c.born and not F and W.landed and quiet and not c.dirty and now > W.landed + 1.7 then
        if mine and not whole or k > 0 then Fail("a card from the air has a cinema on the ground", string.format("at %.2f, bars %.2f", alpha, k)) end
        Seen("frames of a card from the air, landed")
    end
    -- on the ground, with a card
    local grounded = not F or F.ended
    if c and not c.edit and quiet and grounded and not W.instance then
        local fades, bared = S.cardFade == true, S.cardBars == true
        if not c.air and not c.dirty and not c.either and not c.ended and not c.fought and not c.leaving and c.rest < 0.75 and now > c.due and (fades or bared) then
            local rule = c.landing and "no cinema for a card as you land" or "a new card has no cinema"
            if fades and mine and alpha > low + 0.016 * W.base then Fail(rule, string.format("at %.2f, %.1f seconds in", alpha, now - c.at)) end
            if bared and k < 0.98 then Fail(rule, string.format("bars at %.2f, %.1f seconds in", k, now - c.at)) end
            Seen("frames of a card's cinema")
        end
        if c.ended and not c.either and not c.dirty and fades and now > c.back then
            if mine and not whole then Fail("a deed on the ground ignored", string.format("%s: at %.2f after %.1f seconds", c.by, alpha, now - c.ended)) end
            if k > 0 and now > c.back + 0.45 and not c.barsMay then Fail("the bars are there after the card's cinema ended", string.format("%s, %.1f seconds ago: %.2f", c.by, now - c.ended, k)) end
            Seen("frames after a deed on the ground")
        end
        if c.air and c.landedWhole and fades and mine and not whole and not c.dirty then
            Fail("it goes away again as you land", string.format("whole as you came down, then at %.2f", alpha))
        end
        -- once, for a card: it goes, and it comes back
        if not c.dirty and mine then
            local way = alpha > W.alpha + 0.0005 and 1 or alpha < W.alpha - 0.0005 and -1 or 0
            if way ~= 0 then
                if way ~= c.way then c.from = W.alpha end
                c.way = way
                if way == 1 and alpha - c.from > 0.2 and c.counted ~= c.from and now > max(c.at + 1, (W.landed or 0) + 1.6, (F and F.ended or 0) + 1.6) then
                    c.counted, c.returns = c.from, c.returns + 1
                    if c.returns > 1 then Fail("it comes back twice in one card", string.format("%d times", c.returns)) end
                end
            end
        end
    end
    -- nothing going on
    if not flying and not c and visible and not W.loading and not BS.Edit.IsOn() then
        W.idle = W.idle or now
        if now - W.idle > 1.7 then
            if mine and abs(alpha - W.base) > 0.005 then Fail("the interface left at another level", string.format("%.2f, its own is %.2f", alpha, W.base)) end
            if k > 0 then Fail("the bars left on the screen", string.format("%.2f", k)) end
            if BS.Cinema.IsAlone() then Fail("still alone", "") end
            local runner, ears = Peek("runner"), Peek("ears")
            if runner and runner.scripts.OnUpdate then Fail("its loop runs on", "") end
            if ears and (ears:IsShown() or ears.keyboard or ears.pad or ears.stick) then Fail("it listens to the keys still", "") end
            if BiomeSynergyCard and BiomeSynergyCard.ignoreAlpha then Fail("the card is on its own still", "") end
            if BiomeSynergyCard and BiomeSynergyCard:GetFrameStrata() ~= "LOW" then Fail("the card's layer", "in the end: " .. BiomeSynergyCard:GetFrameStrata()) end
            Seen("frames of nothing")
        end
    else
        W.idle = nil
    end
    W.alpha, W.k, W.alphaSeen = alpha, k, visible and not W.loading
end

local function Frame()
    Sense()
    Mock.Frame(DT)
    Look()
end

local function Run(seconds)
    for _ = 1, max(1, floor(seconds / DT + 0.5)) do Frame() end
end

-- --- what can happen -------------------------------------------------------------------------------------

local function Excuse() W.excused = Mock.clock + 2.5 * DT end

local function Watch()
    Upvalues()
    local Show = BS.Card.Show
    BS.Card.Show = function(info)
        if BS.Edit.IsOn() then
            W.card = W.card and W.card.edit and W.card or { edit = true, at = Mock.clock }
        else
            -- (born in the air, it has no cinema of its own: there it's the flight's, or you've ended it for the whole flight)
            local now, flying = Mock.clock, BS.Cinema.IsFlying()
            W.card = { at = now, due = now + 2, rest = 0, returns = 0, back = now + 0.7, touched = false, air = flying or nil, born = flying or nil,
                landing = not flying and W.landed and now - W.landed < 1.5 or nil }
            local c = W.card
            if W.landed then c.due = max(c.due, W.landed + 2.2) end
            if not UIParent:IsShown() then
                c.either = true -- (whatever goes on now may be over when it's first seen)
            elseif W.combat or W.encounter then
                c.ended, c.by, c.fought, c.barsMay = now, "a fight", true, S.cinemaCombat == true
            elseif W.instance then
                c.ended, c.by, c.barsMay = now, "an instance", true
            elseif S.cardFade == true and not flying then
                c.by = W.focus and "typing" or (SettingsPanel:IsVisible() or GameMenuFrame:IsVisible()) and "a window" or Question() and "a question" or nil
                c.ended = c.by and now
                c.back = max(c.back, (W.landed or 0) + 1.6)
            end
            Seen(flying and "cards in the air" or "cards on the ground")
        end
        return Show(info)
    end
end

local function Fighting()
    Excuse()
    if W.F then W.F.away = false end
    local c = W.card
    if c and not c.edit then
        c.barsMay = not c.ended and S.cinemaCombat == true or c.barsMay and S.cinemaCombat == true
        c.fought = true
        if not c.ended then c.ended, c.by, c.back = Mock.clock, "a fight", Mock.clock end
    end
end

local function Place(zone, sub)
    Mock.zone, Mock.subzone = zone, sub or ""
    MinimapZoneText:SetText(GetMinimapZoneText())
end

-- Through a loading screen: `inside` nil for a place out in the world.
local function Cross(inside, zone, under)
    W.combat, W.encounter, Mock.combat, Mock.encounter = false, false, false, false
    W.loading = true
    Mock.Fire("LOADING_SCREEN_ENABLED")
    Mock.map, Mock.instance = inside and inside[1] or 1, inside and inside[2] or nil
    W.instance = inside ~= nil
    Place(inside and inside[3] or zone)
    Mock.CloseWindows()
    Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
    Mock.Fire("ZONE_CHANGED_NEW_AREA")
    Run(under or 0.3)
    Mock.Fire("LOADING_SCREEN_DISABLED")
    W.loading, W.inside = false, Mock.clock
    Excuse()
end

local Act = {}

local function Patient()
    while Mock.clock - W.changedAt < 0.3 do Frame() end
    W.changedAt = Mock.clock
end

function Act.wait() end
-- `now`: the addon's look at it comes in this very frame
function Act.taxi(on, inFight, now)
    if W.instance or on and W.combat and not inFight then return end
    W.taxi, Mock.taxi = on, on
    if now and not W.loading and (S.flights == true or BS.Cinema.IsFlying()) then BS.Cinema.Fly(on and S.flights == true) end
end
function Act.go(index, sub) if not W.instance then Place(ZONES[index], sub) Mock.Fire("ZONE_CHANGED_NEW_AREA") end end
function Act.move(where, x, y)
    local now = Mock.clock
    if abs(x - Mock.cursor[1]) + abs(y - Mock.cursor[2]) <= 12 then x = x > 700 and x - 90 or x + 90 end
    Mock.cursor = { x, y }
    W.ptr, W.ptrAt = where, now
    if not (W.L or W.R) then Mock.hover = where == "ui" and Minimap or WorldFrame end
    if (W.L or W.R) and W.grab == "world" or now - W.turnedAt < 0.3 then
        W.may = max(W.may, now + Hold())
        W.inputAt = now
        if W.card then W.card.either = W.card.either or W.tip end
    else
        Input("mouse")
        if W.card then W.card.touched = true end
    end
end
function Act.tremble() Mock.cursor = { Mock.cursor[1] + (Mock.cursor[1] % 2 == 0 and 1 or -1), Mock.cursor[2] } end
function Act.press(button, letgo)
    if W[button] then return end
    if not (W.L or W.R) then W.grab, W.pressedAt = W.ptr, Mock.clock end
    W[button] = true
    Mock.buttons[button == "L" and "LeftButton" or "RightButton"] = true
    if W.grab == "world" then
        if button == "R" then Mock.mouselook = true end
        if letgo then Mock.hover = UIParent end -- (the game lets go of the pointer as it turns the camera)
    end
end
function Act.release()
    if not (W.L or W.R) then return end
    if W.grab == "world" then W.turnedAt = Mock.clock end
    W.L, W.R, W.grab, Mock.buttons, Mock.mouselook = false, false, nil, {}, false
    Mock.hover = W.ptr == "ui" and Minimap or WorldFrame
end
function Act.click() if not (W.L or W.R) then Act.press("L") Run(0.1) Act.release() end end
function Act.key(name)
    if W.focus or W.hidden or W.loading then return end
    Input("key")
    Mock.Key(name or "W")
end
function Act.pad() if W.hidden or W.loading then return end Input("pad") if Mock.Pad("PAD1") then Fail("a gamepad's button swallowed", "") end end
function Act.zoom() Input("camera") W.inputAt = Mock.clock CameraZoomIn(1) end
function Act.focus(on)
    Patient()
    Mock.focus, W.focus = on and ChatFrame1EditBox or nil, on
    W.letters = W.letters + 1
end
function Act.letter() if W.focus then Patient() ChatFrame1EditBox.text = (ChatFrame1EditBox.text or "") .. "x" W.letters = W.letters + 1 end end
local WINDOWS = { C = "CharacterFrame", B = "ContainerFrameCombinedBags", S = "SettingsPanel", G = "GameMenuFrame" }
function Act.win(name, on, by)
    local frame = _G[WINDOWS[name]]
    if frame:IsShown() == on or W.combat and name == "S" then return end
    Patient()
    if by == "key" then Act.key(name) end
    frame:SetShown(on)
end
function Act.ask(what, on)
    Patient()
    if what == "dialog" then Mock.dialog = on elseif what == "ready" then ReadyCheckFrame:SetShown(on) else GroupLootFrame1:SetShown(on) end
end
function Act.tip(on) GameTooltip:SetShown(on) W.tip = on end
function Act.fight() if not W.combat then W.combat = true Fighting() Mock.Fight() end end
function Act.peace()
    if not W.combat then return end
    W.combat, Mock.combat = false, false
    Mock.Fire("PLAYER_REGEN_ENABLED")
end
function Act.boss(on)
    if on and not W.encounter then
        W.encounter, Mock.encounter = true, true
        Fighting()
        Mock.Fire("ENCOUNTER_START", 1, "Boss", 1, 5)
    elseif not on then
        W.encounter, Mock.encounter = false, false
    end
end
function Act.enter(index, under, carried)
    if W.taxi and not carried then return end
    Cross(INSIDE[index], nil, under)
    W.taxi, Mock.taxi = false, false
end
function Act.leave(index, under) if W.instance then Cross(nil, ZONES[index], under) end end
function Act.load(index, under) if not W.instance then Cross(nil, ZONES[index], under) end end
function Act.altz(unseen) if UIParent:IsShown() then Patient() end Excuse() Mock.AltZ(unseen) Excuse() end
function Act.esc()
    if W.hidden or W.loading then return end
    if W.focus then return Act.focus(false) end
    local F, c, menu, now = W.F, W.card, GameMenuFrame:IsShown(), Mock.clock
    Patient()
    F, c, menu, now = W.F, W.card, GameMenuFrame:IsShown(), Mock.clock
    local free = not Windows() and not Question() and not W.combat
    local playing = c and not c.edit and not c.ended and not c.either and not c.dirty and not c.leaving and not c.air and now - c.at > 0.2
        and (S.cardFade == true or S.cardBars == true and not c.fought)
    if F and not F.ended and not free then Input("key") end
    Mock.Escape()
    if F and not F.ended and free then
        if GameMenuFrame:IsShown() ~= menu then Fail("Escape opens the menu in a flight's cinema", "") end
        F.ended, F.by = now, "Escape"
        if c then c.either = true end
        Seen("Escape in the air")
    elseif (not F or F.ended) and free and playing then
        if GameMenuFrame:IsShown() ~= menu then Fail("Escape opens the menu over a card's cinema", "") end
        c.either = true
        Seen("Escape on the ground")
    end
end
-- in the settings, as a player does it: they open, a box is clicked, they close
function Act.set(key, value)
    if W.combat or W.hidden or W.loading then return end
    local shown = SettingsPanel:IsShown()
    SettingsPanel:Show()
    Run(0.5)
    S[key] = value
    if key == "cardBars" or key == "cardFade" then BS.Cinema.Card(0) end
    if W.card then W.card.dirty = true end
    Excuse()
    Run(0.3)
    SettingsPanel:SetShown(shown)
end
-- all of them back to what they were at first
function Act.reset()
    if W.combat or W.hidden or W.loading then return end
    BS.ResetSettings()
    S = BiomeSynergyDB
    S.showMinimap, S.miniText, S.mapText, S.sound = false, false, false, false
    BS.ApplySettings()
    if W.card then W.card.dirty = true end
    Excuse()
end
function Act.tour(on)
    if W.combat or W.encounter then return end
    if on then BS.Tour.Start() else BS.Tour.Stop() end
end
function Act.edit(on)
    if on then
        if W.card then W.card.edit = true end
        Excuse()
        BS.Edit.Start()
    else
        BS.Edit.Stop(true)
    end
end
function Act.place()
    if not W.hidden and not W.loading then BS.ShowPlace() end
end
-- another addon at the interface's level
function Act.other(level)
    if W.hidden or W.loading then return end
    if not BS.Cinema.IsAlone() then
        W.base = level
    elseif abs(level - UIParent:GetAlpha()) > 0.02 then
        W.taken = level
    else
        return
    end
    Excuse()
    UIParent:SetAlpha(level)
    W.alpha = level
end

local function World(began)
    return { began = began, step = 0, act = "", base = 1, alpha = 1, k = 0, scanned = 0, taxi = false, ptr = "world", ptrAt = -100, pressedAt = -100,
        turnedAt = -100, turnFrom = -100, asks = {}, wins = {}, changedAt = -100, letters = 0, typedAt = -1000, askedAt = -1000, inputAt = -100, may = 0, mustFrom = 0, mustUntil = -1, excused = 0,
        inside = 0, traceAt = 0 }
end

function Act.reload()
    if W.combat or W.loading or W.hidden then return end
    local was, saved, zone, map, instance, cursor = W, BiomeSynergyDB, Mock.zone, Mock.map, Mock.instance, Mock.cursor
    BS = Mock.Boot(saved, function()
        Mock.zone, Mock.subzone, Mock.map, Mock.instance, Mock.taxi, Mock.cursor = zone, "", map, instance, was.taxi, cursor
        Mock.hover = was.ptr == "ui" and Minimap or WorldFrame
    end)
    S = BiomeSynergyDB
    W = World(Mock.clock - (was.began and 0 or 0))
    W.step, W.act, W.taxi, W.instance, W.ptr, W.inside = was.step, was.act, was.taxi, was.instance, was.ptr, Mock.clock
    Watch()
    Excuse()
end

-- All of it let go of, and what's left looked at; then what a player would do next must work, whatever came before.
local function Finale()
    W.step, W.act = "end", "quiet"
    if not UIParent:IsShown() then Act.altz(false) end
    Act.release()
    Act.focus(false)
    Act.tip(false)
    Act.ask("dialog", false) Act.ask("ready", false) Act.ask("roll", false)
    for name in pairs(WINDOWS) do Act.win(name, false) end
    Act.boss(false)
    Act.peace()
    if BS.Edit.IsOn() then Act.edit(false) end
    Act.tour(false)
    Act.taxi(false)
    if W.instance then Act.leave(1) end
    Run(BiomeSynergyDB.cardTime + 6)
    if W.taken then Fail("still taken", "") end
    W.act = "a card after it all"
    Act.go(Mock.zone == "Tanaris" and 1 or 2)
    Run(BiomeSynergyDB.cardTime + 4)
    if S.flights == true then
        W.act = "a flight after it all"
        Act.taxi(true)
        Run(8.2)
        Act.key("W")
        Run(0.9)
        Act.taxi(false)
        Run(3)
        W.act = "a card after that flight"
        Act.go(Mock.zone == "Tanaris" and 1 or 2)
        Run(2.5)
    end
end

function FUZZ.Run(steps, settings, options)
    MUTE, DT, TRACE = options.mute or {}, 1 / (options.rate or 60), options.trace
    FUZZ.trace = {}
    math.randomseed(7)
    local saved = { showMinimap = false, miniText = false, mapText = false, sound = false }
    for key, value in pairs(settings) do saved[key] = value end
    W = nil
    BS = Mock.Boot(saved, function() Mock.zone, Mock.subzone = "Tanaris", "" end)
    S = BiomeSynergyDB
    W = World(Mock.clock)
    Watch()
    local ok, err = pcall(function()
        Run(0.6)
        for index, step in ipairs(steps) do
            W.step, W.act = index, step[1]
            Act[step[1]](step[2], step[3], step[4])
            if step.w ~= 0 then Run(step.w or 0.02) end -- (0: the next thing comes in the same frame)
        end
        if not options.short then Finale() end
    end)
    if ok then return nil end
    if type(err) ~= "table" then err = { rule = "the tester", text = tostring(err), step = W.step, act = W.act, time = Mock.clock - W.began } end
    return err
end
