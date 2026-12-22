local AddonName, ns = ...

-- Taint-free countdown overlay for any real Action Bar slot holding the
-- EagleEye20 macro (Blizzard bars, ElvUI, Bartender4, Dominos).
-- Never mutates or writes to Blizzard's secure ActionButton frames; each
-- overlay is a separate, click-through Frame parented to UIParent.

local SetSolidColor = ns.SetSolidColor
local GetActionTextFn = (C_ActionBar and C_ActionBar.GetActionText) or GetActionText

local BLIZZARD_PREFIXES = {
    "ActionButton",
    "MultiBarBottomLeftButton",
    "MultiBarBottomRightButton",
    "MultiBarRightButton",
    "MultiBarLeftButton",
    "MultiBar5Button",
    "MultiBar6Button",
    "MultiBar7Button",
}

local matchedButtons = {}
local overlayPool = {}
local activeOverlays = {}
local needsScan = true
local pulse = 0

local function IsEagleEyeSlot(slot)
    if type(slot) ~= "number" or slot <= 0 then return false end

    if GetActionTextFn then
        local ok, txt = pcall(GetActionTextFn, slot)
        if ok and txt == "EagleEye20" then
            return true
        end
    end

    if GetActionInfo then
        local ok, actionType, id = pcall(GetActionInfo, slot)
        if ok and actionType == "macro" and id and GetMacroInfo then
            local mok, name, _, body = pcall(GetMacroInfo, id)
            if mok then
                if name == "EagleEye20" then
                    return true
                end
                if type(body) == "string" then
                    local low = string.lower(body)
                    if string.find(low, "/ee20", 1, true)
                        or string.find(low, "/eagleeye20", 1, true)
                        or string.find(low, "/202020", 1, true) then
                        return true
                    end
                end
            end
        end
    end

    return false
end

local function GetButtonSlot(btn)
    if not btn then return nil end
    if type(btn.action) == "number" and btn.action > 0 then
        return btn.action
    end
    if btn.CalculateAction then
        local ok, slot = pcall(btn.CalculateAction, btn)
        if ok and type(slot) == "number" and slot > 0 then
            return slot
        end
    end
    if btn.GetAttribute then
        local ok, attr = pcall(btn.GetAttribute, btn, "action")
        local slot = ok and tonumber(attr) or nil
        if slot and slot > 0 then
            return slot
        end
    end
    return nil
end

local function CreateOverlayFrame(index)
    local ov = CreateFrame("Frame", "EagleEye20MacroOverlay" .. index, UIParent)
    ov:EnableMouse(false)
    ov:Hide()

    local okCd, cd = pcall(CreateFrame, "Cooldown", "EagleEye20MacroOverlayCD" .. index, ov, "CooldownFrameTemplate")
    if not okCd or not cd then
        cd = CreateFrame("Cooldown", "EagleEye20MacroOverlayCD" .. index, ov)
    end
    cd:SetAllPoints(ov)
    cd:EnableMouse(false)
    if cd.SetDrawEdge then pcall(cd.SetDrawEdge, cd, false) end
    if cd.SetHideCountdownNumbers then pcall(cd.SetHideCountdownNumbers, cd, true) end
    if cd.SetSwipeColor then pcall(cd.SetSwipeColor, cd, 0, 0, 0, 0.55) end
    ov.cd = cd

    -- Child frame above the Cooldown swipe so countdown text, borders,
    -- and pause dimming always render on top of the radial sweep.
    local top = CreateFrame("Frame", nil, ov)
    top:SetAllPoints(ov)
    top:EnableMouse(false)
    ov.top = top

    local pauseDim = top:CreateTexture(nil, "BACKGROUND")
    pauseDim:SetAllPoints(top)
    SetSolidColor(pauseDim, 0, 0, 0, 0.58)
    pauseDim:Hide()
    ov.pauseDim = pauseDim

    local borders = {}
    local function MakeEdge(p1, r1, p2, r2, w, h)
        local line = top:CreateTexture(nil, "BORDER")
        line:SetPoint(p1, top, r1, 0, 0)
        line:SetPoint(p2, top, r2, 0, 0)
        if w then line:SetWidth(w) end
        if h then line:SetHeight(h) end
        line:Hide()
        table.insert(borders, line)
    end
    MakeEdge("TOPLEFT", "TOPLEFT", "TOPRIGHT", "TOPRIGHT", nil, 2)
    MakeEdge("BOTTOMLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "BOTTOMRIGHT", nil, 2)
    MakeEdge("TOPLEFT", "TOPLEFT", "BOTTOMLEFT", "BOTTOMLEFT", 2, nil)
    MakeEdge("TOPRIGHT", "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMRIGHT", 2, nil)
    ov.borders = borders

    local count = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    count:SetPoint("CENTER", top, "CENTER", 0, 0)
    local okFont = pcall(count.SetFont, count, "Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    if not okFont then
        pcall(count.SetFontObject, count, "GameFontHighlightSmall")
    end
    ov.count = count

    -- Pause icon (two vertical bars) shown instead of text when paused
    local pauseLeft = top:CreateTexture(nil, "OVERLAY")
    pauseLeft:SetSize(4, 14)
    pauseLeft:SetPoint("CENTER", top, "CENTER", -4, 0)
    SetSolidColor(pauseLeft, 0.92, 0.94, 0.98, 0.95)
    pauseLeft:Hide()

    local pauseRight = top:CreateTexture(nil, "OVERLAY")
    pauseRight:SetSize(4, 14)
    pauseRight:SetPoint("CENTER", top, "CENTER", 4, 0)
    SetSolidColor(pauseRight, 0.92, 0.94, 0.98, 0.95)
    pauseRight:Hide()

    ov.pauseIcon = { pauseLeft, pauseRight }

    local badge = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge:SetPoint("TOPRIGHT", top, "TOPRIGHT", -1, -1)
    pcall(badge.SetFont, badge, "Fonts\\FRIZQT__.TTF", 8, "OUTLINE")
    badge:Hide()
    ov.badge = badge

    ov.lastCdState = nil
    ov.lastCdTotal = nil
    ov.lastCdExpectedEnd = nil
    ov.lastText = nil
    return ov
end

local function SetOverlayBorder(ov, show, r, g, b, a)
    if not ov or not ov.borders then return end
    for _, line in ipairs(ov.borders) do
        if show then
            SetSolidColor(line, r, g, b, a or 1)
            line:Show()
        else
            line:Hide()
        end
    end
end

local function SyncOverlayCooldown(ov, state, remaining, total)
    local cd = ov.cd
    if not cd then return end
    if state == ns.PAUSED or state == ns.READY_WAITING or total <= 0 or remaining <= 0 then
        if ov.lastCdState ~= state or ov.lastCdTotal ~= 0 then
            if cd.Clear then
                cd:Clear()
            elseif cd.SetCooldown then
                cd:SetCooldown(0, 0)
            end
            ov.lastCdState = state
            ov.lastCdTotal = 0
            ov.lastCdExpectedEnd = nil
        end
        return
    end

    local now = GetTime()
    local expectedRem = ov.lastCdExpectedEnd and (ov.lastCdExpectedEnd - now) or -999
    if ov.lastCdState ~= state or ov.lastCdTotal ~= total or math.abs(remaining - expectedRem) > 1.5 then
        local elapsed = math.max(0, total - remaining)
        local start = now - elapsed
        if cd.SetCooldown then
            pcall(cd.SetCooldown, cd, start, total)
        end
        ov.lastCdState = state
        ov.lastCdTotal = total
        ov.lastCdExpectedEnd = start + total
    end
end

local function CheckButton(btn, seen)
    if not btn or seen[btn] then return end
    seen[btn] = true
    local slot = GetButtonSlot(btn)
    if slot and IsEagleEyeSlot(slot) then
        table.insert(matchedButtons, btn)
    end
end

local function ScanActionBars()
    needsScan = false
    for i = #matchedButtons, 1, -1 do
        matchedButtons[i] = nil
    end

    local seen = {}
    -- Standard Blizzard bars
    for _, prefix in ipairs(BLIZZARD_PREFIXES) do
        for i = 1, 12 do
            local btn = _G[prefix .. i]
            if btn then CheckButton(btn, seen) end
        end
    end

    -- ElvUI bars (only scan if ElvUI is loaded)
    if _G["ElvUI"] then
        for bar = 1, 15 do
            for i = 1, 12 do
                local btn = _G["ElvUI_Bar" .. bar .. "Button" .. i]
                if btn then CheckButton(btn, seen) end
            end
        end
    end

    -- Bartender4 buttons (only scan if BT4Button1 exists)
    if _G["BT4Button1"] then
        for i = 1, 180 do
            local btn = _G["BT4Button" .. i]
            if btn then CheckButton(btn, seen) end
        end
    end

    -- Dominos buttons (only scan if DominosActionButton1 exists)
    if _G["DominosActionButton1"] then
        for i = 1, 180 do
            local btn = _G["DominosActionButton" .. i]
            if btn then CheckButton(btn, seen) end
        end
    end

    -- LibActionButton-1.0 buttons (covers ElvUI, Bartender4, Neuron, etc.)
    if _G["LibStub"] then
        for _, libName in ipairs({ "LibActionButton-1.0", "LibActionButton-1.0-ElvUI" }) do
            local ok, lab = pcall(_G["LibStub"], libName, true)
            if ok and lab and lab.GetAllButtons then
                local bok, allBtns = pcall(lab.GetAllButtons, lab)
                if bok and type(allBtns) == "table" then
                    for btn in pairs(allBtns) do
                        CheckButton(btn, seen)
                    end
                end
            end
        end
    end

    -- Hide all overlays first, then attach one per matched button
    for i = #activeOverlays, 1, -1 do
        activeOverlays[i]:Hide()
        activeOverlays[i].targetBtn = nil
        activeOverlays[i] = nil
    end

    for idx, btn in ipairs(matchedButtons) do
        local ov = overlayPool[idx]
        if not ov then
            ov = CreateOverlayFrame(idx)
            overlayPool[idx] = ov
        end
        ov.targetBtn = btn
        ov:ClearAllPoints()
        ov:SetAllPoints(btn)
        local strata = btn:GetFrameStrata() or "LOW"
        local baseLvl = btn:GetFrameLevel() or 1
        ov:SetFrameStrata(strata)
        ov:SetFrameLevel(baseLvl)
        if ov.cd then
            ov.cd:SetFrameStrata(strata)
            ov.cd:SetFrameLevel(baseLvl + 1)
        end
        if ov.top then
            ov.top:SetFrameStrata(strata)
            ov.top:SetFrameLevel(baseLvl + 2)
        end
        ov.lastCdState = nil
        ov.lastText = nil
        table.insert(activeOverlays, ov)
    end
end

function ns.DebugMacroOverlay()
    ScanActionBars()
    ns.Print("Macro overlay active: " .. tostring(#activeOverlays) .. " button(s) matched.")
    for i, ov in ipairs(activeOverlays) do
        local btn = ov.targetBtn
        local bname = (btn and btn.GetName and btn:GetName()) or "(unnamed)"
        local slot = GetButtonSlot(btn)
        ns.Print(string.format("  #%d: %s (slot=%s, btnVis=%s, ovShown=%s)",
            i, tostring(bname), tostring(slot), tostring(btn and btn:IsVisible()), tostring(ov:IsShown())))
    end
end

local function UpdateOverlays(dt)
    if not ns.db then return end
    if needsScan then
        ScanActionBars()
    end
    if #activeOverlays == 0 then return end

    local p = ns.db.profile
    if not p.enabled then
        for _, ov in ipairs(activeOverlays) do
            ov:Hide()
        end
        return
    end

    local state = ns.state or ns.RUNNING
    local remaining = (state == ns.RESTING) and (ns.restTimer or 0) or (ns.timeRemaining or 0)
    local total = (state == ns.RESTING) and math.max(1, p.restDuration or 20) or math.max(1, p.workDuration or 1200)
    local safe = (not ns.IsContextSafe) or select(1, ns.IsContextSafe())

    if state == ns.READY_WAITING then
        pulse = pulse + (dt or 0.1)
    else
        pulse = 0
    end

    local label, r, g, b
    if state == ns.READY_WAITING then
        label = safe and "SAFE" or "WAIT"
        local c = safe and ns.GetStateColor(ns.READY_WAITING) or ns.GetStateColor(ns.PREPARE)
        r, g, b = c.r, c.g, c.b
    elseif state == ns.RESTING then
        label = tostring(math.max(0, math.ceil(remaining))) .. "s"
        local c = ns.GetStateColor(ns.RESTING)
        r, g, b = c.r, c.g, c.b
    elseif state == ns.PAUSED then
        label = "PAUSE"
        r, g, b = 0.85, 0.85, 0.90
    elseif state == ns.PREPARE then
        label = ns.FormatTime(remaining)
        local c = ns.GetStateColor(ns.PREPARE)
        r, g, b = c.r, c.g, c.b
    else
        label = ns.FormatTime(remaining)
        r, g, b = 0.95, 0.98, 1.0
    end

    for _, ov in ipairs(activeOverlays) do
        local btn = ov.targetBtn
        if btn and btn:IsVisible() then
            if not ov:IsShown() then
                ov:Show()
            end
            SyncOverlayCooldown(ov, state, remaining, total)

            if ov.pauseDim then
                if state == ns.PAUSED then
                    ov.pauseDim:Show()
                else
                    ov.pauseDim:Hide()
                end
            end

            if ov.pauseIcon then
                local showPause = (state == ns.PAUSED)
                for _, bar in ipairs(ov.pauseIcon) do
                    if showPause then
                        bar:Show()
                    else
                        bar:Hide()
                    end
                end
            end

            if state == ns.PAUSED then
                ov.count:Hide()
                ov.lastText = nil
            else
                if ov.lastText ~= label then
                    ov.lastText = label
                    ov.count:SetText(label)
                end
                ov.count:SetTextColor(r, g, b)
                ov.count:Show()
            end

            if state == ns.READY_WAITING then
                local c = ns.GetStateColor(ns.READY_WAITING)
                local alpha = 0.45 + 0.55 * math.abs(math.sin(pulse * 3))
                SetOverlayBorder(ov, true, c.r, c.g, c.b, alpha)
            elseif state == ns.PREPARE or state == ns.RESTING then
                local c = ns.GetStateColor(state)
                SetOverlayBorder(ov, true, c.r, c.g, c.b, 0.90)
            elseif (ns.taxiPrompt or ns.craftPrompt) and state == ns.RUNNING then
                local c = ns.GetStateColor(ns.PREPARE)
                SetOverlayBorder(ov, true, c.r, c.g, c.b, 0.90)
            else
                SetOverlayBorder(ov, false)
            end

            if ov.badge then
                if ns.taxiPrompt and state == ns.RUNNING then
                    local pc = ns.GetStateColor(ns.PREPARE)
                    ov.badge:SetText("FLY")
                    ov.badge:SetTextColor(pc.r, pc.g, pc.b)
                    ov.badge:Show()
                elseif ns.craftPrompt and state == ns.RUNNING then
                    local pc = ns.GetStateColor(ns.PREPARE)
                    ov.badge:SetText("CRFT")
                    ov.badge:SetTextColor(pc.r, pc.g, pc.b)
                    ov.badge:Show()
                else
                    ov.badge:Hide()
                end
            end
        else
            if ov:IsShown() then
                ov:Hide()
            end
        end
    end
end

local eventFrame = CreateFrame("Frame", "EagleEye20MacroOverlayEvents", UIParent)
ns.SafeRegister(eventFrame, "ACTIONBAR_SLOT_CHANGED")
ns.SafeRegister(eventFrame, "ACTIONBAR_PAGE_CHANGED")
ns.SafeRegister(eventFrame, "UPDATE_BONUS_ACTIONBAR")
ns.SafeRegister(eventFrame, "UPDATE_SHAPESHIFT_FORM")
ns.SafeRegister(eventFrame, "UPDATE_MACROS")
ns.SafeRegister(eventFrame, "PLAYER_ENTERING_WORLD")
ns.SafeRegister(eventFrame, "PLAYER_LOGIN")

eventFrame:SetScript("OnEvent", function()
    needsScan = true
end)

ns.RegisterInit(function()
    needsScan = true
    if hooksecurefunc and GameTooltip and GameTooltip.SetAction then
        hooksecurefunc(GameTooltip, "SetAction", function(tooltip, slot)
            if not ns.db or not IsEagleEyeSlot(slot) then return end
            local state = ns.state or ns.RUNNING
            local statusStr, sr, sg, sb
            if state == ns.PAUSED then
                statusStr = "PAUSED (" .. ns.FormatTime(ns.timeRemaining) .. " left)"
                sr, sg, sb = 0.75, 0.75, 0.80
            elseif state == ns.READY_WAITING then
                statusStr = "BREAK DUE - click to start break!"
                sr, sg, sb = 0.95, 0.35, 0.35
            elseif state == ns.PREPARE then
                statusStr = "Break soon - " .. ns.FormatTime(ns.timeRemaining)
                sr, sg, sb = 0.95, 0.65, 0.10
            elseif state == ns.RESTING then
                statusStr = "Eye break - " .. ns.FormatTime(ns.restTimer)
                sr, sg, sb = 0.0, 0.85, 0.65
            else
                statusStr = "Working - " .. ns.FormatTime(ns.timeRemaining) .. " until break"
                sr, sg, sb = 0.0, 0.85, 0.65
            end
            local clickAction = (state == ns.READY_WAITING or state == ns.PREPARE or ns.taxiPrompt or ns.craftPrompt)
                and "Start Break"
                or (state == ns.PAUSED and "Resume Timer" or "Pause Timer")
            tooltip:AddLine(" ")
            tooltip:AddLine(statusStr, sr, sg, sb)
            tooltip:AddLine("Click: " .. clickAction, 0.85, 0.88, 0.92)
            tooltip:AddLine("Shift+Click: Snooze  |  Ctrl+Click: Reset", 0.65, 0.65, 0.70)
            tooltip:Show()
        end)
    end
    ns.On("Tick", function(dt)
        UpdateOverlays(dt)
    end)
    ns.On("StateChanged", function()
        UpdateOverlays(0)
    end)
    ns.On("TimersChanged", function()
        UpdateOverlays(0)
    end)
    ns.On("SettingsChanged", function()
        UpdateOverlays(0)
    end)
    ns.On("TaxiPrompt", function() UpdateOverlays(0) end)
    ns.On("TaxiEnd", function() UpdateOverlays(0) end)
    ns.On("CraftPrompt", function() UpdateOverlays(0) end)
    ns.On("CraftEnd", function() UpdateOverlays(0) end)
end)
