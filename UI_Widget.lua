local AddonName, ns = ...

local WIDTH, HEIGHT = 180, 52
local EXPANDED_HEIGHT = 76
local AB_SIZE = 38
local BAR_INSET = 2

local f
local countText, headerText, combatText, headerIcon
local barTrack, barFill
local pauseBtn, resetBtn, logBtn, lockBtn
local safeBtn, snooze1Btn, snooze2Btn
local panelElements = {}

local abIcon, abCooldown, abTop, abHighlight, abPushed, abCountText, abBadgeText
local abElements = {}
local isDragging = false
local lastCdState, lastCdTotal, lastCdStart, lastCdExpectedEnd

local tip

local taxiPrompt = false
local craftPrompt = false
local pulse = 0

local function SetSolidColor(tex, r, g, b, a)
    if not tex then return end
    if tex.SetColorTexture then
        tex:SetColorTexture(r, g, b, a or 1)
    else
        tex:SetTexture("Interface\\Buttons\\WHITE8X8")
        tex:SetVertexColor(r, g, b, a or 1)
    end
end

local function ApplyFont(fontString, size)
    if not fontString then return end
    local p = ns.db and ns.db.profile
    local s = size or (p and p.fontSize) or 20
    local outline = p and p.fontOutline
    if outline == "" or outline == "NONE" then outline = "" end
    local path = p and p.fontFace or "Fonts\\FRIZQT__.TTF"

    local ok = pcall(fontString.SetFont, fontString, path, s, outline or "")
    if not ok or not fontString:GetFont() then
        pcall(fontString.SetFontObject, fontString, "GameFontNormalLarge")
        local curPath = fontString:GetFont()
        if curPath then
            pcall(fontString.SetFont, fontString, curPath, s, outline or "")
        end
    end
end

local function UpdateTipPosition()
    if not tip or not tip:IsShown() then return end
    local curX, curY = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    if not scale or scale <= 0 then scale = 1 end
    local x = curX / scale
    local y = curY / scale

    local w = tip:GetWidth() or 120
    local h = tip:GetHeight() or 22
    local screenW = UIParent:GetWidth() or 1920
    local screenH = UIParent:GetHeight() or 1080

    -- Offset from cursor so cursor does not obscure text
    local posX = x + 12
    local posY = y - 12

    -- Horizontal clamping / flip
    if posX + w > screenW - 8 then
        posX = x - w - 8
    end
    if posX < 8 then
        posX = 8
    end

    -- Vertical clamping / flip
    if posY - h < 8 then
        posY = y + h + 12
    end
    if posY > screenH - 8 then
        posY = screenH - 8
    end

    tip:ClearAllPoints()
    tip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", posX, posY)
end

local function MakeTip()
    tip = ns.NewFrame("Frame", "EagleEye20WidgetTip", UIParent)
    tip:SetFrameStrata("TOOLTIP")
    tip:SetClampedToScreen(true)
    tip:EnableMouse(false)
    if tip.SetBackdrop then
        pcall(tip.SetBackdrop, tip, {
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        pcall(tip.SetBackdropColor, tip, 0.08, 0.08, 0.10, 0.95)
        pcall(tip.SetBackdropBorderColor, tip, 0.25, 0.25, 0.30, 1.0)
    end
    local bg = tip:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(tip)
    SetSolidColor(bg, 0.08, 0.08, 0.10, 0.95)
    tip.bg = bg

    tip.text = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tip.text:SetPoint("LEFT", tip, "LEFT", 8, 0)
    tip.text:SetPoint("RIGHT", tip, "RIGHT", -8, 0)

    tip:SetScript("OnUpdate", UpdateTipPosition)
    tip:Hide()
end

local function IsActionButtonStyle()
    local p = ns.db and ns.db.profile
    return p and p.widgetStyle == "ACTION_BUTTON"
end

local function ShowTip(owner, text)
    if not tip then MakeTip() end
    tip.text:SetText(text)
    local w = tip.text:GetStringWidth() or 120
    local h = tip.text:GetStringHeight() or 12
    tip:SetWidth(w + 18)
    tip:SetHeight(math.max(22, h + 10))
    tip:Show()
    UpdateTipPosition()
end

local function HideTip()
    if tip then tip:Hide() end
end

local function GetWidgetTipText()
    local p = ns.db and ns.db.profile
    local lockStatus = (p and p.locked) and "Locked" or "Unlocked"
    if IsActionButtonStyle() then
        local state = ns.state or ns.RUNNING
        local rem = (state == ns.RESTING) and (ns.restTimer or 0) or (ns.timeRemaining or 0)
        local actionLabel = (state == ns.READY_WAITING or state == ns.PREPARE or taxiPrompt or craftPrompt) and "Safe Now" or (state == ns.PAUSED and "Resume" or "Pause")
        return string.format(
            "Eagle Eye 20/20/20 (%s | %s)\nLClick: %s | Shift+LClick: Snooze | Ctrl+RClick: Reset\nRClick: Options | Shift+RClick: %s | Drag: Move",
            ns.FormatTime and ns.FormatTime(rem) or "00:00",
            lockStatus,
            actionLabel,
            (p and p.locked) and "Unlock" or "Lock"
        )
    end
    return "Eagle Eye (" .. lockStatus .. ") | Drag: Move | Shift+RClick: Lock | RClick: Options"
end

local function GetLockBtnTipText()
    local p = ns.db and ns.db.profile
    return (p and p.locked) and "Position Locked (Click to unlock)" or "Position Unlocked (Click to lock)"
end

local function RefreshWidgetTip()
    if not tip or not tip:IsShown() then return end
    if lockBtn and lockBtn:IsMouseOver() then
        ShowTip(lockBtn, GetLockBtnTipText())
    elseif f and f:IsMouseOver() then
        ShowTip(f, GetWidgetTipText())
    end
end

local function MakeButton(parent, label, width, height, tooltipText, onClick)
    local b = ns.NewFrame("Button", nil, parent)
    b:SetWidth(width)
    b:SetHeight(height)
    if b.SetBackdrop then
        pcall(b.SetBackdrop, b, {
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        pcall(b.SetBackdropColor, b, 0.14, 0.16, 0.20, 1.0)
        pcall(b.SetBackdropBorderColor, b, 0.30, 0.35, 0.40, 1.0)
    end

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(b)
    SetSolidColor(bg, 0.14, 0.16, 0.20, 1.0)
    b.bg = bg

    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.label:SetText(label)
    b.label:SetTextColor(0.85, 0.88, 0.92)

    b:SetScript("OnEnter", function(self)
        if self.SetBackdropColor then pcall(self.SetBackdropColor, self, 0.22, 0.26, 0.32, 1.0) end
        SetSolidColor(self.bg, 0.22, 0.26, 0.32, 1.0)
        if tooltipText and tooltipText ~= "" then
            ShowTip(self, tooltipText)
        end
    end)
    b:SetScript("OnLeave", function(self)
        if self.SetBackdropColor then pcall(self.SetBackdropColor, self, 0.14, 0.16, 0.20, 1.0) end
        SetSolidColor(self.bg, 0.14, 0.16, 0.20, 1.0)
        HideTip()
    end)
    b:SetScript("OnClick", onClick)

    return b
end

local function SetWidgetBorderColor(r, g, b, a)
    if not f then return end
    local p = ns.db and ns.db.profile
    local style = (p and p.widgetBorderStyle) or "ACCENT"
    if style == "NONE" then
        if f.SetBackdropBorderColor then pcall(f.SetBackdropBorderColor, f, 0, 0, 0, 0) end
        if f.borders then
            for _, line in ipairs(f.borders) do line:Hide() end
        end
        return
    end
    local thick = (style == "THIN") and 1 or 2
    if f.SetBackdropBorderColor then
        pcall(f.SetBackdropBorderColor, f, r, g, b, a or 1)
    end
    if f.borders then
        for i, line in ipairs(f.borders) do
            line:Show()
            if i <= 2 then
                line:SetHeight(thick)
            else
                line:SetWidth(thick)
            end
            SetSolidColor(line, r, g, b, a or 1)
        end
    end
end

local function ApplyWidgetBackground()
    if not f or not ns.db then return end
    local p = ns.db.profile
    local bgc = type(p.widgetBgColor) == "table" and p.widgetBgColor or { r = 0.06, g = 0.08, b = 0.12 }
    local alpha = tonumber(p.widgetBgAlpha)
    if alpha == nil then alpha = 0.94 end
    if f.SetBackdropColor then
        pcall(f.SetBackdropColor, f, bgc.r or 0.06, bgc.g or 0.08, bgc.b or 0.12, alpha)
    end
    if f.bg then
        SetSolidColor(f.bg, bgc.r or 0.06, bgc.g or 0.08, bgc.b or 0.12, alpha)
    end
end

local function CreateWidget()
    if f then return f end

    f = CreateFrame("Frame", "EagleEye20Widget", UIParent)
    ns.Widget = f
    _G["EagleEye20Widget"] = f

    f:SetWidth(WIDTH)
    f:SetHeight(HEIGHT)
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(10)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)

    if f.SetBackdrop then
        pcall(f.SetBackdrop, f, {
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        pcall(f.SetBackdropColor, f, 0.06, 0.08, 0.12, 0.94)
        pcall(f.SetBackdropBorderColor, f, 0.00, 0.80, 0.60, 1.0)
    end

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    SetSolidColor(bg, 0.06, 0.08, 0.12, 0.94)
    f.bg = bg

    local borders = {}
    local function MakeLine(p1, r1, p2, r2, w, h)
        local line = f:CreateTexture(nil, "BORDER")
        line:SetPoint(p1, f, r1, 0, 0)
        line:SetPoint(p2, f, r2, 0, 0)
        if w then line:SetWidth(w) end
        if h then line:SetHeight(h) end
        SetSolidColor(line, 0.00, 0.80, 0.60, 1.0)
        table.insert(borders, line)
    end
    MakeLine("TOPLEFT", "TOPLEFT", "TOPRIGHT", "TOPRIGHT", nil, 2)
    MakeLine("BOTTOMLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "BOTTOMRIGHT", nil, 2)
    MakeLine("TOPLEFT", "TOPLEFT", "BOTTOMLEFT", "BOTTOMLEFT", 2, nil)
    MakeLine("TOPRIGHT", "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMRIGHT", 2, nil)
    f.borders = borders

    f:SetScript("OnDragStart", function(self)
        if ns.db and not ns.db.profile.locked then
            isDragging = true
            if abPushed then abPushed:Hide() end
            self:StartMoving()
        end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() isDragging = false end)
        else
            isDragging = false
        end
        if not ns.db then return end
        local point, _, relPoint, x, y = self:GetPoint()
        local p = ns.db.profile
        p.widgetPoint = point or "CENTER"
        p.widgetRelPoint = relPoint or "CENTER"
        p.widgetX = math.floor((x or 0) + 0.5)
        p.widgetY = math.floor((y or 0) + 0.5)
    end)
    f:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and IsActionButtonStyle() and abPushed then
            abPushed:Show()
        end
    end)
    f:SetScript("OnMouseUp", function(self, button)
        if abPushed then abPushed:Hide() end
        if isDragging then
            isDragging = false
            return
        end
        if button == "LeftButton" and IsActionButtonStyle() then
            if ns.DoSmartAction then
                ns.DoSmartAction()
            end
            RefreshWidgetTip()
        elseif button == "RightButton" then
            if IsShiftKeyDown() then
                if ns.db then
                    local p = ns.db.profile
                    p.locked = not p.locked
                    ns.Print(p.locked and "Widget locked." or "Widget unlocked.")
                    ns.Fire("SettingsChanged")
                    ns.Fire("ConfigRefresh")
                    RefreshWidgetTip()
                end
            elseif IsControlKeyDown() and IsActionButtonStyle() then
                if ns.ResetTimer then
                    ns.ResetTimer()
                    ns.Print("Timer reset to " .. ns.FormatTime(ns.timeRemaining) .. ".")
                end
                RefreshWidgetTip()
            else
                if ns.OpenConfig then
                    ns.OpenConfig()
                end
            end
        end
    end)
    f:SetScript("OnEnter", function(self)
        if IsActionButtonStyle() and abHighlight then
            abHighlight:Show()
        end
        ShowTip(self, GetWidgetTipText())
    end)
    f:SetScript("OnLeave", function()
        if abHighlight then abHighlight:Hide() end
        if abPushed then abPushed:Hide() end
        HideTip()
    end)

    headerIcon = f:CreateTexture(nil, "ARTWORK")
    headerIcon:SetTexture(ns.MEDIA .. "IconRound")
    headerIcon:SetWidth(12)
    headerIcon:SetHeight(12)
    headerIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -5)

    headerText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    headerText:SetPoint("TOPLEFT", f, "TOPLEFT", 21, -5)
    headerText:SetText("EAGLE EYE")
    headerText:SetTextColor(0.85, 0.85, 0.90, 0.95)

    logBtn = MakeButton(f, "LOG", 22, 13, "Event log and statistics", function()
        if ns.ToggleLog then ns.ToggleLog() end
    end)
    logBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)

    resetBtn = MakeButton(f, "RST", 22, 13, "Reset the work timer", function()
        ns.ResetTimer()
    end)
    resetBtn:SetPoint("TOPRIGHT", logBtn, "TOPLEFT", -2, 0)

    pauseBtn = MakeButton(f, "II", 18, 13, "Pause or resume the timer", function()
        if ns.state == ns.PAUSED then
            ns.ResumeTimer()
        else
            ns.PauseTimer()
        end
    end)
    pauseBtn:SetPoint("TOPRIGHT", resetBtn, "TOPLEFT", -2, 0)

    lockBtn = MakeButton(f, "U", 16, 13, nil, function()
        if not ns.db then return end
        local p = ns.db.profile
        p.locked = not p.locked
        ns.Print(p.locked and "Widget locked." or "Widget unlocked.")
        ns.Fire("SettingsChanged")
        ns.Fire("ConfigRefresh")
        RefreshWidgetTip()
    end)
    lockBtn:HookScript("OnEnter", function(self)
        ShowTip(self, GetLockBtnTipText())
    end)
    lockBtn:SetPoint("TOPRIGHT", pauseBtn, "TOPLEFT", -2, 0)

    countText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    countText:SetPoint("CENTER", f, "CENTER", 0, -2)
    countText:SetText("20:00")
    countText:SetTextColor(0.0, 0.85, 0.65)
    ApplyFont(countText, 20)
    f.countText = countText

    barTrack = f:CreateTexture(nil, "ARTWORK")
    SetSolidColor(barTrack, 0.25, 0.25, 0.30, 0.40)
    barTrack:SetHeight(3)
    barTrack:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 2, 2)
    barTrack:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)

    barFill = f:CreateTexture(nil, "OVERLAY")
    SetSolidColor(barFill, 0.0, 0.85, 0.65, 1)
    barFill:SetHeight(3)
    barFill:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 2, 2)
    barFill:SetWidth(WIDTH - 4)

    combatText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    combatText:SetPoint("BOTTOM", f, "BOTTOM", 0, 10)
    combatText:SetText("IN COMBAT - WAITING")
    combatText:SetTextColor(0.95, 0.30, 0.30)
    combatText:Hide()

    safeBtn = MakeButton(f, "SAFE NOW", 68, 18, "Confirm you are safe and start the break", function()
        if ns.ConfirmSafe(taxiPrompt or craftPrompt) then
            taxiPrompt = false
            craftPrompt = false
        end
    end)
    safeBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 5, 6)

    snooze1Btn = MakeButton(f, "+1M", 42, 18, "Snooze the break by one minute", function()
        ns.Snooze(60)
    end)
    snooze1Btn:SetPoint("BOTTOMLEFT", safeBtn, "BOTTOMRIGHT", 4, 0)

    snooze2Btn = MakeButton(f, "+2M", 42, 18, "Snooze the break by two minutes", function()
        ns.Snooze(120)
    end)
    snooze2Btn:SetPoint("BOTTOMLEFT", snooze1Btn, "BOTTOMRIGHT", 4, 0)

    panelElements = {
        headerIcon, headerText, logBtn, resetBtn, pauseBtn, lockBtn,
        countText, barTrack, barFill, combatText, safeBtn, snooze1Btn, snooze2Btn,
    }

    -- Action Bar Button style elements
    abIcon = f:CreateTexture(nil, "ARTWORK")
    abIcon:SetTexture(ns.MEDIA .. "Icon")
    abIcon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    abIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    abIcon:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    abIcon:Hide()

    local okCd, cd = pcall(CreateFrame, "Cooldown", "EagleEye20WidgetCooldown", f, "CooldownFrameTemplate")
    if not okCd or not cd then
        cd = CreateFrame("Cooldown", "EagleEye20WidgetCooldown", f)
    end
    abCooldown = cd
    abCooldown:SetAllPoints(abIcon)
    if abCooldown.SetDrawEdge then pcall(abCooldown.SetDrawEdge, abCooldown, false) end
    if abCooldown.SetHideCountdownNumbers then pcall(abCooldown.SetHideCountdownNumbers, abCooldown, true) end
    if abCooldown.SetSwipeColor then pcall(abCooldown.SetSwipeColor, abCooldown, 0, 0, 0, 0.35) end
    abCooldown:Hide()

    -- Child frame above the Cooldown swipe so countdown text and badges
    -- always render on top of the radial sweep and stay legible.
    abTop = CreateFrame("Frame", nil, f)
    abTop:SetAllPoints(f)
    abTop:EnableMouse(false)
    abTop:Hide()

    abHighlight = abTop:CreateTexture(nil, "OVERLAY")
    abHighlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    abHighlight:SetBlendMode("ADD")
    abHighlight:SetAllPoints(abIcon)
    abHighlight:Hide()

    abPushed = abTop:CreateTexture(nil, "OVERLAY")
    abPushed:SetTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    abPushed:SetAllPoints(abIcon)
    abPushed:Hide()

    abCountText = abTop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    abCountText:SetPoint("CENTER", abTop, "CENTER", 0, 0)
    abCountText:SetText("20:00")
    ApplyFont(abCountText, 11)
    abCountText:Hide()

    abBadgeText = abTop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    abBadgeText:SetPoint("TOPRIGHT", abTop, "TOPRIGHT", -2, -2)
    abBadgeText:SetText("")
    ApplyFont(abBadgeText, 8)
    abBadgeText:Hide()

    abElements = { abIcon, abCooldown, abTop, abCountText, abBadgeText }

    f:SetScript("OnUpdate", function(_, elapsed)
        if not ns.db then return end
        local p = ns.db.profile
        local state = ns.state or ns.RUNNING
        if state == ns.READY_WAITING then
            pulse = pulse + elapsed
            local color = ns.GetStateColor(ns.READY_WAITING)
            local alpha = 0.45 + 0.55 * math.abs(math.sin(pulse * 3))
            SetWidgetBorderColor(color.r, color.g, color.b, alpha)
        else
            pulse = 0
            local style = (p and p.widgetBorderStyle) or "ACCENT"
            if IsActionButtonStyle() or style == "ACCENT" then
                local color = ns.GetStateColor(state)
                if (taxiPrompt or craftPrompt) and state == ns.RUNNING then
                    color = ns.GetStateColor(ns.PREPARE)
                end
                SetWidgetBorderColor(color.r, color.g, color.b, 0.95)
            else
                local bc = type(p.widgetBorderColor) == "table" and p.widgetBorderColor or { r = 0.00, g = 0.80, b = 0.60 }
                SetWidgetBorderColor(bc.r or 0.00, bc.g or 0.80, bc.b or 0.60, 1.0)
            end
        end
    end)

    f:Hide()
    return f
end

local function SyncActionButtonCooldown(state, remaining, total)
    if not abCooldown then return end
    if state == ns.PAUSED or state == ns.READY_WAITING or total <= 0 or remaining <= 0 then
        if lastCdState ~= state or lastCdTotal ~= 0 then
            if abCooldown.Clear then
                abCooldown:Clear()
            elseif abCooldown.SetCooldown then
                abCooldown:SetCooldown(0, 0)
            end
            lastCdState = state
            lastCdTotal = 0
            lastCdStart = nil
            lastCdExpectedEnd = nil
        end
        return
    end

    local now = GetTime()
    local expectedRem = lastCdExpectedEnd and (lastCdExpectedEnd - now) or -999
    if lastCdState ~= state or lastCdTotal ~= total or math.abs(remaining - expectedRem) > 1.5 then
        local elapsed = math.max(0, total - remaining)
        local start = now - elapsed
        if abCooldown.SetCooldown then
            pcall(abCooldown.SetCooldown, abCooldown, start, total)
        end
        lastCdState = state
        lastCdTotal = total
        lastCdStart = start
        lastCdExpectedEnd = start + total
    end
end

local function IsMacroOnlyStyle()
    local p = ns.db and ns.db.profile
    return p and p.widgetStyle == "MACRO_ONLY"
end

local function ApplyLayout()
    if not f or not ns.db then return end
    local p = ns.db.profile
    if not p.enabled or (p.showWidget == false) or IsMacroOnlyStyle() then
        f:Hide()
        return
    end
    f:ClearAllPoints()
    f:SetPoint(p.widgetPoint or "CENTER", UIParent, p.widgetRelPoint or "CENTER", p.widgetX or 0, p.widgetY or 0)
    f:SetScale(p.widgetScale or 1)
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(10)
    ApplyWidgetBackground()

    if IsActionButtonStyle() then
        f:SetWidth(AB_SIZE)
        f:SetHeight(AB_SIZE)
        for _, el in ipairs(panelElements) do
            if el then el:Hide() end
        end
        if abIcon then abIcon:Show() end
        if abCooldown then
            abCooldown:SetFrameStrata("LOW")
            abCooldown:SetFrameLevel(11)
            abCooldown:Show()
        end
        if abTop then
            abTop:SetFrameStrata("LOW")
            abTop:SetFrameLevel(13)
            abTop:Show()
        end
        if abCountText then
            ApplyFont(abCountText, 11)
            abCountText:Show()
        end
        if abBadgeText then
            ApplyFont(abBadgeText, 8)
        end
    else
        f:SetWidth(WIDTH)
        f:SetHeight(HEIGHT)
        for _, el in ipairs(abElements) do
            if el then el:Hide() end
        end
        if abHighlight then abHighlight:Hide() end
        if abPushed then abPushed:Hide() end
        if headerIcon then headerIcon:Show() end
        if headerText then headerText:Show() end
        if logBtn then logBtn:Show() end
        if resetBtn then resetBtn:Show() end
        if pauseBtn then pauseBtn:Show() end
        if lockBtn then lockBtn:Show() end
        if countText then
            ApplyFont(countText, p.fontSize or 20)
            countText:Show()
        end
        if barTrack then barTrack:Show() end
        if barFill then barFill:Show() end
    end

    f:Show()
    f:Raise()
end

local function Update()
    if not f or not ns.db then return end
    local p = ns.db.profile

    if not p.enabled or (p.showWidget == false) or IsMacroOnlyStyle() then
        f:Hide()
        return
    end
    if not f:IsShown() then
        f:Show()
    end

    local state = ns.state or ns.RUNNING
    local color = ns.GetStateColor(state)
    local combat = ns.InCombat and ns.InCombat() or false

    local remaining = ns.timeRemaining or 0
    if state == ns.RESTING then
        remaining = ns.restTimer or 0
    end

    local safe, reason = true, nil
    if ns.IsContextSafe then
        safe, reason = ns.IsContextSafe()
    else
        safe = not combat
        reason = combat and "IN COMBAT - WAITING" or nil
    end

    if IsActionButtonStyle() then
        local total = (state == ns.RESTING) and math.max(1, p.restDuration or 20) or math.max(1, p.workDuration or 1200)
        SyncActionButtonCooldown(state, remaining, total)

        if abIcon and abIcon.SetDesaturated then
            local dim = (state == ns.PAUSED) or ((state == ns.READY_WAITING or state == ns.PREPARE) and not safe)
            pcall(abIcon.SetDesaturated, abIcon, dim)
        end

        if abCountText then
            if state == ns.READY_WAITING then
                abCountText:SetText(safe and "SAFE" or "WAIT")
                if safe then
                    local rc = ns.GetStateColor(ns.READY_WAITING)
                    abCountText:SetTextColor(rc.r, rc.g, rc.b)
                else
                    local pc = ns.GetStateColor(ns.PREPARE)
                    abCountText:SetTextColor(pc.r, pc.g, pc.b)
                end
            elseif state == ns.RESTING then
                local sc = ns.GetStateColor(ns.RESTING)
                abCountText:SetText(tostring(math.max(0, math.ceil(remaining))) .. "s")
                abCountText:SetTextColor(sc.r, sc.g, sc.b)
            elseif state == ns.PAUSED then
                abCountText:SetText("PAUSE")
                abCountText:SetTextColor(0.85, 0.85, 0.90)
            elseif state == ns.PREPARE then
                local pc = ns.GetStateColor(ns.PREPARE)
                abCountText:SetText(ns.FormatTime(remaining))
                abCountText:SetTextColor(pc.r, pc.g, pc.b)
            else
                abCountText:SetText(ns.FormatTime(remaining))
                abCountText:SetTextColor(0.95, 0.98, 1.0)
            end
        end

        if abBadgeText then
            if taxiPrompt and state == ns.RUNNING then
                local pc = ns.GetStateColor(ns.PREPARE)
                abBadgeText:SetText("FLY")
                abBadgeText:SetTextColor(pc.r, pc.g, pc.b)
                abBadgeText:Show()
            elseif craftPrompt and state == ns.RUNNING then
                local pc = ns.GetStateColor(ns.PREPARE)
                abBadgeText:SetText("CRFT")
                abBadgeText:SetTextColor(pc.r, pc.g, pc.b)
                abBadgeText:Show()
            else
                abBadgeText:Hide()
            end
        end
        return
    end

    countText:SetText(ns.FormatTime(remaining))
    countText:SetTextColor(color.r, color.g, color.b)

    local fraction = 0
    if state == ns.RESTING then
        local rest = math.max(1, p.restDuration or 20)
        fraction = 1 - ((ns.restTimer or 0) / rest)
    else
        local work = math.max(1, p.workDuration or 1200)
        fraction = 1 - ((ns.timeRemaining or 0) / work)
    end
    fraction = math.max(0, math.min(1, fraction))
    barFill:SetWidth(math.max(1, math.floor((WIDTH - 4) * fraction + 0.5)))
    SetSolidColor(barFill, color.r, color.g, color.b, 1)

    if pauseBtn and pauseBtn.label then
        pauseBtn.label:SetText(state == ns.PAUSED and ">" or "II")
    end

    if lockBtn and lockBtn.label then
        local locked = p.locked
        lockBtn.label:SetText(locked and "L" or "U")
        if locked then
            lockBtn.label:SetTextColor(0.95, 0.65, 0.1)
        else
            lockBtn.label:SetTextColor(0.0, 0.85, 0.65)
        end
    end

    local showSafe = (state == ns.PREPARE or state == ns.READY_WAITING or ((taxiPrompt or craftPrompt) and state == ns.RUNNING))
    local showSnooze = (state == ns.PREPARE or state == ns.READY_WAITING)
    local contextBlocked = (state == ns.READY_WAITING or state == ns.PREPARE) and not safe

    if state == ns.RESTING then
        showSafe = false
        showSnooze = false
    end

    if safeBtn and safeBtn.label then
        if (taxiPrompt or craftPrompt) and state == ns.RUNNING then
            safeBtn.label:SetText("BREAK NOW")
        else
            safeBtn.label:SetText("SAFE NOW")
        end
        if showSafe and safe then
            safeBtn:Show()
        else
            safeBtn:Hide()
        end
    end

    if combatText then
        if contextBlocked and reason then
            combatText:SetText(reason)
            combatText:Show()
        else
            combatText:Hide()
        end
    end

    if snooze1Btn and snooze2Btn then
        if showSnooze and not (state == ns.READY_WAITING and not safe) then
            snooze1Btn:Show()
            snooze2Btn:Show()
        else
            snooze1Btn:Hide()
            snooze2Btn:Hide()
        end
    end

    local expanded = showSafe or showSnooze or contextBlocked
    f:SetHeight(expanded and EXPANDED_HEIGHT or HEIGHT)

    if headerText then
        if taxiPrompt then
            local pc = ns.GetStateColor(ns.PREPARE)
            headerText:SetText("TAKE BREAK NOW?")
            headerText:SetTextColor(pc.r, pc.g, pc.b, 1)
        elseif craftPrompt then
            local pc = ns.GetStateColor(ns.PREPARE)
            headerText:SetText("CRAFTING - BREAK?")
            headerText:SetTextColor(pc.r, pc.g, pc.b, 1)
        else
            headerText:SetText("EAGLE EYE")
            headerText:SetTextColor(0.85, 0.85, 0.90, 0.95)
        end
    end
end

-- Create the frame immediately so ns.Widget is NEVER nil
CreateWidget()
ns.ApplyWidgetSettings = ApplyLayout

ns.RegisterInit(function()
    ApplyLayout()
    Update()

    ns.On("Tick", Update)
    ns.On("StateChanged", Update)
    ns.On("TimersChanged", Update)
    ns.On("SettingsChanged", function()
        ApplyLayout()
        Update()
        RefreshWidgetTip()
    end)
    ns.On("CombatStart", Update)
    ns.On("CombatEnd", Update)
    ns.On("DeathStart", Update)
    ns.On("DeathEnd", Update)
    ns.On("VehicleChanged", Update)
    ns.On("CinematicStart", Update)
    ns.On("CinematicStop", Update)
    ns.On("TaxiPrompt", function()
        taxiPrompt = true
        Update()
    end)
    ns.On("TaxiEnd", function()
        taxiPrompt = false
        Update()
    end)
    ns.On("CraftPrompt", function()
        craftPrompt = true
        Update()
    end)
    ns.On("CraftEnd", function()
        craftPrompt = false
        Update()
    end)
end)
