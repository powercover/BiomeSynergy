-- Every language: a card with gear, the popup, the settings page with each option's sketch, all without an error.
-- python suite.py runs it a few languages at a time: LANGUAGES says which.
local passed = 0
local function check(what, ok, got)
    if not ok then error("FAIL: " .. what .. (got ~= nil and " (got " .. tostring(got) .. ")" or ""), 2) end
    passed = passed + 1
end
local function texts(frame, out)
    out = out or {}
    if frame.shown then
        for _, region in ipairs(frame.regions or {}) do
            if region.kind == "FontString" and region.shown and region.text ~= "" then out[#out + 1] = region.text end
        end
        for _, child in ipairs(frame.children or {}) do texts(child, out) end
    end
    return out
end

for _, language in ipairs(LANGUAGES) do
    local BS = Mock.Boot({ language = language, cinema = true }, function()
        Mock.gear = { [2] = 278611, [9] = 278915, [11] = 278656 }
        Mock.zone, Mock.subzone = "Mulgore", ""
    end)
    Mock.Play(4)
    Mock.Travel("Winterspring")
    Mock.Play(3)
    local said = table.concat(texts(BiomeSynergyCard), " ")
    Mock.Run(BiomeSynergyMinimapButton, "OnEnter")
    Mock.Play(1)
    Mock.Run(BiomeSynergyMinimapButton, "OnLeave")
    Mock.Play(14)
    BS.Settings.Toggle()
    Mock.Play(3)
    local links = BS.Settings.Parts()
    for index = 1, #links do
        links[index]:Click("LeftButton")
        Mock.Play(0.3)
    end
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "Button" and frame:IsVisible() and frame.hooks.OnEnter then
            Mock.Run(frame, "OnEnter")
            Mock.Play(0.25)
            Mock.Run(frame, "OnLeave")
        end
    end
    SettingsPanel:Hide()
    Mock.Play(0.5)
    check(language .. ": no errors", #BS.errors == 0, BS.errors[1] and BS.errors[1].message)
    check(language .. ": the card speaks it", BS.Locale.Current() == language and not said:find("The frost wakes your gear", 1, true), said)
end

PASSED = passed
