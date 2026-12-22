local AddonName, ns = ...

local SetSolidColor = ns.SetSolidColor

local EXERCISES = {
    {
        title = "NECK & SHOULDER RESET",
        body = "Roll your shoulders back 5 times, then gently tilt your head left and right.",
    },
    {
        title = "WRIST & HAND FLEX",
        body = "Stretch both arms out, spread your fingers wide, and rotate your wrists slowly.",
    },
    {
        title = "POSTURE & SPINE CHECK",
        body = "Unclench your jaw, drop your shoulders, sit tall, and take one slow deep breath.",
    },
    {
        title = "BLINK & RELAX",
        body = "Blink slowly 5 times to refresh tear film and relax your brow before resuming.",
    },
}

local exerciseIdx = 0
local exerciseFrame
local exerciseTimer = 0
local hydrationFrame

local function MakeFlatButton(parent, label, width, height, onClick)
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
        pcall(b.SetBackdropBorderColor, b, 0.28, 0.32, 0.38, 1.0)
    end
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(b)
    SetSolidColor(bg, 0.14, 0.16, 0.20, 1.0)
    b.bg = bg

    local txt = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    txt:SetPoint("CENTER")
    txt:SetText(label)
    txt:SetTextColor(0.90, 0.92, 0.96)
    b.label = txt

    b:SetScript("OnEnter", function(self)
        if self.SetBackdropColor then pcall(self.SetBackdropColor, self, 0.22, 0.26, 0.32, 1.0) end
        SetSolidColor(self.bg, 0.22, 0.26, 0.32, 1.0)
    end)
    b:SetScript("OnLeave", function(self)
        if self.SetBackdropColor then pcall(self.SetBackdropColor, self, 0.14, 0.16, 0.20, 1.0) end
        SetSolidColor(self.bg, 0.14, 0.16, 0.20, 1.0)
    end)
    b:SetScript("OnClick", onClick)
    return b
end

local function CreateToastFrame(name, width, height, accentR, accentG, accentB, yOffset)
    local f = ns.NewFrame("Frame", name, UIParent)
    f:SetWidth(width)
    f:SetHeight(height)
    f:SetPoint("TOP", UIParent, "TOP", 0, yOffset)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    if f.SetBackdrop then
        pcall(f.SetBackdrop, f, {
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        pcall(f.SetBackdropColor, f, 0.07, 0.08, 0.11, 0.94)
        pcall(f.SetBackdropBorderColor, f, accentR, accentG, accentB, 0.95)
    end
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    SetSolidColor(bg, 0.07, 0.08, 0.11, 0.94)

    local bar = f:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    bar:SetHeight(3)
    SetSolidColor(bar, accentR, accentG, accentB, 1.0)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.MEDIA .. "IconRound")
    icon:SetWidth(22)
    icon:SetHeight(22)
    icon:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -14)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 42, -13)
    title:SetTextColor(accentR, accentG, accentB)
    f.title = title

    local body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", f, "TOPLEFT", 42, -31)
    body:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    body:SetJustifyH("LEFT")
    body:SetTextColor(0.88, 0.90, 0.94)
    f.body = body

    f:Hide()
    return f
end

local function EnsureExerciseFrame()
    if exerciseFrame then return exerciseFrame end
    local f = CreateToastFrame("EagleEye20ExerciseToast", 330, 92, 0.00, 0.80, 0.60, -110)

    local doneBtn = MakeFlatButton(f, "Done", 64, 20, function()
        f:Hide()
    end)
    doneBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 8)

    local nextBtn = MakeFlatButton(f, "Next tip", 64, 20, function()
        exerciseIdx = (exerciseIdx % #EXERCISES) + 1
        local ex = EXERCISES[exerciseIdx]
        f.title:SetText("POST-BREAK: " .. ex.title)
        f.body:SetText(ex.body)
        exerciseTimer = 14
        f.lastShownSec = 14
        if f.timerText then
            f.timerText:SetText("Auto-hides in 14s")
        end
    end)
    nextBtn:SetPoint("RIGHT", doneBtn, "LEFT", -6, 0)

    local timerText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    timerText:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 42, 12)
    f.timerText = timerText
    f.lastShownSec = -1

    f:SetScript("OnUpdate", function(self, elapsed)
        exerciseTimer = exerciseTimer - elapsed
        if exerciseTimer <= 0 then
            self.lastShownSec = -1
            self:Hide()
            return
        end
        local sec = math.ceil(exerciseTimer)
        if sec ~= self.lastShownSec and self.timerText then
            self.lastShownSec = sec
            self.timerText:SetText("Auto-hides in " .. tostring(sec) .. "s")
        end
    end)

    exerciseFrame = f
    return f
end

local function ShowPostBreakExercise(force)
    if not ns.db then return end
    if not force and not ns.db.profile.postBreakExercise then return end
    if not force and ns.InCombat and ns.InCombat() then return end

    local f = EnsureExerciseFrame()
    exerciseIdx = (exerciseIdx % #EXERCISES) + 1
    local ex = EXERCISES[exerciseIdx]
    f.title:SetText("POST-BREAK: " .. ex.title)
    f.body:SetText(ex.body)
    exerciseTimer = 14
    f.lastShownSec = 14
    if f.timerText then
        f.timerText:SetText("Auto-hides in 14s")
    end
    f:Show()
end

local function EnsureHydrationFrame()
    if hydrationFrame then return hydrationFrame end
    local f = CreateToastFrame("EagleEye20HydrationToast", 330, 96, 0.25, 0.72, 1.00, -214)
    f.title:SetText("HOURLY HYDRATION & POSTURE CHECK")
    f.body:SetText("Take a sip of water, stand up for a moment, and reset your spine posture.")

    local doneBtn = MakeFlatButton(f, "Done", 64, 20, function()
        f:Hide()
        if ns.DismissHydration then ns.DismissHydration() end
    end)
    doneBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 8)

    local snoozeBtn = MakeFlatButton(f, "+10m", 54, 20, function()
        f:Hide()
        if ns.SnoozeHydration then ns.SnoozeHydration(10) end
    end)
    snoozeBtn:SetPoint("RIGHT", doneBtn, "LEFT", -6, 0)

    hydrationFrame = f
    return f
end

local function ShowHydrationToast()
    if ns.InCombat and ns.InCombat() then return end
    local f = EnsureHydrationFrame()
    f:Show()
end

ns.RegisterInit(function()
    ns.On("BreakEnd", function()
        ShowPostBreakExercise(false)
    end)
    ns.On("ShowPostBreakExercise", function(force)
        ShowPostBreakExercise(force)
    end)
    ns.On("HydrationDue", function()
        ShowHydrationToast()
    end)
    ns.On("HydrationDismissed", function()
        if hydrationFrame and hydrationFrame:IsShown() then
            hydrationFrame:Hide()
        end
    end)
    ns.On("CombatStart", function()
        if exerciseFrame and exerciseFrame:IsShown() then exerciseFrame:Hide() end
        if hydrationFrame and hydrationFrame:IsShown() then hydrationFrame:Hide() end
    end)
    ns.On("CombatEnd", function()
        if ns.hydrationDue then
            ShowHydrationToast()
        end
    end)
end)
