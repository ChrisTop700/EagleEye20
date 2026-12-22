local AddonName, ns = ...

local PRESET_ITEMS = {}
for _, key in ipairs(ns.PRESET_ORDER) do
    table.insert(PRESET_ITEMS, { text = key, value = key })
end

local ABORT_ITEMS = {
    { text = "Pause at ready gate", value = "PAUSE" },
    { text = "Reset work timer", value = "RESET" },
}

local OUTLINE_ITEMS = {
    { text = "None", value = "NONE" },
    { text = "Outline", value = "OUTLINE" },
    { text = "Thick outline", value = "THICKOUTLINE" },
    { text = "Monochrome", value = "MONOCHROME" },
}

local FONT_ITEMS = {
    { text = "Friz Quadrata", value = "Fonts\\FRIZQT__.TTF" },
    { text = "Arial Narrow", value = "Fonts\\ARIALN.TTF" },
    { text = "Skurri", value = "Fonts\\skurri.ttf" },
    { text = "Morpheus", value = "Fonts\\MORPHEUS.TTF" },
}

local MINIMAP_SHAPE_ITEMS = {
    { text = "Auto-detect shape", value = "AUTO" },
    { text = "Round minimap", value = "ROUND" },
    { text = "Square minimap", value = "SQUARE" },
}

local WIDGET_STYLE_ITEMS = {
    { text = "Standard Panel", value = "PANEL" },
    { text = "Action Bar Button", value = "ACTION_BUTTON" },
    { text = "Action Bar Macro Only", value = "MACRO_ONLY" },
}

local OVERLAY_STYLE_ITEMS = {
    { text = "Solid Blackout", value = "SOLID" },
    { text = "Soft Dimming Vignette", value = "VIGNETTE" },
}

local BORDER_STYLE_ITEMS = {
    { text = "Accent (State Color)", value = "ACCENT" },
    { text = "Thick (2px Custom)", value = "THICK" },
    { text = "Thin (1px Custom)", value = "THIN" },
    { text = "None (Borderless)", value = "NONE" },
}

local READY_REPEAT_ITEMS = {
    { text = "Off (Play once)", value = 0 },
    { text = "Every 30 seconds", value = 30 },
    { text = "Every 60 seconds", value = 60 },
    { text = "Every 2 minutes", value = 120 },
}

local SOUND_ITEMS = {
    { text = "Raid Warning", value = "Sound\\Interface\\RaidWarning.wav" },
    { text = "Ready Check", value = "Sound\\Interface\\ReadyCheck.wav" },
    { text = "Map Ping", value = "Sound\\Interface\\MapPing.wav" },
    { text = "Level Up", value = "Sound\\Interface\\LevelUp.wav" },
    { text = "Alarm Clock", value = "Sound\\Interface\\AlarmClockWarning3.wav" },
    { text = "Tell / Whisper", value = "Sound\\Interface\\iTellMessage.wav" },
    { text = "PVP Queue Ready", value = "Sound\\Interface\\PVPThroughQueue.wav" },
    { text = "Auction Window", value = "Sound\\Interface\\AuctionWindowOpen.wav" },
    { text = "Error / Buzz", value = "Sound\\Interface\\Error.wav" },
    { text = "None (Mute)", value = "" },
}

local SetSolidColor = ns.SetSolidColor

-- Assign only our own key. The Blizzard-owned StaticPopupDialogs table is
-- shared with secure popup code (including the ESC-close path), so never
-- replace the table itself or touch Blizzard entries in it.
if not StaticPopupDialogs then StaticPopupDialogs = {} end
StaticPopupDialogs["EAGLEEYE20_CONFIRM_OVERWRITE"] = StaticPopupDialogs["EAGLEEYE20_CONFIRM_OVERWRITE"] or {
    text = "Key [%s] is already bound to:\n\"%s\"\n\nOverwrite it for Safe Now? (Bindings apply after one more click.)",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(self)
        if self.applyFunc then
            self.applyFunc()
        end
    end,
    OnCancel = function(self)
        if self.cancelFunc then
            self.cancelFunc()
        end
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
}

StaticPopupDialogs["EAGLEEYE20_CONFIRM_DEFAULTS"] = StaticPopupDialogs["EAGLEEYE20_CONFIRM_DEFAULTS"] or {
    text = "Reset all settings in the active profile (\"%s\") back to factory defaults?\n\nLifetime statistics and event logs will be preserved.",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function()
        if ns.ResetProfileToDefaults then
            ns.ResetProfileToDefaults()
        end
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
}

local function Profile()
    return ns.db and ns.db.profile
end

-- Blizzard template names differ between builds; try each in order and fall
-- back to a plain frame so a missing template can never break the page.
local function Make(kind, name, parent, ...)
    for i = 1, select("#", ...) do
        local template = select(i, ...)
        if template then
            local ok, f = pcall(CreateFrame, kind, name, parent, template)
            if ok and f then return f end
        end
    end
    return CreateFrame(kind, name, parent)
end

-- Hover descriptions: what each option does and how changing it affects you.
-- Keyed by widget id; applied automatically by the Make* helpers below.
local TIPS = {
    Enabled = "Master switch for the timer.\n\nOn: the work countdown runs and eye breaks are prompted.\nOff: the timer pauses and no warnings or breaks happen.",
    AFK = "Resets the work countdown if you are flagged AFK for 60 seconds or more.\n\nOn: stepping away from the keyboard counts as a rest, so you are not nagged right after you return.\nOff: the timer keeps counting down while AFK.",
    Taxi = "While on a flight path with under 5 minutes left, shows a Take Break Now button.\n\nOn: you can use a flight as your break.\nOff: flights never prompt you.",
    Crafting = "While batch-crafting tradeskill items with under 5 minutes left, shows a BREAK NOW prompt.\n\nOn: lets you take an eye break during long crafting queues.\nOff: crafting never prompts you.",
    WidgetBgAlpha = "Transparency of the floating widget background.\n\nLower = more see-through. Higher = more opaque.",
    WidgetBorderStyle = "Controls how the floating widget border is drawn.\n\nAccent: uses the active timer state color.\nThick / Thin: uses your Custom Border Color.\nNone: borderless look.",
    HydrationInterval = "Minutes between hourly hydration and posture reminders.\n\nRuns independently of the 20-minute eye break timer.",
    ComplianceTarget = "Your target break compliance percentage.\n\nUsed to color your compliance rate in the Event Log and unlock the Marathon Gamer milestone.",
    Inn = "When a break is due and you are in an inn or rested city, the break starts automatically.\n\nOn: no need to confirm it is safe; the screen dims right away.\nOff: you always confirm the break yourself.",
    HoldDeath = "Holds break prompts while you are dead or running back as a ghost.\n\nOn: shows DEAD / GHOST - WAITING and the break waits until you are alive.\nOff: a break can start while you are dead.",
    HoldVehicle = "Holds break prompts while you are in a vehicle.\n\nOn: shows IN VEHICLE - WAITING and the break waits until you exit.\nOff: a break can start while in a vehicle.",
    Absence = "How long you must be away from the game (logged out, restarting, or disconnected) before the work timer resets to full.\n\nShorter than this: the timer resumes where it left off, minus the time you were away. A due break stays due.\nThis long or longer: counts as a real break and the timer starts fresh.\n\nLower = resets more readily. Higher = a long absence still counts against you.",
    Abort = "What happens when you cancel a break early.\n\nPause at ready gate: the break stays due and the timer waits until you confirm.\nReset work timer: skips the break and starts a full work countdown.",
    Preset = "Picks the work / rest cycle: minutes of work, seconds of rest, and distance to look.\n\nChanging it restarts the work timer. Choose CUSTOM to use the custom sliders below.",
    CustomWork = "Work time between breaks, in minutes. Only used when the preset is CUSTOM.\n\nHigher = fewer breaks, more eye strain. Lower = more frequent breaks.",
    CustomRest = "Length of each eye break, in seconds. Only used when the preset is CUSTOM.\n\nHigher = longer screen blackout each break.",
    CustomDistance = "Distance in feet you are told to look at during a break. Only used when the preset is CUSTOM.\n\nOnly changes the on-screen and chat instruction text; it does not affect timing.",
    Warning = "How many seconds before a break the warning appears and its sound plays.\n\nHigher = more time to finish what you are doing. Lower = less notice before the screen dims.",
    Snooze = "How long a snooze delays a due break, in seconds.\n\nHigher = each snooze buys more time before you are asked again.",
    ShowWidget = "Shows the small floating countdown on your screen.\n\nOff: hides it; you can still use the minimap button and slash commands.",
    Locked = "Locks the floating countdown in place.\n\nOn: it cannot be dragged by accident.\nOff: drag it with the mouse to reposition it.",
    Minimap = "Shows the Eagle Eye icon by your minimap.\n\nOff: hides it; the timer and floating widget are unaffected.",
    Scale = "Size of the floating countdown widget.\n\nHigher = larger and easier to read. Lower = more compact.",
    OverlayStyle = "Look of the screen during a break.\n\nSolid Blackout: fully covers the screen.\nSoft Dimming Vignette: dims the edges so you can still see the center.",
    BreakOpacity = "How dark the break overlay is.\n\nHigher = closer to fully opaque. Lower = more of the game stays visible.",
    FontFace = "Font used for the break countdown text. Changes how the countdown looks only.",
    FontSize = "Size of the break countdown text.\n\nHigher = larger, easier to read from a distance.",
    Outline = "Outline style on the break countdown text.\n\nThicker outlines are easier to read on bright backgrounds.",
    MinimapShape = "Tells the minimap button how to sit on your minimap edge.\n\nAuto-detect works for most UIs. Pick Round or Square if the button floats off the edge with a custom minimap.",
    WidgetStyle = "Chooses how Eagle Eye is displayed on your screen.\n\nStandard Panel: regular floating rectangular widget with separate Pause, Reset, Lock, and Log buttons.\nAction Bar Button: compact 38x38 square floating button with icon, cooldown sweep, and click shortcuts designed to sit alongside your action bars.\nAction Bar Macro Only: hides the floating widget so you can run Eagle Eye directly from a real Action Bar button using the Grab Action Bar Macro button.",
    Sounds = "Master switch for all sound alerts.\n\nOff: every warning, ready, start, end and cancel sound is muted.",
    SoundWarning = "Sound played when the pre-break warning begins. Choose None (Mute) to silence this alert only.",
    SoundReady = "Sound played when a break is due and waiting for you. Choose None (Mute) to silence this alert only.",
    SoundStart = "Sound played when the break begins and the screen dims. Choose None (Mute) to silence this alert only.",
    SoundEnd = "Sound played when a break finishes. Choose None (Mute) to silence this alert only.",
    SoundCombat = "Sound played when a break is cancelled because you entered combat. Choose None (Mute) to silence this alert only.",
    SoundReadyRepeat = "How often the ready chime repeats while a break is due and you have not started it.\n\nOff plays it once. Shorter intervals are harder to ignore but more annoying.",
    AnnounceParty = "Sends your break start and end messages to party chat.\n\nOn: groupmates know why you stepped away.\nOff: nothing is sent to the party.",
    AnnounceSolo = "Also shows the start and end messages in your own chat window when you are not in a group.\n\nOff: solo breaks show no chat message.",
    AnnounceRaid = "Also sends break messages to raid chat when you are in a raid.\n\nOff: no messages go to the raid, even if party announcing is on.",
    AnnounceEnd = "Announces when the break ends as well as when it starts.\n\nOff: only the start message is sent.",
    StartMsg = "Text sent when a break starts. {distance} and {rest} are replaced with your distance and rest length. Press Enter to save.",
    EndMsg = "Text sent when a break ends. {rest} is replaced with your rest length. Press Enter to save.",
}

local BUTTON_TIPS = {
    ["Test Break"] = "Starts a short 5-second test break so you can preview the overlay and sounds.\n\nDoes not change your real work timer settings.",
    ["Show / Center Widget"] = "Shows the floating countdown and moves it back to the center of the screen and resets its scale to 1. Useful if it was dragged off-screen.",
    ["Open Event Log"] = "Opens the event log of warnings, breaks, interruptions and timer restores.",
    ["Reset Minimap"] = "Puts the minimap button back at its default position.",
    ["Reset Stats"] = "Clears your break statistics (completed, interrupted and aborted counts). This cannot be undone.",
    ["Grab Action Bar Macro"] = "Creates (or updates) an EagleEye20 macro and picks it up onto your cursor so you can drop it into any Action Bar button slot.\n\nMacro click behavior:\n- Normal click: Safe Now (when due/flying) or Pause / Resume\n- Shift + click: Snooze\n- Ctrl + click: Reset timer",
    ["404,-646"] = "Click, then press a key to bind the Safe Now action (confirms it is safe to start a break). Changes your key bindings.",
}

local function AttachTip(frame, text)
    if not frame or not text then return end
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function MakeCheckbox(parent, refs, id, label, x, y, get, set, tipText)
    local cb = Make("CheckButton", "EagleEye20Check" .. id, parent,
        "UICheckButtonTemplate", "InterfaceOptionsCheckButtonTemplate", "SettingsCheckboxTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    -- Blizzard templates may ship handlers that expect an internal setting
    -- object; ours drive the state directly, so drop any inherited handlers.
    cb:SetScript("OnEnter", nil)
    cb:SetScript("OnLeave", nil)
    cb:SetScript("OnClick", nil)

    local text = cb.Text or _G[cb:GetName() and (cb:GetName() .. "Text") or ""]
    if not text then
        text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        cb.Text = text
    end
    text:SetText(label)
    text:SetTextColor(0.9, 0.9, 0.9)
    cb:SetHitRectInsets(0, -150, 0, 0)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
    end)
    tipText = TIPS[id] or tipText
    if tipText then
        cb:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tipText, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:HookScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end
    table.insert(refs, function()
        if ns.db then
            cb:SetChecked(get() and true or false)
        end
    end)
    return cb
end

local function MakeSlider(parent, refs, id, label, x, y, minv, maxv, step, fmt, get, set, width)
    local name = "EagleEye20Slider" .. id
    local s = Make("Slider", name, parent,
        "OptionsSliderTemplate", "UISliderTemplate", "MinimalSliderTemplate")
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 18)
    s:SetWidth(width or 175)

    if name and _G[name .. "Text"] then
        _G[name .. "Text"]:Hide()
    end
    local low = name and _G[name .. "Low"]
    local high = name and _G[name .. "High"]
    if low then low:SetText("") end
    if high then high:SetText("") end

    local labelText = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    labelText:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    labelText:SetWidth((width or 175) + 30)
    labelText:SetJustifyH("LEFT")
    labelText:SetTextColor(0.9, 0.9, 0.9)

    AttachTip(s, TIPS[id])

    local updating = false

    local function paint(v)
        labelText:SetText(fmt(v))
    end

    s:SetScript("OnValueChanged", function(_, value)
        if updating then return end
        local v = math.floor(value / step + 0.5) * step
        paint(v)
        set(v)
    end)

    table.insert(refs, function()
        if not ns.db then return end
        updating = true
        s:SetMinMaxValues(minv, maxv)
        if s.SetValueStep then s:SetValueStep(step) end
        if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
        s:SetValue(get())
        updating = false
        paint(get())
    end)

    return s
end

local function MakeDropdown(parent, refs, id, label, x, y, width, items, get, set)
    local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    lbl:SetText(label)
    lbl:SetTextColor(0.9, 0.9, 0.9)

    local dd = Make("Frame", "EagleEye20Drop" .. id, parent, "UIDropDownMenuTemplate")
    dd:SetPoint("TOPLEFT", parent, "TOPLEFT", x - 16, y - 14)
    UIDropDownMenu_SetWidth(dd, width)
    AttachTip(dd, TIPS[id])
    AttachTip(_G["EagleEye20Drop" .. id .. "Button"], TIPS[id])

    local function GetItemList()
        local list = {}
        local found = false
        local current = get and get()
        for _, item in ipairs(items) do
            table.insert(list, item)
            if item.value == current then
                found = true
            end
        end
        if not found and current and current ~= "" then
            local shortName = tostring(current):match("([^\\/]+)%.%w+$") or tostring(current):match("([^\\/]+)$") or tostring(current)
            table.insert(list, { text = "Custom (" .. shortName .. ")", value = current })
        end
        return list
    end

    local function GetLabelForValue(val)
        local list = GetItemList()
        for _, item in ipairs(list) do
            if item.value == val then
                return item.text
            end
        end
        return tostring(val or "")
    end

    UIDropDownMenu_Initialize(dd, function()
        local current = get()
        local list = GetItemList()
        for _, item in ipairs(list) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = item.text
            info.value = item.value
            info.checked = (current == item.value)
            info.func = function()
                set(item.value)
                UIDropDownMenu_SetSelectedValue(dd, item.value)
                UIDropDownMenu_SetText(dd, item.text)
                CloseDropDownMenus()
            end
            UIDropDownMenu_AddButton(info)
        end
    end)

    table.insert(refs, function()
        if ns.db then
            local value = get()
            UIDropDownMenu_SetSelectedValue(dd, value)
            UIDropDownMenu_SetText(dd, GetLabelForValue(value))
        end
    end)

    return dd
end

local function MakeEditbox(parent, refs, id, label, x, y, width, get, set)
    local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    lbl:SetText(label)
    lbl:SetTextColor(0.85, 0.85, 0.88)

    local eb = Make("EditBox", "EagleEye20Edit" .. id, parent, "InputBoxTemplate")
    eb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 16)
    eb:SetWidth(width)
    eb:SetHeight(20)
    eb:SetAutoFocus(false)
    AttachTip(eb, TIPS[id])
    eb:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        set(self:GetText() or "")
    end)
    eb:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    table.insert(refs, function()
        if ns.db and not eb:HasFocus() then
            eb:SetText(get() or "")
        end
    end)

    return eb
end

local function MakePanelButton(parent, label, x, y, width, onClick)
    local b = Make("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetWidth(width)
    b:SetHeight(22)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    AttachTip(b, BUTTON_TIPS[label] or BUTTON_TIPS[x .. "," .. y])
    return b
end

local function RefreshPanel(panel)
    if not ns.db or not panel._refreshers then return end
    for _, fn in ipairs(panel._refreshers) do
        fn()
    end
end

local function SetProfileValue(key, after)
    return function(v)
        if not ns.db then return end
        ns.db.profile[key] = v
        if after then after(v) end
        ns.Fire("SettingsChanged")
    end
end

local function SetCustomValue(key)
    return function(v)
        if not ns.db then return end
        ns.db.profile[key] = v
        ns.db.profile.preset = "CUSTOM"
        ns.ApplyPreset()
        ns.Fire("TimersChanged")
        ns.Fire("ConfigRefresh")
    end
end

local function HookPanelLifecycle(panel)
    panel:SetScript("OnShow", function()
        RefreshPanel(panel)
    end)
    ns.On("ConfigRefresh", function()
        if panel:IsShown() then RefreshPanel(panel) end
    end)
    panel.okay = function() end
    panel.cancel = function()
        RefreshPanel(panel)
    end
    panel.default = function()
        RefreshPanel(panel)
    end
end

-- Wraps a page's controls in a scroll frame so the page still fits when the
-- Settings canvas is smaller than the content, with full mouse wheel scrolling.
local function ScrollablePanel(panel, height)
    local scrollName = (panel:GetName() or "EagleEye20Panel") .. "Scroll"
    local scroll = CreateFrame("ScrollFrame", scrollName, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 10)

    local scrollBar = _G[scrollName .. "ScrollBar"]
    scroll.ScrollBar = scrollBar

    local function OnScrollWheel(self, delta)
        local sb = scroll.ScrollBar
        if sb then
            local minVal, maxVal = sb:GetMinMaxValues()
            if maxVal and maxVal > (minVal or 0) then
                local current = sb:GetValue() or 0
                local step = 36
                if delta > 0 then
                    sb:SetValue(math.max(minVal, current - step))
                else
                    sb:SetValue(math.min(maxVal, current + step))
                end
                return
            end
        end

        local current = scroll:GetVerticalScroll() or 0
        local maxRange = scroll:GetVerticalScrollRange() or 0
        local step = 36
        if delta > 0 then
            scroll:SetVerticalScroll(math.max(0, current - step))
        else
            scroll:SetVerticalScroll(math.min(maxRange, current + step))
        end
    end

    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", OnScrollWheel)

    local content = CreateFrame("Frame", scrollName .. "Content", scroll)
    content:SetSize(580, height)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, width)
        if width and width > 0 then content:SetWidth(width) end
    end)

    content:EnableMouseWheel(true)
    content:SetScript("OnMouseWheel", function(_, delta)
        OnScrollWheel(scroll, delta)
    end)

    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta)
        OnScrollWheel(scroll, delta)
    end)

    panel.ScrollFrame = scroll
    return content
end

-- Creates a settings canvas page.
--
-- The page must be explicitly hidden: the Settings API reparents and shows it
-- when the category is selected, but until then a shown page would leave its
-- clickable children (check buttons, buttons, scrollbar) floating over the
-- native UI, making menus unclickable while chat and movement still work.
local function CreatePage(name, title)
    local panel = CreateFrame("Frame", name, UIParent)
    panel.name = title
    panel._refreshers = {}
    panel:Hide()
    return panel, panel._refreshers
end

local function RegisterPanel(panel, parentCategory)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        if parentCategory then
            -- Subcategories attach directly to parent; never call RegisterAddOnCategory on them (causes taint)
            return Settings.RegisterCanvasLayoutSubcategory(parentCategory, panel, panel.name)
        end
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        if Settings.RegisterAddOnCategory then
            Settings.RegisterAddOnCategory(category)
        end
        return category
    end
    if InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
        return panel
    end
    return panel
end

local function CreateMainPanel()
    local panel, refs = CreatePage("EagleEye20MainOptions", "Eagle Eye 20/20/20")

    local page = ScrollablePanel(panel, 860)

    -- Header: 48x48 Addon Icon with Title and Subtitle (Logo kept off options)
    local icon = page:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.MEDIA .. "Icon")
    icon:SetWidth(48)
    icon:SetHeight(48)
    icon:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -10)

    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 14, -4)
    title:SetText("Eagle Eye 20/20/20")

    local subtitle = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("Combat-aware eye strain timer. 20 min work, 20 sec rest, 20 ft away.")
    subtitle:SetTextColor(0.7, 0.7, 0.74)

    -- Symmetrical 3-Column Coordinates
    local col1_x = 16
    local col2_x = 210
    local col3_x = 404
    local COL_W = 175
    local DROP_W = 155

    local function MakeSectionHeader(titleText, y)
        local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", page, "TOPLEFT", col1_x, y)
        h:SetText(titleText)
        h:SetTextColor(0.0, 0.85, 0.65)

        local line = page:CreateTexture(nil, "ARTWORK")
        line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -3)
        line:SetSize(568, 1)
        SetSolidColor(line, 0.25, 0.25, 0.30, 0.6)
        return h
    end

    -- =========================================================================
    -- GROUP 1: AUTOMATION & SAFETY
    -- =========================================================================
    MakeSectionHeader("AUTOMATION & SAFETY", -76)

    MakeCheckbox(page, refs, "Enabled", "Enable timer", col1_x, -102,
        function() return Profile().enabled end,
        function(v) ns.SetEnabled(v) end,
        "Turns the whole eye strain timer on or off.")

    MakeCheckbox(page, refs, "AFK", "Auto-reset after 60s AFK", col2_x, -102,
        function() return Profile().autoResetOnAFK end,
        SetProfileValue("autoResetOnAFK"),
        "Resets the work timer if you have been flagged AFK for a minute or more.")

    MakeCheckbox(page, refs, "Taxi", "Prompt on flight paths", col3_x, -102,
        function() return Profile().promptOnTaxi end,
        SetProfileValue("promptOnTaxi"),
        "Offers a Take Break Now button when flying with under 5 minutes left.")

    MakeCheckbox(page, refs, "Inn", "Auto-start in sanctuary/inn", col1_x, -134,
        function() return Profile().autoStartInInn end,
        SetProfileValue("autoStartInInn"),
        "Starts the eye break blackout automatically when due inside an inn or rested city.")

    MakeCheckbox(page, refs, "HoldDeath", "Hold break while dead", col2_x, -134,
        function() return Profile().holdOnDeath ~= false end,
        SetProfileValue("holdOnDeath"),
        "Displays DEAD / GHOST - WAITING and suppresses break prompts while dead or corpse-running.")

    MakeCheckbox(page, refs, "HoldVehicle", "Hold break in vehicle", col3_x, -134,
        function() return Profile().holdOnVehicle ~= false end,
        SetProfileValue("holdOnVehicle"),
        "Displays IN VEHICLE - WAITING and holds break prompts while in a vehicle.")

    MakeSlider(page, refs, "Absence", "Absence reset", col2_x, -168, 1, 60, 1,
        function(v) return string.format("Reset after away: %d min", v) end,
        function() return math.floor((Profile().absenceResetSeconds or 300) / 60 + 0.5) end,
        function(v)
            if not ns.db then return end
            ns.db.profile.absenceResetSeconds = math.floor(v) * 60
            ns.Fire("SettingsChanged")
        end, COL_W)

    MakeDropdown(page, refs, "Abort", "When break cancelled", col1_x, -168, DROP_W,
        ABORT_ITEMS,
        function() return Profile().abortAction end,
        SetProfileValue("abortAction"))

    MakeCheckbox(page, refs, "Crafting", "Prompt during batch crafting", col3_x, -172,
        function() return Profile().promptOnCrafting ~= false end,
        SetProfileValue("promptOnCrafting"),
        "Offers a BREAK NOW prompt when batch-crafting tradeskill items with under 5 minutes left.")

    -- =========================================================================
    -- GROUP 2: TIMER PRESETS & DURATIONS
    -- =========================================================================
    MakeSectionHeader("TIMER PRESETS & DURATIONS", -226)

    MakeDropdown(page, refs, "Preset", "Timer preset (work / distance / rest)", col1_x, -254, DROP_W,
        PRESET_ITEMS,
        function() return Profile().preset end,
        function(v)
            ns.SetPreset(v)
            RefreshPanel(panel)
        end)

    MakeSlider(page, refs, "CustomWork", "Custom work duration", col2_x, -254, 1, 120, 1,
        function(v) return string.format("Work duration: %d min", v) end,
        function() return Profile().customWorkMinutes end,
        SetCustomValue("customWorkMinutes"), COL_W)

    MakeSlider(page, refs, "CustomRest", "Custom rest duration", col3_x, -254, 5, 120, 5,
        function(v) return string.format("Rest duration: %d sec", v) end,
        function() return Profile().customRestSeconds end,
        SetCustomValue("customRestSeconds"), COL_W)

    MakeSlider(page, refs, "CustomDistance", "Custom distance", col1_x, -312, 1, 100, 1,
        function(v) return string.format("Distance: %d ft", v) end,
        function() return Profile().customDistanceFeet end,
        SetCustomValue("customDistanceFeet"), COL_W)

    MakeSlider(page, refs, "Warning", "Warning lead time", col2_x, -312, 10, 300, 5,
        function(v) return string.format("Warning lead: %d sec", v) end,
        function() return Profile().warningDuration end,
        SetProfileValue("warningDuration"), COL_W)

    MakeSlider(page, refs, "Snooze", "Snooze step", col3_x, -312, 15, 300, 15,
        function(v) return string.format("Snooze step: %d sec", v) end,
        function() return Profile().snoozeDuration end,
        SetProfileValue("snoozeDuration"), COL_W)

    -- =========================================================================
    -- GROUP 3: DISPLAY & APPEARANCE (Widget & Minimap)
    -- =========================================================================
    MakeSectionHeader("DISPLAY & APPEARANCE", -374)

    MakeCheckbox(page, refs, "ShowWidget", "Show floating widget", col1_x, -402,
        function() return Profile().showWidget ~= false and Profile().widgetStyle ~= "MACRO_ONLY" end,
        function(v)
            if not ns.db then return end
            ns.db.profile.showWidget = v and true or false
            if v and ns.db.profile.widgetStyle == "MACRO_ONLY" then
                ns.db.profile.widgetStyle = "PANEL"
            end
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
            ns.Fire("SettingsChanged")
            RefreshPanel(panel)
        end,
        "Displays the compact draggable floating countdown timer frame on your screen.")

    MakeCheckbox(page, refs, "Locked", "Lock widget position", col2_x, -402,
        function() return Profile().locked end,
        SetProfileValue("locked"),
        "Prevents dragging the floating countdown timer frame with the mouse.")

    MakeCheckbox(page, refs, "Minimap", "Show minimap button", col3_x, -402,
        function() return Profile().showMinimap end,
        function(v)
            if not ns.db then return end
            ns.db.profile.showMinimap = v and true or false
            if ns.ApplyMinimapSettings then ns.ApplyMinimapSettings() end
            ns.Fire("SettingsChanged")
        end,
        "Adds the Eagle Eye icon next to your minimap.")

    MakeSlider(page, refs, "Scale", "Widget scale", col1_x, -438, 0.6, 1.5, 0.05,
        function(v) return string.format("Widget scale: %.2fx", v) end,
        function() return Profile().widgetScale end,
        SetProfileValue("widgetScale", function()
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
        end), COL_W)

    local function GetBreakOpacity()
        local p = Profile()
        if p.overlayStyle == "VIGNETTE" then
            return p.softDimAlpha or 0.70
        else
            return p.blackoutAlpha or 0.95
        end
    end

    local function SetBreakOpacity(v)
        local p = Profile()
        if p.overlayStyle == "VIGNETTE" then
            p.softDimAlpha = v
        else
            p.blackoutAlpha = v
        end
        ns.Fire("SettingsChanged")
    end

    local function FormatBreakOpacity(v)
        local p = Profile()
        local label = (p.overlayStyle == "VIGNETTE") and "Vignette opacity" or "Blackout opacity"
        return string.format("%s: %d%%", label, math.floor(v * 100 + 0.5))
    end

    MakeDropdown(page, refs, "OverlayStyle", "Break visual style", col2_x, -438, DROP_W,
        OVERLAY_STYLE_ITEMS,
        function() return Profile().overlayStyle or "SOLID" end,
        function(v)
            if not ns.db then return end
            ns.db.profile.overlayStyle = v
            ns.Fire("SettingsChanged")
            RefreshPanel(panel)
        end)

    MakeSlider(page, refs, "BreakOpacity", "Break screen opacity", col3_x, -438, 0.40, 1.00, 0.05,
        FormatBreakOpacity,
        GetBreakOpacity,
        SetBreakOpacity,
        COL_W)

    MakeDropdown(page, refs, "FontFace", "Countdown font", col1_x, -496, DROP_W,
        FONT_ITEMS,
        function() return Profile().fontFace end,
        function(v)
            if v == "" then v = "Fonts\\FRIZQT__.TTF" end
            ns.db.profile.fontFace = v
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
            ns.Fire("SettingsChanged")
        end)

    MakeSlider(page, refs, "FontSize", "Countdown font size", col2_x, -496, 10, 24, 1,
        function(v) return string.format("Countdown font size: %d", v) end,
        function() return Profile().fontSize end,
        SetProfileValue("fontSize", function()
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
        end), COL_W)

    MakeDropdown(page, refs, "Outline", "Countdown outline", col3_x, -496, DROP_W,
        OUTLINE_ITEMS,
        function()
            local v = Profile().fontOutline
            return (v == nil or v == "") and "NONE" or v
        end,
        function(v)
            ns.db.profile.fontOutline = (v == "NONE") and "" or v
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
            ns.Fire("SettingsChanged")
        end)

    MakeDropdown(page, refs, "MinimapShape", "Minimap shape", col1_x, -554, DROP_W,
        MINIMAP_SHAPE_ITEMS,
        function() return Profile().minimapShape or "AUTO" end,
        function(v)
            if not ns.db then return end
            ns.db.profile.minimapShape = v
            if ns.ApplyMinimapSettings then ns.ApplyMinimapSettings() end
            ns.Fire("SettingsChanged")
        end)

    MakeDropdown(page, refs, "WidgetStyle", "Display mode (Widget / Action Bar)", col2_x, -554, DROP_W,
        WIDGET_STYLE_ITEMS,
        function() return Profile().widgetStyle or "PANEL" end,
        function(v)
            if not ns.db then return end
            ns.db.profile.widgetStyle = v
            ns.db.profile.showWidget = (v ~= "MACRO_ONLY")
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
            ns.Fire("SettingsChanged")
            RefreshPanel(panel)
        end)

    MakePanelButton(page, "Grab Action Bar Macro", col3_x, -570, COL_W, function()
        if ns.CreateOrPickupMacro then
            ns.CreateOrPickupMacro()
        end
    end)

    -- =========================================================================
    -- GROUP 4: ACTIONS & KEYBINDINGS
    -- =========================================================================
    MakeSectionHeader("ACTIONS & KEYBINDINGS", -620)

    MakePanelButton(page, "Test Break", col1_x, -646, COL_W, function()
        ns.TestBreak()
    end)

    MakePanelButton(page, "Show / Center Widget", col2_x, -646, COL_W, function()
        if not ns.db then return end
        local p = ns.db.profile
        p.widgetPoint = "CENTER"
        p.widgetRelPoint = "CENTER"
        p.widgetX = 0
        p.widgetY = 0
        p.widgetScale = 1
        p.showWidget = true
        if p.widgetStyle == "MACRO_ONLY" then
            p.widgetStyle = "PANEL"
        end
        p.enabled = true
        if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
        local w = ns.Widget or _G["EagleEye20Widget"]
        if w then
            w:ClearAllPoints()
            w:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            w:SetScale(1)
            w:SetFrameStrata("LOW")
            w:SetFrameLevel(10)
            w:Show()
            w:Raise()
        end
        ns.Fire("SettingsChanged")
        ns.Fire("ConfigRefresh")
        ns.Print("Floating widget centered and shown.")
    end)

    -- Interactive Keybind Button with Overwrite Verification
    local keybindBtn
    local function GetSafeKeyText()
        local k1, k2 = GetBindingKey("EAGLEEYE20_CONFIRMSAFE")
        if k1 and k1 ~= "" then
            return "Safe Key: [" .. k1 .. "]"
        end
        return "Safe Key: [None]"
    end

    local function ApplySafeKey(k)
        local old1, old2 = GetBindingKey("EAGLEEYE20_CONFIRMSAFE")
        if old1 then SetBinding(old1, nil) end
        if old2 then SetBinding(old2, nil) end
        SetBinding(k, "EAGLEEYE20_CONFIRMSAFE")
        if SaveBindings and GetCurrentBindingSet then
            SaveBindings(GetCurrentBindingSet())
        end
        if keybindBtn then keybindBtn:SetText(GetSafeKeyText()) end
        ns.Print("Safe Now bound to [" .. k .. "]")
    end

    -- SetBinding/SaveBindings are allowed only from a genuine hardware event
    -- (a button OnClick). StaticPopup OnAccept runs outside that secure
    -- context, so calling them there taints the binding system and breaks
    -- ESC / the game menu until the next reload. Stash the pending key and
    -- bind it from the next trusted click instead.
    local pendingSafeKey = nil
    local function ApplyPendingSafeKey()
        if not pendingSafeKey then return end
        local k = pendingSafeKey
        pendingSafeKey = nil
        ApplySafeKey(k)
    end

    local bindingListener = CreateFrame("Frame", nil, page)
    bindingListener:Hide()

    keybindBtn = MakePanelButton(page, GetSafeKeyText(), col3_x, -646, COL_W, function()
        if pendingSafeKey then
            ApplyPendingSafeKey()
            return
        end
        if bindingListener:IsShown() then
            bindingListener:Hide()
            keybindBtn:SetText(GetSafeKeyText())
            return
        end
        keybindBtn:SetText("Press key (ESC cancels)...")
        bindingListener:EnableKeyboard(true)
        bindingListener:Show()
    end)

    bindingListener:SetScript("OnKeyDown", function(self, key)
        self:Hide()
        self:EnableKeyboard(false)
        -- Swallow the captured key so it cannot also fire whatever action the
        -- player had bound to it while we are grabbing it.
        if self.SetPropagateKeyboardInput then
            pcall(self.SetPropagateKeyboardInput, self, false)
        end
        if key == "ESCAPE" then
            keybindBtn:SetText(GetSafeKeyText())
            return
        end
        if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then
            return
        end

        local modifier = ""
        if IsShiftKeyDown() then modifier = "SHIFT-" .. modifier end
        if IsControlKeyDown() then modifier = "CTRL-" .. modifier end
        if IsAltKeyDown() then modifier = "ALT-" .. modifier end
        local fullKey = modifier .. key

        local existingAction = GetBindingAction(fullKey)
        if existingAction and existingAction ~= "" and existingAction ~= "EAGLEEYE20_CONFIRMSAFE" then
            local actionName = _G["BINDING_NAME_" .. existingAction] or existingAction
            local dialog = StaticPopup_Show("EAGLEEYE20_CONFIRM_OVERWRITE", fullKey, actionName)
            if dialog then
                dialog.applyFunc = function()
                    pendingSafeKey = fullKey
                    keybindBtn:SetText("Click again to confirm [" .. fullKey .. "]")
                    ns.Print("Click the Safe Key button again to finish binding [" .. fullKey .. "].")
                end
                dialog.cancelFunc = function()
                    keybindBtn:SetText(GetSafeKeyText())
                    ns.Print("Keybinding change cancelled.")
                end
            else
                ApplySafeKey(fullKey)
            end
        else
            ApplySafeKey(fullKey)
        end
    end)
    bindingListener:SetScript("OnHide", function(self)
        self:EnableKeyboard(false)
    end)
    table.insert(refs, function()
        keybindBtn:SetText(GetSafeKeyText())
    end)

    MakePanelButton(page, "Open Event Log", col1_x, -678, COL_W, function()
        if ns.ToggleLog then ns.ToggleLog() end
    end)

    MakePanelButton(page, "Reset Minimap", col2_x, -678, COL_W, function()
        if not ns.db then return end
        ns.db.profile.minimapAngle = 250
        if ns.ApplyMinimapSettings then ns.ApplyMinimapSettings() end
        ns.Fire("SettingsChanged")
        ns.Fire("ConfigRefresh")
        ns.Print("Minimap button reset to default angle.")
    end)

    local statsLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local function UpdateStats()
        local s = ns.db and ns.db.stats or {}
        statsLabel:SetText(string.format("Lifetime Stats:  Completed: %d  |  Snoozed: %d  |  Interrupted: %d  |  Cancelled: %d",
            s.completed or 0, s.snoozed or 0, s.combatInterrupted or 0, s.manualAborted or 0))
    end

    MakePanelButton(page, "Reset Stats", col3_x, -678, COL_W, function()
        if not ns.db then return end
        ns.db.stats = { completed = 0, snoozed = 0, combatInterrupted = 0, manualAborted = 0 }
        ns.session = { completed = 0, snoozed = 0, combatInterrupted = 0, manualAborted = 0 }
        ns.Log("STATS_RESET", "Statistics cleared")
        ns.Fire("StatsChanged")
        UpdateStats()
        ns.Print("Statistics reset: all completed, snoozed, and interrupted counters set to 0.")
    end)

    MakePanelButton(page, "Reset to Defaults", col1_x, -710, COL_W, function()
        local pname = ns.GetActiveProfileName and ns.GetActiveProfileName() or "Default"
        if StaticPopup_Show then
            StaticPopup_Show("EAGLEEYE20_CONFIRM_DEFAULTS", pname)
        elseif ns.ResetProfileToDefaults then
            ns.ResetProfileToDefaults()
        end
    end)

    -- =========================================================================
    -- GROUP 5: LIFETIME STATISTICS
    -- =========================================================================
    MakeSectionHeader("LIFETIME STATISTICS", -752)
    statsLabel:SetPoint("TOPLEFT", page, "TOPLEFT", col1_x, -778)
    statsLabel:SetTextColor(0.0, 0.85, 0.65)
    table.insert(refs, UpdateStats)

    local verText = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    verText:SetPoint("TOPLEFT", page, "TOPLEFT", col1_x, -804)
    verText:SetText(string.format("Eagle Eye 20/20/20 |cff00cc99v%s|r", ns.version or "0.23.0-beta"))
    verText:SetTextColor(0.55, 0.60, 0.65)

    HookPanelLifecycle(panel)
    ns.ConfigPanel = panel
    return RegisterPanel(panel)
end

local function CreateAudioPanel(parentCategory)
    local panel, refs = CreatePage("EagleEye20AudioOptions", "Audio & Announcements")

    local page = ScrollablePanel(panel, 500)

    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -10)
    title:SetText("Audio & Announcements")

    local subtitle = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("Sound alert dropdowns and chat announcement configuration.")
    subtitle:SetTextColor(0.7, 0.7, 0.74)

    -- Column 1: Audio Alerts (x = 16)
    MakeCheckbox(page, refs, "Sounds", "Enable sound alerts", 16, -56,
        function() return Profile().soundEnabled end,
        SetProfileValue("soundEnabled"))

    local soundRows = {
        { id = "SoundWarning", label = "Warning sound", key = "soundWarning" },
        { id = "SoundReady", label = "Ready alert sound", key = "soundReady" },
        { id = "SoundStart", label = "Break start sound", key = "soundBreakStart" },
        { id = "SoundEnd", label = "Break complete sound", key = "soundBreakEnd" },
        { id = "SoundCombat", label = "Combat cancel sound", key = "soundCombatCancel" },
    }

    for i, row in ipairs(soundRows) do
        local y = -90 - (i - 1) * 46
        MakeDropdown(page, refs, row.id, row.label, 16, y, 190, SOUND_ITEMS,
            function() return Profile()[row.key] end,
            function(v)
                ns.db.profile[row.key] = v
                ns.Fire("SettingsChanged")
            end)

        local play = Make("Button", nil, page, "UIPanelButtonTemplate")
        play:SetWidth(46)
        play:SetHeight(22)
        play:SetPoint("TOPLEFT", page, "TOPLEFT", 220, y - 14)
        play:SetText("Play")
        AttachTip(play, "Previews this sound at the current volume.")
        play:SetScript("OnClick", function()
            local path = Profile()[row.key]
            if path and path ~= "" then
                ns.PlaySoundFile(path, true)
            end
        end)
    end

    MakeDropdown(page, refs, "SoundReadyRepeat", "Repeat ready chime while waiting", 16, -326, 190, READY_REPEAT_ITEMS,
        function() return (Profile().soundReadyRepeat ~= nil) and Profile().soundReadyRepeat or 30 end,
        SetProfileValue("soundReadyRepeat"))

    -- Column 2: Announcements (x = 300)
    MakeCheckbox(page, refs, "AnnounceParty", "Announce breaks to party", 300, -56,
        function() return Profile().announceParty end,
        SetProfileValue("announceParty"),
        "Sends the start/end message to PARTY chat.")

    MakeCheckbox(page, refs, "AnnounceSolo", "Also display messages in chat when solo", 300, -84,
        function() return Profile().announceSolo ~= false end,
        SetProfileValue("announceSolo"),
        "Prints the start and end messages to your local chat window when playing solo.")

    MakeCheckbox(page, refs, "AnnounceRaid", "Also announce in raids", 300, -112,
        function() return Profile().announceRaid end,
        SetProfileValue("announceRaid"),
        "Without this, no party/raid announcement is sent while in a raid group.")

    MakeCheckbox(page, refs, "AnnounceEnd", "Announce when the break ends", 300, -140,
        function() return Profile().announceEnd end,
        SetProfileValue("announceEnd"),
        "Sends the return message when the rest timer finishes.")

    MakeEditbox(page, refs, "StartMsg", "Break start message ({distance} and {rest} tokens)", 300, -184, 260,
        function() return Profile().partyStartMsg end,
        function(v) ns.db.profile.partyStartMsg = v end)

    MakeEditbox(page, refs, "EndMsg", "Break end message ({rest} token)", 300, -238, 260,
        function() return Profile().partyEndMsg end,
        function(v) ns.db.profile.partyEndMsg = v end)

    local fixedFooter = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fixedFooter:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -26, 6)
    fixedFooter:SetText(string.format("EagleEye20 v%s", ns.version or "0.23.0-beta"))

    HookPanelLifecycle(panel)
    return RegisterPanel(panel, parentCategory)
end

local function OpenColorPicker(r, g, b, onChange, onCancel)
    if not ColorPickerFrame then return end
    local prevR, prevG, prevB = r or 1, g or 1, b or 1
    if ColorPickerFrame.SetupColorPickerAndShow then
        local info = {
            r = prevR,
            g = prevG,
            b = prevB,
            hasOpacity = false,
            swatchFunc = function()
                local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                if onChange then onChange(nr, ng, nb) end
            end,
            cancelFunc = function(prev)
                if prev and prev.r then
                    if onCancel then onCancel(prev.r, prev.g, prev.b) end
                else
                    if onCancel then onCancel(prevR, prevG, prevB) end
                end
            end,
        }
        ColorPickerFrame:SetupColorPickerAndShow(info)
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.previousValues = { prevR, prevG, prevB }
        ColorPickerFrame.func = function()
            local nr, ng, nb = ColorPickerFrame:GetColorRGB()
            if onChange then onChange(nr, ng, nb) end
        end
        ColorPickerFrame.cancelFunc = function(prev)
            local cr, cg, cb = prevR, prevG, prevB
            if type(prev) == "table" and prev[1] then
                cr, cg, cb = prev[1], prev[2], prev[3]
            end
            if onCancel then onCancel(cr, cg, cb) end
        end
        ColorPickerFrame:SetColorRGB(prevR, prevG, prevB)
        ColorPickerFrame:Show()
    end
end

local function MakeColorSwatch(parent, refs, labelText, x, y, getter, setter, tooltip)
    local btn = ns.NewFrame("Button", nil, parent)
    btn:SetWidth(22)
    btn:SetHeight(22)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if btn.SetBackdrop then
        pcall(btn.SetBackdrop, btn, {
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        pcall(btn.SetBackdropBorderColor, btn, 0.55, 0.58, 0.65, 1.0)
    end
    local swatch = btn:CreateTexture(nil, "ARTWORK")
    swatch:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    swatch:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    btn.swatch = swatch

    local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lbl:SetPoint("LEFT", btn, "RIGHT", 8, 0)
    lbl:SetText(labelText)

    local function RefreshSwatch()
        local c = getter() or { r = 1, g = 1, b = 1 }
        SetSolidColor(swatch, c.r or 1, c.g or 1, c.b or 1, 1.0)
    end

    btn:SetScript("OnClick", function()
        local c = getter() or { r = 1, g = 1, b = 1 }
        OpenColorPicker(c.r, c.g, c.b,
            function(nr, ng, nb)
                setter(nr, ng, nb)
                RefreshSwatch()
            end,
            function(cr, cg, cb)
                setter(cr, cg, cb)
                RefreshSwatch()
            end)
    end)
    if tooltip then
        AttachTip(btn, tooltip)
    end

    table.insert(refs, RefreshSwatch)
    return btn
end

local function CreateAppearancePanel(parentCategory)
    local panel, refs = CreatePage("EagleEye20AppearanceOptions", "Appearance & Themes")
    local page = ScrollablePanel(panel, 460)

    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -10)
    title:SetText("Appearance & Themes")

    local subtitle = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("Customize countdown state accent colors and floating widget styling.")
    subtitle:SetTextColor(0.7, 0.7, 0.74)

    local function ColorSetter(key)
        return function(r, g, b)
            if not ns.db then return end
            ns.db.profile[key] = { r = r, g = g, b = b }
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
            ns.Fire("SettingsChanged")
        end
    end

    local h1 = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h1:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -54)
    h1:SetText("STATE ACCENT COLORS")
    h1:SetTextColor(0.0, 0.85, 0.65)

    MakeColorSwatch(page, refs, "Running / Resting Accent", 16, -80,
        function() return Profile().colorRunning end,
        ColorSetter("colorRunning"),
        "Accent color for the countdown text, progress bar, and border while working or resting.")

    MakeColorSwatch(page, refs, "Prepare / Warning Accent", 16, -112,
        function() return Profile().colorPrepare end,
        ColorSetter("colorPrepare"),
        "Accent color during the pre-break warning window and flight/crafting prompts.")

    MakeColorSwatch(page, refs, "Ready / Due Accent", 16, -144,
        function() return Profile().colorReady end,
        ColorSetter("colorReady"),
        "Accent color and pulsing border when a break is due.")

    local h2 = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h2:SetPoint("TOPLEFT", page, "TOPLEFT", 300, -54)
    h2:SetText("WIDGET BACKGROUND & BORDER")
    h2:SetTextColor(0.0, 0.85, 0.65)

    MakeColorSwatch(page, refs, "Widget Background Color", 300, -80,
        function() return Profile().widgetBgColor end,
        ColorSetter("widgetBgColor"),
        "Background fill color of the floating countdown widget.")

    MakeSlider(page, refs, "WidgetBgAlpha", "Widget background opacity", 300, -118, 0.20, 1.00, 0.05,
        function(v) return string.format("Background opacity: %d%%", math.floor(v * 100 + 0.5)) end,
        function() return Profile().widgetBgAlpha or 0.94 end,
        SetProfileValue("widgetBgAlpha", function()
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
        end), 220)

    MakeDropdown(page, refs, "WidgetBorderStyle", "Widget border style", 300, -172, 200,
        BORDER_STYLE_ITEMS,
        function() return Profile().widgetBorderStyle or "ACCENT" end,
        function(v)
            if not ns.db then return end
            ns.db.profile.widgetBorderStyle = v
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
            ns.Fire("SettingsChanged")
        end)

    MakeColorSwatch(page, refs, "Custom Border Color", 300, -230,
        function() return Profile().widgetBorderColor end,
        ColorSetter("widgetBorderColor"),
        "Used when Widget border style is set to Thin (1px) or Thick (2px).")

    MakePanelButton(page, "Reset Theme Colors", 16, -200, 175, function()
        if ns.ResetThemeColors then
            ns.ResetThemeColors()
            RefreshPanel(panel)
            ns.Print("Theme colors and widget styling reset to defaults.")
        end
    end)

    HookPanelLifecycle(panel)
    return RegisterPanel(panel, parentCategory)
end

local function CreateWellnessPanel(parentCategory)
    local panel, refs = CreatePage("EagleEye20WellnessOptions", "Wellness & Goals")
    local page = ScrollablePanel(panel, 480)

    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -10)
    title:SetText("Wellness & Goals")

    local subtitle = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("Post-break micro-exercises, hourly hydration reminders, and compliance targets.")
    subtitle:SetTextColor(0.7, 0.7, 0.74)

    -- Column 1: Micro-Exercises & Hydration
    MakeCheckbox(page, refs, "PostBreakExercise", "Show post-break micro-exercise tip", 16, -56,
        function() return Profile().postBreakExercise end,
        SetProfileValue("postBreakExercise"),
        "Displays a brief posture/stretch reminder after completing an eye break (keeps the 20s eye rest pure).")

    MakePanelButton(page, "Preview Exercise Tip", 16, -88, 175, function()
        ns.Fire("ShowPostBreakExercise", true)
    end)

    MakeCheckbox(page, refs, "HydrationEnabled", "Enable hourly hydration & posture check", 16, -134,
        function() return Profile().hydrationEnabled end,
        function(v)
            if not ns.db then return end
            ns.db.profile.hydrationEnabled = v and true or false
            ns.hydrationRemaining = (ns.db.profile.hydrationIntervalMinutes or 60) * 60
            ns.Fire("SettingsChanged")
        end,
        "Independent reminder prompting you to drink water, stand up, and reset your posture.")

    MakeSlider(page, refs, "HydrationInterval", "Hydration interval", 16, -168, 15, 120, 5,
        function(v) return string.format("Hydration interval: %d min", v) end,
        function() return Profile().hydrationIntervalMinutes or 60 end,
        function(v)
            if not ns.db then return end
            ns.db.profile.hydrationIntervalMinutes = math.floor(v)
            ns.hydrationRemaining = math.floor(v) * 60
            ns.Fire("SettingsChanged")
        end, 220)

    MakePanelButton(page, "Test Hydration Alert", 16, -220, 175, function()
        if ns.TestHydration then ns.TestHydration() end
    end)

    -- Column 2: Compliance Target, Streaks & Milestones
    MakeSlider(page, refs, "ComplianceTarget", "Compliance goal", 300, -56, 50, 100, 5,
        function(v) return string.format("Compliance target: %d%%", v) end,
        function() return Profile().complianceTarget or 90 end,
        SetProfileValue("complianceTarget"), 220)

    local streakSummary = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    streakSummary:SetPoint("TOPLEFT", page, "TOPLEFT", 300, -118)
    streakSummary:SetWidth(260)
    streakSummary:SetJustifyH("LEFT")
    streakSummary:SetTextColor(0.75, 0.88, 0.82)

    local achSummary = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    achSummary:SetPoint("TOPLEFT", page, "TOPLEFT", 300, -168)
    achSummary:SetWidth(260)
    achSummary:SetJustifyH("LEFT")
    achSummary:SetTextColor(0.85, 0.85, 0.90)

    table.insert(refs, function()
        local st = ns.db and ns.db.streaks or {}
        local comp = ns.Compliance and ns.Compliance() or 100
        local target = ns.GetComplianceTarget and ns.GetComplianceTarget() or 90
        streakSummary:SetText(string.format(
            "Current Compliance: %d%% (Goal: %d%%)\nDaily Streak: %d day(s)  |  Best: %d\nWeekly Breaks: %d",
            comp, target, st.dailyStreak or 0, st.bestDailyStreak or 0, st.weeklyBreaks or 0
        ))
        local u, t = ns.GetUnlockedAchievementCount and ns.GetUnlockedAchievementCount() or 0, #(ns.ACHIEVEMENTS or {})
        local lines = { string.format("|cffffd100Milestones (%d/%d):|r", u, t) }
        local ach = ns.db and ns.db.achievements or {}
        for _, def in ipairs(ns.ACHIEVEMENTS or {}) do
            if ach[def.id] then
                table.insert(lines, "|cff00cc99[x]|r " .. def.name)
            else
                table.insert(lines, "|cff666670[ ]|r " .. def.name .. " - " .. def.desc)
            end
        end
        achSummary:SetText(table.concat(lines, "\n"))
    end)

    HookPanelLifecycle(panel)
    return RegisterPanel(panel, parentCategory)
end

local function CreateProfilesPanel(parentCategory)
    local panel, refs = CreatePage("EagleEye20ProfilesOptions", "Profiles")
    local page = ScrollablePanel(panel, 460)

    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -10)
    title:SetText("Per-Character & Activity Profiles")

    local subtitle = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("Switch between activity profiles (Default, Raiding, Leveling, Crafting) or create custom ones.")
    subtitle:SetTextColor(0.7, 0.7, 0.74)

    local charLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    charLabel:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -54)
    charLabel:SetTextColor(0.0, 0.85, 0.65)

    local profileButtons = {}
    local listAnchorY = -88

    local function RebuildProfileList()
        charLabel:SetText("Character: " .. (ns.GetCharacterKey and ns.GetCharacterKey() or "Unknown") ..
            "   |   Active Profile: " .. (ns.GetActiveProfileName and ns.GetActiveProfileName() or "Default"))
        for _, b in ipairs(profileButtons) do
            b:Hide()
        end
        local names = ns.GetProfileNames and ns.GetProfileNames() or { "Default" }
        local active = ns.GetActiveProfileName and ns.GetActiveProfileName() or "Default"
        for i, pname in ipairs(names) do
            local btn = profileButtons[i]
            if not btn then
                btn = MakePanelButton(page, pname, 16, listAnchorY - (i - 1) * 30, 180, function() end)
                profileButtons[i] = btn
            end
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", page, "TOPLEFT", 16, listAnchorY - (i - 1) * 30)
            btn:SetText((pname == active) and ("> " .. pname .. " (Active)") or pname)
            btn:SetScript("OnClick", function()
                if ns.SwitchProfile then
                    ns.SwitchProfile(pname)
                    RebuildProfileList()
                end
            end)
            btn:Show()
        end
    end
    table.insert(refs, RebuildProfileList)

    -- Column 2: Create / Delete / Reset
    local newLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    newLabel:SetPoint("TOPLEFT", page, "TOPLEFT", 240, -86)
    newLabel:SetText("New profile name (copies current settings):")

    local newBox = Make("EditBox", "EagleEye20NewProfileBox", page, "InputBoxTemplate")
    newBox:SetWidth(200)
    newBox:SetHeight(24)
    newBox:SetAutoFocus(false)
    newBox:SetPoint("TOPLEFT", page, "TOPLEFT", 244, -106)
    newBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    newBox:SetScript("OnEnterPressed", function(self)
        local name = self:GetText()
        if ns.CreateProfile and ns.CreateProfile(name, true) then
            self:SetText("")
            self:ClearFocus()
            RebuildProfileList()
        end
    end)

    MakePanelButton(page, "Create Profile", 240, -138, 175, function()
        local name = newBox:GetText()
        if ns.CreateProfile and ns.CreateProfile(name, true) then
            newBox:SetText("")
            newBox:ClearFocus()
            RebuildProfileList()
        end
    end)

    MakePanelButton(page, "Delete Active Profile", 240, -172, 175, function()
        local active = ns.GetActiveProfileName and ns.GetActiveProfileName() or "Default"
        if ns.DeleteProfile and ns.DeleteProfile(active) then
            RebuildProfileList()
        end
    end)

    MakePanelButton(page, "Reset Active to Defaults", 240, -214, 175, function()
        local active = ns.GetActiveProfileName and ns.GetActiveProfileName() or "Default"
        if StaticPopup_Show then
            StaticPopup_Show("EAGLEEYE20_CONFIRM_DEFAULTS", active)
        elseif ns.ResetProfileToDefaults then
            ns.ResetProfileToDefaults()
        end
    end)

    local tip = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    tip:SetPoint("TOPLEFT", page, "TOPLEFT", 240, -252)
    tip:SetWidth(280)
    tip:SetJustifyH("LEFT")
    tip:SetText("Slash shortcut: /ee20 profile Raiding  (or /ee20 profile list)")

    HookPanelLifecycle(panel)
    return RegisterPanel(panel, parentCategory)
end

function ns.OpenConfig()
    local mainCat = ns.ConfigCategory
    if Settings and Settings.OpenToCategory then
        local cat = mainCat or "Eagle Eye 20/20/20"
        local id = (type(cat) == "table" and cat.GetID) and cat:GetID() or cat
        -- All Settings API entry points run inside pcall: a failed or tainted
        -- open must surface as a chat error, not as an "action blocked"
        -- dialog during the secure GameMenu/ESC close sequence.
        local ok = pcall(Settings.OpenToCategory, id)
        if not ok then
            pcall(Settings.OpenToCategory, "Eagle Eye 20/20/20")
        end
        -- Do not re-issue OpenToCategory from a timer callback that fires
        -- after the Settings panel was closed with ESC: re-opening secure
        -- Blizzard frames from a callback while the GameMenu is closing is a
        -- known taint path for the "blocked from an action" popup.
        return
    end
    if InterfaceOptionsFrame_OpenToCategory then
        pcall(InterfaceOptionsFrame_OpenToCategory, "Eagle Eye 20/20/20")
    end
end

ns.RegisterInit(function()
    local mainCategory = CreateMainPanel()
    CreateAudioPanel(mainCategory)
    CreateAppearancePanel(mainCategory)
    CreateWellnessPanel(mainCategory)
    CreateProfilesPanel(mainCategory)
    ns.ConfigCategory = mainCategory
end)
