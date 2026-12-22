local AddonName, ns = ...

-- Optional LibDataBroker-1.1 data feed for TitanPanel, ChocolateBar, ElvUI,
-- Bazooka, and similar broker display addons. Zero hard dependency: if no
-- addon has loaded LibStub + LibDataBroker-1.1, this module stays dormant.
local dataObject
local registered = false
local lastText = nil

local function ColorHex(c)
    local r = math.floor(math.max(0, math.min(1, c.r or 1)) * 255 + 0.5)
    local g = math.floor(math.max(0, math.min(1, c.g or 1)) * 255 + 0.5)
    local b = math.floor(math.max(0, math.min(1, c.b or 1)) * 255 + 0.5)
    return string.format("%02x%02x%02x", r, g, b)
end

local function UpdateDataObject()
    if not dataObject or not ns.db then return end
    local state = ns.state or ns.RUNNING
    local c = ns.GetStateColor and ns.GetStateColor(state) or ns.COLORS[state] or ns.COLORS[ns.RUNNING]
    local hex = ColorHex(c)
    local newText

    if state == ns.READY_WAITING then
        local safe = (not ns.IsContextSafe) or select(1, ns.IsContextSafe())
        newText = "|cff" .. hex .. (safe and "BREAK DUE" or "WAITING") .. "|r"
    elseif state == ns.RESTING then
        newText = "|cff" .. hex .. "REST " .. ns.FormatTime(ns.restTimer) .. "|r"
    elseif state == ns.PAUSED then
        newText = "|cff888890PAUSED|r"
    else
        newText = "|cff" .. hex .. ns.FormatTime(ns.timeRemaining) .. "|r"
    end

    if newText ~= lastText then
        lastText = newText
        dataObject.text = newText
    end
end

local function TryRegisterLDB()
    if registered then return true end
    local libStub = _G["LibStub"]
    if not libStub then return false end
    local ok, ldb = pcall(libStub, "LibDataBroker-1.1", true)
    if not ok or not ldb or not ldb.NewDataObject then return false end

    dataObject = ldb:NewDataObject("EagleEye20", {
        type = "data source",
        label = "Eagle Eye",
        icon = ns.MEDIA .. "Icon",
        text = "20:00",
        OnClick = function(_, button)
            if button == "RightButton" then
                if ns.state == ns.PAUSED then
                    ns.ResumeTimer()
                else
                    ns.PauseTimer()
                end
            elseif IsShiftKeyDown and IsShiftKeyDown() then
                if ns.ConfirmSafe then ns.ConfirmSafe(ns.taxiPrompt or ns.craftPrompt) end
            elseif IsControlKeyDown and IsControlKeyDown() then
                if ns.ResetTimer then ns.ResetTimer() end
            elseif ns.OpenConfig then
                ns.OpenConfig()
            end
        end,
        OnTooltipShow = function(tooltip)
            if not tooltip then return end
            tooltip:AddLine("Eagle Eye 20/20/20 |cff888888v" .. (ns.version or "0.23.0-beta") .. "|r", 0, 0.8, 0.6)
            if ns.db then
                local p = ns.db.profile
                local st = ns.db.streaks or {}
                local state = ns.state or ns.RUNNING
                local statusStr
                if state == ns.RUNNING then
                    statusStr = "Working - " .. ns.FormatTime(ns.timeRemaining)
                elseif state == ns.PREPARE then
                    statusStr = "Break soon - " .. ns.FormatTime(ns.timeRemaining)
                elseif state == ns.READY_WAITING then
                    statusStr = "Break due - confirm you are safe"
                elseif state == ns.RESTING then
                    statusStr = "Eye break - " .. ns.FormatTime(ns.restTimer)
                else
                    statusStr = "Timer paused"
                end
                tooltip:AddLine(statusStr, 0.9, 0.9, 0.92)
                tooltip:AddLine(string.format("Profile: %s | Compliance: %d%% | Streak: %dd",
                    ns.GetActiveProfileName and ns.GetActiveProfileName() or "Default",
                    ns.Compliance and ns.Compliance() or 100,
                    st.dailyStreak or 0), 0.72, 0.84, 0.80)
                if p.hydrationEnabled then
                    tooltip:AddLine("Next hydration check: " .. ns.FormatTime(ns.hydrationRemaining or 0), 0.45, 0.78, 1.0)
                end
            end
            tooltip:AddLine(" ")
            tooltip:AddLine("Left-click: Options | Right-click: Pause/Resume", 0.65, 0.65, 0.7)
            tooltip:AddLine("Shift+Left: Safe Now | Ctrl+Left: Reset", 0.65, 0.65, 0.7)
        end,
    })

    registered = (dataObject ~= nil)
    if registered then
        UpdateDataObject()
    end
    return registered
end

ns.RegisterInit(function()
    TryRegisterLDB()
    ns.On("Tick", UpdateDataObject)
    ns.On("StateChanged", UpdateDataObject)
    ns.On("TimersChanged", UpdateDataObject)
    ns.On("SettingsChanged", UpdateDataObject)

    local late = CreateFrame("Frame")
    late:RegisterEvent("PLAYER_LOGIN")
    late:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_LOGIN")
        TryRegisterLDB()
    end)
end)
