local AddonName, ns = ...

_G[AddonName] = ns

BINDING_HEADER_EAGLEEYE20 = "Eagle Eye 20/20/20"
BINDING_NAME_EAGLEEYE20_CONFIRMSAFE = "Confirm Safe / Start Break"
BINDING_NAME_EAGLEEYE20_SNOOZE = "Snooze Pending Break"
BINDING_NAME_EAGLEEYE20_PAUSERESUME = "Pause / Resume Timer"

function EagleEye20_ConfirmSafe_Binding()
    if ns and ns.ConfirmSafe then
        ns.ConfirmSafe()
    end
end
_G["EagleEye20_ConfirmSafe_Binding"] = EagleEye20_ConfirmSafe_Binding

function EagleEye20_Snooze_Binding()
    if ns and ns.Snooze then
        ns.Snooze()
    end
end
_G["EagleEye20_Snooze_Binding"] = EagleEye20_Snooze_Binding

function EagleEye20_PauseResume_Binding()
    if not ns then return end
    if ns.state == ns.PAUSED then
        ns.ResumeTimer()
    else
        ns.PauseTimer()
    end
end
_G["EagleEye20_PauseResume_Binding"] = EagleEye20_PauseResume_Binding

ns.name = AddonName
local metaFn = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.version = (metaFn and metaFn(AddonName, "Version")) or "unknown"
ns.MEDIA = "Interface\\AddOns\\EagleEye20\\Textures\\"

-- The client is WoW Classic Anniversary (TBC, interface 20506), a modern
-- engine build. Frames only get SetBackdrop when they are created with the
-- BackdropTemplate mixin, the legacy InterfaceOptions panel container is
-- gone, and group/AFK helpers changed.
function ns.Backdrop()
    return BackdropTemplateMixin and "BackdropTemplate" or nil
end

function ns.NewFrame(kind, name, parent)
    local f
    if ns.Backdrop() then
        local ok, res = pcall(CreateFrame, kind, name, parent, ns.Backdrop())
        if ok and res then f = res end
    end
    if not f then
        f = CreateFrame(kind, name, parent)
    end
    -- Clients without the backdrop mixin have no SetBackdrop at all; shim the
    -- methods so shared code can call them unconditionally.
    if not f.SetBackdrop then
        f.SetBackdrop = function() end
        f.SetBackdropColor = function() end
        f.SetBackdropBorderColor = function() end
    end
    return f
end

function ns.SetSolidColor(tex, r, g, b, a)
    if not tex then return end
    if tex.SetColorTexture then
        tex:SetColorTexture(r, g, b, a or 1)
    else
        tex:SetTexture("Interface\\Buttons\\WHITE8X8")
        tex:SetVertexColor(r, g, b, a or 1)
    end
end

function ns.SafeRegister(frame, event)
    if not event then return false end
    return (pcall(frame.RegisterEvent, frame, event))
end

function ns.InRaid()
    if IsInRaid then return IsInRaid() and true or false end
    if GetNumRaidMembers then return GetNumRaidMembers() > 0 end
    return false
end

function ns.InGroup()
    if IsInGroup then return IsInGroup() and true or false end
    if GetNumPartyMembers then return GetNumPartyMembers() > 0 end
    return false
end

function ns.IsAFK()
    if UnitIsAFK then return UnitIsAFK("player") and true or false end
    if UnitIsDND then return UnitIsDND("player") and true or false end
    return false
end

local function Atan2(y, x)
    if math.atan2 then return math.atan2(y, x) end
    if math.atan then return math.atan(y, x) end
    return 0
end
ns.Atan2 = Atan2

function ns.RotatePoint(cx, cy, x, y)
    return math.deg(Atan2(y - cy, x - cx)) % 360
end

ns.RUNNING = "RUNNING"
ns.PREPARE = "PREPARE"
ns.READY_WAITING = "READY_WAITING"
ns.RESTING = "RESTING"
ns.PAUSED = "PAUSED"

ns.COLORS = {
    [ns.RUNNING] = { r = 0.00, g = 0.80, b = 0.60 },
    [ns.PREPARE] = { r = 0.95, g = 0.65, b = 0.10 },
    [ns.READY_WAITING] = { r = 0.90, g = 0.25, b = 0.25 },
    [ns.RESTING] = { r = 0.00, g = 0.80, b = 0.60 },
    [ns.PAUSED] = { r = 0.55, g = 0.55, b = 0.60 },
}

function ns.GetStateColor(state)
    local p = ns.db and ns.db.profile
    if p then
        if (state == ns.RUNNING or state == ns.RESTING) and type(p.colorRunning) == "table" then
            return p.colorRunning
        elseif state == ns.PREPARE and type(p.colorPrepare) == "table" then
            return p.colorPrepare
        elseif state == ns.READY_WAITING and type(p.colorReady) == "table" then
            return p.colorReady
        end
    end
    return ns.COLORS[state] or ns.COLORS[ns.PAUSED]
end

ns.ACHIEVEMENTS = {
    { id = "first_focus",     name = "First Focus",      desc = "Complete your first eye break.",                    check = function(s) return (s.completed or 0) >= 1 end },
    { id = "sharp_vision",    name = "Sharp Vision",     desc = "Complete 10 eye breaks.",                           check = function(s) return (s.completed or 0) >= 10 end },
    { id = "eagle_scout",     name = "Eagle Scout",      desc = "Complete 50 eye breaks.",                           check = function(s) return (s.completed or 0) >= 50 end },
    { id = "hawk_eye",        name = "Hawk Eye",         desc = "Complete 100 eye breaks.",                          check = function(s) return (s.completed or 0) >= 100 end },
    { id = "daily_habit",     name = "Daily Habit",      desc = "Reach a 3-day break streak.",                       check = function(_, st) return (st.bestDailyStreak or 0) >= 3 end },
    { id = "iron_discipline", name = "Iron Discipline",  desc = "Reach a 7-day break streak.",                       check = function(_, st) return (st.bestDailyStreak or 0) >= 7 end },
    { id = "raid_medic",      name = "Raid Medic",       desc = "Survive 5 combat interruptions and keep going.",    check = function(s) return (s.combatInterrupted or 0) >= 5 and (s.completed or 0) >= 5 end },
    { id = "target_met",      name = "Marathon Gamer",   desc = "Hit your compliance target with 10+ total breaks.", check = function(s, _, p)
        local total = (s.completed or 0) + (s.snoozed or 0) + (s.combatInterrupted or 0) + (s.manualAborted or 0)
        return total >= 10 and ns.Compliance(s) >= ((p and p.complianceTarget) or 90)
    end },
}

ns.PRESETS = {
    ["20/20/20"] = { work = 1200, rest = 20, distance = 20 },
    ["30/30/20"] = { work = 1800, rest = 20, distance = 30 },
    ["45/45/20"] = { work = 2700, rest = 20, distance = 45 },
    ["60/60/20"] = { work = 3600, rest = 20, distance = 60 },
}

ns.PRESET_ORDER = { "20/20/20", "30/30/20", "45/45/20", "60/60/20", "CUSTOM" }

ns.PRESET_ALIASES = {
    ["20"] = "20/20/20",
    ["20/20/20"] = "20/20/20",
    ["30"] = "30/30/20",
    ["30/30/20"] = "30/30/20",
    ["45"] = "45/45/20",
    ["45/45/20"] = "45/45/20",
    ["60"] = "60/60/20",
    ["60/60/20"] = "60/60/20",
    ["custom"] = "CUSTOM",
    ["c"] = "CUSTOM",
}

ns.state = nil
ns.timeRemaining = 0
ns.restTimer = 0
ns.resumeState = nil
ns.db = nil

ns.session = {
    completed = 0,
    snoozed = 0,
    combatInterrupted = 0,
    manualAborted = 0,
}

local defaults = {
    profile = {
        enabled = true,
        locked = false,
        workDuration = 1200,
        warningDuration = 60,
        restDuration = 20,
        snoozeDuration = 60,
        preset = "20/20/20",
        customWorkMinutes = 20,
        customRestSeconds = 20,
        customDistanceFeet = 20,
        distanceFeet = 20,
        abortAction = "PAUSE",
        blackoutAlpha = 0.95,
        overlayStyle = "SOLID",
        softDimAlpha = 0.70,
        holdOnDeath = true,
        holdOnVehicle = true,
        autoResetOnAFK = true,
        absenceResetSeconds = 300,
        promptOnTaxi = true,
        promptOnCrafting = true,
        autoStartInInn = false,

        -- Wellness & Gamification
        postBreakExercise = false,
        hydrationEnabled = false,
        hydrationIntervalMinutes = 60,
        complianceTarget = 90,

        -- Appearance & Theme Colors
        colorRunning = { r = 0.00, g = 0.80, b = 0.60 },
        colorPrepare = { r = 0.95, g = 0.65, b = 0.10 },
        colorReady = { r = 0.90, g = 0.25, b = 0.25 },
        widgetBgColor = { r = 0.06, g = 0.08, b = 0.12 },
        widgetBgAlpha = 0.94,
        widgetBorderColor = { r = 0.00, g = 0.80, b = 0.60 },
        widgetBorderStyle = "ACCENT",

        widgetPoint = "CENTER",
        widgetRelPoint = "CENTER",
        widgetX = 0,
        widgetY = 0,
        widgetScale = 1.0,
        widgetStyle = "PANEL",
        showWidget = true,
        showMinimap = true,
        minimapAngle = 250,
        minimapShape = "AUTO",
        fontFace = "Fonts\\FRIZQT__.TTF",
        fontSize = 16,
        fontOutline = "OUTLINE",

        soundEnabled = true,
        soundWarning = "Sound\\Interface\\RaidWarning.wav",
        soundReady = "Sound\\Interface\\ReadyCheck.wav",
        soundReadyRepeat = 30,
        soundBreakStart = "Sound\\Interface\\MapPing.wav",
        soundBreakEnd = "Sound\\Interface\\LevelUp.wav",
        soundCombatCancel = "Sound\\Interface\\Error.wav",

        announceParty = true,
        announceRaid = false,
        announceEnd = false,
        announceSolo = true,
        partyStartMsg = "[EagleEye20] Casting Eagle Eye {distance} feet away ({rest}s eye break)!",
        partyEndMsg = "[EagleEye20] Back from {rest}s eye break!",
    },
    stats = {
        completed = 0,
        snoozed = 0,
        combatInterrupted = 0,
        manualAborted = 0,
    },
    streaks = {
        dailyStreak = 0,
        bestDailyStreak = 0,
        lastBreakDate = nil,
        weekKey = nil,
        weeklyBreaks = 0,
        weeklyStreak = 0,
        bestWeeklyStreak = 0,
    },
    achievements = {},
    logs = {},
}

local PROFILE_PRESET_TEMPLATES = {
    ["Raiding"] = {
        preset = "60/60/20",
        announceParty = false,
        announceRaid = false,
        soundReadyRepeat = 60,
    },
    ["Leveling"] = {
        preset = "20/20/20",
        promptOnTaxi = true,
        autoStartInInn = true,
    },
    ["Crafting"] = {
        preset = "20/20/20",
        promptOnCrafting = true,
        autoStartInInn = true,
    },
}

local listeners = {}

function ns.On(event, fn)
    if not listeners[event] then
        listeners[event] = {}
    end
    table.insert(listeners[event], fn)
end

function ns.Fire(event, ...)
    local list = listeners[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok and DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff3333EagleEye20:|r " .. tostring(err))
        end
    end
end

local initQueue = {}
local dbReady = false

function ns.RegisterInit(fn)
    if dbReady then
        fn()
    else
        table.insert(initQueue, fn)
    end
end

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff00cc99[EagleEye20]|r " .. tostring(msg))
end

local function deepCopy(src)
    if type(src) ~= "table" then return src end
    local copy = {}
    for k, v in pairs(src) do
        copy[k] = deepCopy(v)
    end
    return copy
end

local function fillDefaults(tbl, src)
    for k, v in pairs(src) do
        if tbl[k] == nil then
            tbl[k] = deepCopy(v)
        elseif type(v) == "table" and type(tbl[k]) == "table" then
            fillDefaults(tbl[k], v)
        end
    end
end

function ns.GetCharacterKey()
    local name = (UnitName and UnitName("player")) or "Unknown"
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName())
        or (GetRealmName and GetRealmName())
        or "Unknown"
    if realm == "" then realm = "Unknown" end
    return name .. "-" .. realm
end

function ns.GetActiveProfileName()
    if not ns.db then return "Default" end
    local charKey = ns.GetCharacterKey()
    local name = ns.db.charProfiles and ns.db.charProfiles[charKey]
    if name and ns.db.profiles and ns.db.profiles[name] then
        return name
    end
    return "Default"
end

function ns.GetProfileNames()
    local names = {}
    if ns.db and ns.db.profiles then
        for k in pairs(ns.db.profiles) do
            table.insert(names, k)
        end
    end
    table.sort(names, function(a, b)
        if a == "Default" then return true end
        if b == "Default" then return false end
        return a < b
    end)
    return names
end

function ns.SwitchProfile(name)
    if not ns.db or not ns.db.profiles then return false end
    name = tostring(name or "")
    if not ns.db.profiles[name] then
        ns.Print("Profile '" .. name .. "' does not exist.")
        return false
    end
    local charKey = ns.GetCharacterKey()
    ns.db.charProfiles[charKey] = name
    fillDefaults(ns.db.profiles[name], defaults.profile)
    ns.db.profile = ns.db.profiles[name]
    ns.ApplyPreset(true)
    local p = ns.db.profile
    ns.hydrationRemaining = (p.hydrationIntervalMinutes or 60) * 60
    if not p.enabled then
        if ns.state == ns.RESTING then
            ns.AbortRest("Profile disabled")
        end
        ns.resumeState = nil
        ns.SetState(ns.PAUSED)
    else
        if ns.state == ns.PAUSED and not ns.resumeState then
            ns.SetState(ns.RUNNING)
        end
        if ns.state == ns.RUNNING or ns.state == ns.PREPARE then
            ns.timeRemaining = math.min(ns.timeRemaining, p.workDuration)
            if ns.timeRemaining <= (p.warningDuration or 60) then
                ns.SetState(ns.PREPARE)
            else
                ns.SetState(ns.RUNNING)
            end
        end
    end
    if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
    if ns.ApplyMinimapSettings then ns.ApplyMinimapSettings() end
    ns.Log("PROFILE_SWITCH", "Switched to profile: " .. name)
    ns.Fire("ProfileChanged", name)
    ns.Fire("SettingsChanged")
    ns.Fire("TimersChanged")
    ns.Fire("ConfigRefresh")
    return true
end

function ns.CreateProfile(name, copyCurrent)
    if not ns.db or not ns.db.profiles then return false end
    name = (tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    if name == "" then
        ns.Print("Profile name cannot be empty.")
        return false
    end
    if ns.db.profiles[name] then
        ns.Print("Profile '" .. name .. "' already exists.")
        return false
    end
    if copyCurrent and ns.db.profile then
        ns.db.profiles[name] = deepCopy(ns.db.profile)
    else
        ns.db.profiles[name] = deepCopy(defaults.profile)
    end
    ns.SwitchProfile(name)
    ns.Print("Created and activated profile: " .. name)
    return true
end

function ns.DeleteProfile(name)
    if not ns.db or not ns.db.profiles then return false end
    if not name or name == "Default" then
        ns.Print("The Default profile cannot be deleted.")
        return false
    end
    if not ns.db.profiles[name] then
        ns.Print("Profile '" .. tostring(name) .. "' does not exist.")
        return false
    end
    ns.db.profiles[name] = nil
    if ns.db.charProfiles then
        for ck, pname in pairs(ns.db.charProfiles) do
            if pname == name then
                ns.db.charProfiles[ck] = "Default"
            end
        end
    end
    if ns.GetActiveProfileName() == "Default" then
        ns.SwitchProfile("Default")
    else
        ns.Fire("ConfigRefresh")
    end
    ns.Print("Deleted profile: " .. name)
    return true
end

function ns.ResetThemeColors()
    if not ns.db or not ns.db.profile then return end
    local p = ns.db.profile
    p.colorRunning = deepCopy(defaults.profile.colorRunning)
    p.colorPrepare = deepCopy(defaults.profile.colorPrepare)
    p.colorReady = deepCopy(defaults.profile.colorReady)
    p.widgetBgColor = deepCopy(defaults.profile.widgetBgColor)
    p.widgetBgAlpha = defaults.profile.widgetBgAlpha
    p.widgetBorderColor = deepCopy(defaults.profile.widgetBorderColor)
    p.widgetBorderStyle = defaults.profile.widgetBorderStyle
    ns.Fire("SettingsChanged")
    ns.Fire("ConfigRefresh")
end

function ns.ResetProfileToDefaults()
    if not ns.db or not ns.db.profile then return end
    local p = ns.db.profile
    for k in pairs(p) do
        p[k] = nil
    end
    fillDefaults(p, defaults.profile)
    ns.ApplyPreset(true)
    ns.ResetTimer(true)
    ns.hydrationRemaining = (p.hydrationIntervalMinutes or 60) * 60
    if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
    if ns.ApplyMinimapSettings then ns.ApplyMinimapSettings() end
    ns.Log("RESET_DEFAULTS", "Profile '" .. ns.GetActiveProfileName() .. "' reset to factory defaults")
    ns.Fire("SettingsChanged")
    ns.Fire("TimersChanged")
    ns.Fire("ConfigRefresh")
    ns.Print("Profile '" .. ns.GetActiveProfileName() .. "' reset to factory defaults.")
end

function ns.ApplyPreset(silent)
    if not ns.db then return end
    local p = ns.db.profile
    local key = p.preset or "20/20/20"
    if key == "CUSTOM" then
        p.customWorkMinutes = math.max(1, math.min(120, math.floor(tonumber(p.customWorkMinutes) or 20)))
        p.customRestSeconds = math.max(5, math.min(120, math.floor(tonumber(p.customRestSeconds) or 20)))
        p.customDistanceFeet = math.max(1, math.min(100, math.floor(tonumber(p.customDistanceFeet) or 20)))
        p.workDuration = p.customWorkMinutes * 60
        p.restDuration = p.customRestSeconds
        p.distanceFeet = p.customDistanceFeet
    else
        local pre = ns.PRESETS[key] or ns.PRESETS["20/20/20"]
        p.preset = ns.PRESETS[key] and key or "20/20/20"
        p.workDuration = pre.work
        p.restDuration = pre.rest
        p.distanceFeet = pre.distance
        p.customWorkMinutes = math.floor(pre.work / 60 + 0.5)
        p.customRestSeconds = pre.rest
        p.customDistanceFeet = pre.distance
    end
    if not silent then
        ns.Fire("TimersChanged")
        ns.Fire("SettingsChanged")
        ns.Fire("ConfigRefresh")
    end
end

function ns.SetPreset(key)
    if not ns.db then return end
    local p = ns.db.profile
    local preset = ns.PRESET_ALIASES[string.lower(key or "")]
    if not preset then
        ns.Print("Unknown preset. Use 20, 30, 45, 60 or custom.")
        return false
    end
    p.preset = preset
    ns.ApplyPreset()
    if ns.state == ns.RUNNING or ns.state == ns.PREPARE then
        ns.timeRemaining = p.workDuration
        if ns.state == ns.PREPARE then
            ns.SetState(ns.RUNNING)
        end
    elseif ns.state == ns.PAUSED then
        ns.timeRemaining = p.workDuration
    end
    ns.Log("PRESET_CHANGED", string.format("%s (%d min work / %ds rest / %d ft)", preset, math.floor(p.workDuration / 60 + 0.5), p.restDuration, p.distanceFeet))
    ns.Print(string.format("Preset: %s - %d min work, %ds rest, look %d ft away.", preset, math.floor(p.workDuration / 60 + 0.5), p.restDuration, p.distanceFeet))
    ns.Fire("TimersChanged")
    ns.Fire("SettingsChanged")
    ns.Fire("ConfigRefresh")
    return true
end

function ns.FormatTime(seconds)
    seconds = math.max(0, math.floor((tonumber(seconds) or 0) + 0.5))
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

function ns.FormatMessage(msg)
    if not ns.db or not msg then return "" end
    msg = tostring(msg)
    msg = string.gsub(msg, "{distance}", tostring(ns.db.profile.distanceFeet or 20))
    msg = string.gsub(msg, "{rest}", tostring(ns.db.profile.restDuration or 20))
    return msg
end

local SOUND_INFO = {
    ["Sound\\Interface\\RaidWarning.wav"] = { kit = 8959, kitName = "RAID_WARNING", alt = "Sound\\Interface\\RaidWarning.ogg" },
    ["Sound\\Interface\\ReadyCheck.wav"] = { kit = 8960, kitName = "READY_CHECK", alt = "Sound\\Interface\\ReadyCheck.ogg" },
    ["Sound\\Interface\\MapPing.wav"] = { kit = 3175, kitName = "MAP_PING", alt = "Sound\\Interface\\MapPing.ogg" },
    ["Sound\\Interface\\LevelUp.wav"] = { kit = 618, kitName = "LEVELUP", alt = "Sound\\Interface\\LevelUp.ogg" },
    ["Sound\\Interface\\AlarmClockWarning3.wav"] = { kit = 12889, kitName = "ALARM_CLOCK_WARNING_3", alt = "Sound\\Interface\\AlarmClockWarning3.ogg" },
    ["Sound\\Interface\\iTellMessage.wav"] = { kit = 3081, kitName = "TELL_MESSAGE", alt = "Sound\\Interface\\iTellMessage.ogg" },
    ["Sound\\Interface\\PVPThroughQueue.wav"] = { kit = 8459, kitName = "PVP_THROUGH_QUEUE", alt = "Sound\\Interface\\PVPThroughQueue.ogg" },
    ["Sound\\Interface\\AuctionWindowOpen.wav"] = { kit = 5274, kitName = "AUCTION_WINDOW_OPEN", alt = "Sound\\Interface\\AuctionWindowOpen.ogg" },
    ["Sound\\Interface\\Error.wav"] = { kit = 17341, kitName = "LFG_DENIED", alt = "Sound\\Interface\\Error.ogg" },
}

function ns.PlaySoundFile(sound, force)
    if not force and (not ns.db or not ns.db.profile.soundEnabled) then return end
    if not sound or sound == "" or sound == "None" then return end

    local num = tonumber(sound)
    if num and PlaySound then
        local ok = pcall(PlaySound, num, "Master")
        if ok then return end
        pcall(PlaySound, num)
        return
    end

    local info = SOUND_INFO[sound]
    if info and info.kit and PlaySound then
        local ok = pcall(PlaySound, info.kit, "Master")
        if ok then return end
        pcall(PlaySound, info.kit)
    end

    if info and info.kitName and SOUNDKIT and SOUNDKIT[info.kitName] and PlaySound then
        local ok = pcall(PlaySound, SOUNDKIT[info.kitName], "Master")
        if ok then return end
        pcall(PlaySound, SOUNDKIT[info.kitName])
    end

    if SOUNDKIT and type(sound) == "string" and SOUNDKIT[sound] and PlaySound then
        local ok = pcall(PlaySound, SOUNDKIT[sound], "Master")
        if ok then return end
        pcall(PlaySound, SOUNDKIT[sound])
    end

    if PlaySoundFile then
        local ok = pcall(PlaySoundFile, sound, "Master")
        if not ok then
            pcall(PlaySoundFile, sound)
        end
        if info and info.alt then
            pcall(PlaySoundFile, info.alt, "Master")
        end
    end
end

function ns.Log(event, detail)
    if not ns.db then return end
    local logs = ns.db.logs
    table.insert(logs, {
        timestamp = date("%Y-%m-%d %H:%M:%S"),
        event = tostring(event or "EVENT"),
        detail = tostring(detail or ""),
    })
    while #logs > 100 do
        table.remove(logs, 1)
    end
    ns.Fire("LogUpdated")
end

function ns.BumpStat(key)
    if not ns.db then return end
    if ns.db.stats[key] ~= nil then
        ns.db.stats[key] = ns.db.stats[key] + 1
    end
    if ns.session[key] ~= nil then
        ns.session[key] = ns.session[key] + 1
    end
    ns.Fire("StatsChanged")
end

function ns.Compliance(stats)
    stats = stats or (ns.db and ns.db.stats)
    if not stats then return 100 end
    local total = (stats.completed or 0) + (stats.snoozed or 0) + (stats.combatInterrupted or 0) + (stats.manualAborted or 0)
    if total <= 0 then return 100 end
    return math.floor(((stats.completed or 0) / total) * 100 + 0.5)
end

function ns.GetComplianceTarget()
    local p = ns.db and ns.db.profile
    return (p and tonumber(p.complianceTarget)) or 90
end

local function DateToDayNumber(dateStr)
    if type(dateStr) ~= "string" then return nil end
    local y, m, d = string.match(dateStr, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return nil end
    local ok, ts = pcall(time, { year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
    if not ok or not ts then return nil end
    return math.floor(ts / 86400)
end

function ns.GetUnlockedAchievementCount()
    local unlocked = 0
    local ach = ns.db and ns.db.achievements or {}
    for _, def in ipairs(ns.ACHIEVEMENTS) do
        if ach[def.id] then
            unlocked = unlocked + 1
        end
    end
    return unlocked, #ns.ACHIEVEMENTS
end

function ns.EvaluateAchievements(silent)
    if not ns.db then return end
    local s = ns.db.stats or {}
    local st = ns.db.streaks or {}
    local p = ns.db.profile or {}
    local ach = ns.db.achievements
    local today = date("%Y-%m-%d")
    local unlockedAny = false
    for _, def in ipairs(ns.ACHIEVEMENTS) do
        if not ach[def.id] and def.check and def.check(s, st, p) then
            ach[def.id] = today
            unlockedAny = true
            if not silent then
                ns.Log("ACHIEVEMENT", def.name .. " - " .. def.desc)
                ns.Print("|cffffd100Milestone unlocked:|r " .. def.name .. " (" .. def.desc .. ")")
            end
        end
    end
    if unlockedAny then
        ns.Fire("AchievementsChanged")
    end
end

function ns.CheckStreakRollover()
    if not ns.db or not ns.db.streaks then return end
    local st = ns.db.streaks
    local today = date("%Y-%m-%d")
    local dLast = DateToDayNumber(st.lastBreakDate)
    local dNow = DateToDayNumber(today)
    if dLast and dNow then
        if (dNow - dLast) > 1 then
            st.dailyStreak = 0
        end
        if (dNow - dLast) > 13 then
            st.weeklyStreak = 0
        end
    end
    local curWeek = date("%Y-W%W")
    if st.weekKey and st.weekKey ~= curWeek then
        if (st.weeklyBreaks or 0) == 0 then
            st.weeklyStreak = 0
        end
        st.weekKey = curWeek
        st.weeklyBreaks = 0
    end
end

function ns.RecordBreakStreak()
    if not ns.db or not ns.db.streaks then return end
    local st = ns.db.streaks
    local today = date("%Y-%m-%d")
    local curWeek = date("%Y-W%W")
    local dLast = DateToDayNumber(st.lastBreakDate)
    local dNow = DateToDayNumber(today)

    if st.lastBreakDate ~= today then
        if dLast and dNow and (dNow - dLast) == 1 then
            st.dailyStreak = (st.dailyStreak or 0) + 1
        else
            st.dailyStreak = 1
        end
        st.lastBreakDate = today
        if st.dailyStreak > (st.bestDailyStreak or 0) then
            st.bestDailyStreak = st.dailyStreak
        end
    end

    if st.weekKey ~= curWeek then
        st.weekKey = curWeek
        st.weeklyBreaks = 1
        if dLast and dNow and (dNow - dLast) <= 13 then
            st.weeklyStreak = (st.weeklyStreak or 0) + 1
        else
            st.weeklyStreak = 1
        end
        if st.weeklyStreak > (st.bestWeeklyStreak or 0) then
            st.bestWeeklyStreak = st.weeklyStreak
        end
    else
        st.weeklyBreaks = (st.weeklyBreaks or 0) + 1
        if (st.weeklyStreak or 0) == 0 then
            st.weeklyStreak = 1
            if st.weeklyStreak > (st.bestWeeklyStreak or 0) then
                st.bestWeeklyStreak = st.weeklyStreak
            end
        end
    end

    ns.EvaluateAchievements(false)
    ns.Fire("StatsChanged")
end

ns.hydrationRemaining = 3600
ns.hydrationDue = false

function ns.DismissHydration()
    ns.hydrationDue = false
    local p = ns.db and ns.db.profile
    ns.hydrationRemaining = ((p and p.hydrationIntervalMinutes) or 60) * 60
    ns.Fire("HydrationDismissed")
end

function ns.SnoozeHydration(minutes)
    ns.hydrationDue = false
    ns.hydrationRemaining = (tonumber(minutes) or 10) * 60
    ns.Log("HYDRATION_SNOOZED", "+" .. tostring(tonumber(minutes) or 10) .. "m")
    ns.Fire("HydrationDismissed")
end

function ns.TestHydration()
    ns.hydrationDue = true
    local p = ns.db and ns.db.profile
    if p then
        ns.PlaySoundFile(p.soundWarning, true)
    end
    ns.Log("HYDRATION_DUE", "Hourly hydration and posture reminder")
    ns.Fire("HydrationDue")
end

function ns.InCombat()
    return UnitAffectingCombat("player") and true or false
end

function ns.IsDeadOrGhost()
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return true end
    if UnitIsDead and UnitIsDead("player") then return true end
    if UnitIsGhost and UnitIsGhost("player") then return true end
    return false
end

function ns.InVehicle()
    if UnitInVehicle and UnitInVehicle("player") then return true end
    if UnitHasVehicleUI and UnitHasVehicleUI("player") then return true end
    return false
end

function ns.InCinematic()
    if InCinematic and InCinematic() then return true end
    if CinematicFrame and CinematicFrame:IsShown() then return true end
    if MovieFrame and MovieFrame:IsShown() then return true end
    return false
end

function ns.IsContextSafe()
    if ns.InCombat() then return false, "IN COMBAT - WAITING" end
    local p = ns.db and ns.db.profile
    if (not p or p.holdOnDeath ~= false) and ns.IsDeadOrGhost() then
        return false, "DEAD / GHOST - WAITING"
    end
    if (not p or p.holdOnVehicle ~= false) and ns.InVehicle() then
        return false, "IN VEHICLE - WAITING"
    end
    if ns.InCinematic() then
        return false, "CINEMATIC - WAITING"
    end
    return true, nil
end

function ns.SetState(newState)
    local old = ns.state
    if old == newState then return end
    ns.state = newState
    ns.readyRepeatTimer = 0
    ns.Fire("StateChanged", newState, old)
end

function ns.ResetTimer(silent)
    if not ns.db then return end
    if ns.state == ns.RESTING then
        ns.AbortRest("Reset during break")
    end
    ns.timeRemaining = ns.db.profile.workDuration
    if ns.state ~= ns.RUNNING then
        ns.SetState(ns.RUNNING)
    end
    if not silent then
        ns.Log("RESET", "Work timer reset to " .. ns.FormatTime(ns.timeRemaining))
    end
    ns.Fire("TimersChanged")
end

function ns.PauseTimer()
    if not ns.db then return false end
    if ns.state == ns.RUNNING or ns.state == ns.PREPARE or ns.state == ns.READY_WAITING then
        ns.resumeState = ns.state
        ns.SetState(ns.PAUSED)
        ns.Log("PAUSED", "Timer paused")
        return true
    end
    return false
end

function ns.ResumeTimer()
    if not ns.db then return false end
    if ns.state ~= ns.PAUSED then return false end
    local back = ns.resumeState
    if back ~= ns.RUNNING and back ~= ns.PREPARE and back ~= ns.READY_WAITING then
        back = ns.RUNNING
    end
    if back == ns.PREPARE and ns.timeRemaining > (ns.db.profile.warningDuration or 60) then
        back = ns.RUNNING
    end
    ns.resumeState = nil
    ns.SetState(back)
    ns.Log("RESUMED", "Timer resumed")
    return true
end

function ns.SetEnabled(on)
    if not ns.db then return end
    local p = ns.db.profile
    on = on and true or false
    if on == p.enabled then return end
    p.enabled = on
    if on then
        if ns.timeRemaining <= 0 then
            ns.timeRemaining = p.workDuration
        end
        ns.SetState(ns.RUNNING)
        ns.Log("ENABLED", "Addon enabled")
    else
        if ns.state == ns.RESTING then
            ns.AbortRest("Disabled")
        end
        ns.resumeState = nil
        ns.SetState(ns.PAUSED)
        ns.Log("DISABLED", "Addon disabled")
    end
    ns.Fire("TimersChanged")
end

function ns.Snooze(seconds)
    if not ns.db then return end
    if ns.state ~= ns.RUNNING and ns.state ~= ns.PREPARE and ns.state ~= ns.READY_WAITING then
        ns.Print("Snooze is only available while the break is pending.")
        return false
    end
    seconds = math.floor(tonumber(seconds) or ns.db.profile.snoozeDuration)
    if seconds <= 0 then seconds = ns.db.profile.snoozeDuration end
    ns.timeRemaining = math.max(0, ns.timeRemaining) + seconds
    ns.BumpStat("snoozed")
    ns.Log("SNOOZED", "+" .. seconds .. "s")
    local warning = ns.db.profile.warningDuration or 60
    if ns.timeRemaining > warning then
        ns.SetState(ns.RUNNING)
    else
        ns.SetState(ns.PREPARE)
    end
    ns.Fire("TimersChanged")
    return true
end

function ns.ConfirmSafe(force)
    if not ns.db then return false end
    if ns.state == ns.RESTING then return false end
    local p = ns.db.profile
    local safe, reason = ns.IsContextSafe()
    if not safe then
        local blockedByCombat = ns.InCombat()
        local blockedByDeath = (not p or p.holdOnDeath ~= false) and ns.IsDeadOrGhost()
        if not force or blockedByCombat or blockedByDeath then
            ns.Log("SAFE_REFUSED", reason)
            ns.Print(reason .. " - wait until you are safe.")
            return false
        end
    end
    if not force and ns.state ~= ns.PREPARE and ns.state ~= ns.READY_WAITING then
        ns.Print("No break is pending right now.")
        return false
    end
    local p = ns.db.profile
    ns.restTimer = p.restDuration
    ns.timeRemaining = 0
    ns.taxiPrompt = false
    ns.craftPrompt = false
    if ns.AnnounceBreakStart then
        ns.AnnounceBreakStart()
    end
    ns.PlaySoundFile(p.soundBreakStart)
    ns.Log("BREAK_STARTED", string.format("%ds eye break started", p.restDuration))
    ns.SetState(ns.RESTING)
    ns.Fire("BreakStart")
    return true
end

function ns.CompleteRest()
    if not ns.db or ns.state ~= ns.RESTING then return end
    local p = ns.db.profile
    ns.PlaySoundFile(p.soundBreakEnd)
    if ns.AnnounceBreakEnd then
        ns.AnnounceBreakEnd()
    end
    ns.BumpStat("completed")
    ns.RecordBreakStreak()
    ns.Log("BREAK_COMPLETED", string.format("%ds rest finished", p.restDuration))
    ns.timeRemaining = p.workDuration
    ns.restTimer = 0
    ns.SetState(ns.RUNNING)
    ns.Fire("BreakEnd")
    ns.Fire("TimersChanged")
end

function ns.InterruptRestByCombat()
    if not ns.db or ns.state ~= ns.RESTING then return end
    ns.PlaySoundFile(ns.db.profile.soundCombatCancel)
    ns.BumpStat("combatInterrupted")
    ns.Log("INTERRUPTED_COMBAT", "Combat began during rest")
    ns.timeRemaining = 0
    ns.restTimer = 0
    ns.SetState(ns.READY_WAITING)
    ns.Fire("BreakInterrupted")
end

function ns.InterruptRestByDeath()
    if not ns.db or ns.state ~= ns.RESTING then return end
    ns.PlaySoundFile(ns.db.profile.soundCombatCancel)
    ns.BumpStat("combatInterrupted")
    ns.Log("INTERRUPTED_DEATH", "Player died during rest")
    ns.timeRemaining = 0
    ns.restTimer = 0
    ns.SetState(ns.READY_WAITING)
    ns.Fire("BreakInterrupted")
end

function ns.InterruptRestByCinematic()
    if not ns.db or ns.state ~= ns.RESTING then return end
    ns.Log("INTERRUPTED_CINEMATIC", "Cinematic began during rest")
    ns.timeRemaining = 0
    ns.restTimer = 0
    ns.SetState(ns.READY_WAITING)
    ns.Fire("BreakInterrupted")
end

function ns.AbortRest(reason)
    if not ns.db or ns.state ~= ns.RESTING then return end
    ns.BumpStat("manualAborted")
    ns.Log("ABORTED_MANUAL", reason or "Cancelled by player")
    ns.restTimer = 0
    if ns.db.profile.abortAction == "RESET" then
        ns.timeRemaining = ns.db.profile.workDuration
        ns.SetState(ns.RUNNING)
    else
        ns.timeRemaining = 0
        ns.resumeState = ns.READY_WAITING
        ns.SetState(ns.PAUSED)
    end
    ns.Fire("BreakAborted")
    ns.Fire("TimersChanged")
end

function ns.TestBreak()
    if not ns.db then return end
    if not ns.db.profile.enabled then
        ns.Print("Enable the addon first.")
        return
    end
    if ns.state == ns.RESTING then
        ns.Print("Finish or abort the current break first.")
        return
    end
    ns.Log("TEST", "5s test break started")
    ns.Print("Starting 5s test eye break overlay...")
    ns.restTimer = 5
    ns.timeRemaining = 0
    if ns.AnnounceBreakStart then
        ns.AnnounceBreakStart()
    end
    ns.PlaySoundFile(ns.db.profile.soundBreakStart, true)
    ns.SetState(ns.RESTING)
    ns.Fire("BreakStart")
    ns.Fire("TimersChanged")
end

function ns.Tick(dt)
    if not dbReady or not ns.db then return end
    local p = ns.db.profile

    if not p.enabled then
        ns.Fire("Tick", dt)
        return
    end

    if ns.state == ns.RUNNING then
        ns.timeRemaining = ns.timeRemaining - dt
        if ns.timeRemaining <= p.warningDuration then
            ns.timeRemaining = math.max(ns.timeRemaining, 0)
            ns.SetState(ns.PREPARE)
            ns.PlaySoundFile(p.soundWarning)
            ns.Log("WARNING", ns.FormatTime(p.warningDuration) .. " until break")
        end
    elseif ns.state == ns.PREPARE then
        ns.timeRemaining = ns.timeRemaining - dt
        if ns.timeRemaining <= 0 then
            ns.timeRemaining = 0
            ns.SetState(ns.READY_WAITING)
            ns.PlaySoundFile(p.soundReady)
            ns.Log("READY", "Break due - awaiting safety confirmation")
        end
    elseif ns.state == ns.RESTING then
        ns.restTimer = ns.restTimer - dt
        if ns.restTimer <= 0 then
            ns.restTimer = 0
            ns.CompleteRest()
        end
    elseif ns.state == ns.READY_WAITING then
        local safe = select(1, ns.IsContextSafe())
        if p.autoStartInInn and IsResting() and safe then
            ns.Log("AUTO_STARTED", "Resting area auto-start")
            ns.ConfirmSafe()
        elseif p.soundReadyRepeat and p.soundReadyRepeat > 0 and safe then
            ns.readyRepeatTimer = (ns.readyRepeatTimer or 0) + dt
            if ns.readyRepeatTimer >= p.soundReadyRepeat then
                ns.readyRepeatTimer = 0
                ns.PlaySoundFile(p.soundReady)
            end
        end
    end

    if p.hydrationEnabled and not ns.hydrationDue and ns.state ~= ns.PAUSED and ns.state ~= ns.RESTING then
        ns.hydrationRemaining = (ns.hydrationRemaining or ((p.hydrationIntervalMinutes or 60) * 60)) - dt
        if ns.hydrationRemaining <= 0 then
            local safe = select(1, ns.IsContextSafe())
            if safe then
                ns.hydrationRemaining = (p.hydrationIntervalMinutes or 60) * 60
                ns.hydrationDue = true
                ns.PlaySoundFile(p.soundWarning)
                ns.Log("HYDRATION_DUE", "Hourly hydration and posture reminder")
                ns.Fire("HydrationDue")
            else
                ns.hydrationRemaining = 0
            end
        end
    end

    ns.Fire("Tick", dt)
end

local ticker = CreateFrame("Frame", "EagleEye20Ticker", UIParent)
local accumulator = 0
local saveAccum = 0
local TICK = 0.1

ticker:SetScript("OnUpdate", function(_, elapsed)
    accumulator = accumulator + elapsed
    if accumulator < TICK then return end
    local dt = accumulator
    accumulator = 0
    ns.Tick(dt)
    saveAccum = saveAccum + dt
    if saveAccum >= 5 then
        saveAccum = 0
        ns.SaveTimer()
    end
end)

-- Timer persistence: snapshot is stored in SavedVariables with a wall-clock
-- timestamp so /reload, relog or restart resumes where it left off, minus the
-- real time that passed. A short gap never cancels a due break; only a long
-- absence (profile.absenceResetSeconds, default 5 min) starts the work timer fresh.
function ns.SaveTimer()
    if not dbReady or not ns.db then return end
    ns.db.timer = {
        state = ns.state,
        timeRemaining = ns.timeRemaining,
        resumeState = ns.resumeState,
        savedAt = time(),
    }
end

function ns.RestoreTimer()
    local t = ns.db and ns.db.timer
    if type(t) ~= "table" or type(t.savedAt) ~= "number" then return end
    local p = ns.db.profile
    if not p.enabled then return end
    local gap = math.max(0, time() - t.savedAt)
    local state = t.state
    local remaining = tonumber(t.timeRemaining) or p.workDuration

    if gap >= (p.absenceResetSeconds or 300) then
        ns.timeRemaining = p.workDuration
        if state == ns.PAUSED then
            ns.resumeState = t.resumeState
            ns.SetState(ns.PAUSED)
        end
        ns.Log("TIMER_RESTORED", string.format("Away %ds - work timer reset", gap))
        return
    end

    if state == ns.RESTING then
        -- Reloaded mid-break: the break is still owed.
        ns.timeRemaining = 0
        ns.SetState(ns.READY_WAITING)
    elseif state == ns.RUNNING or state == ns.PREPARE then
        remaining = remaining - gap
        if remaining <= 0 then
            ns.timeRemaining = 0
            ns.SetState(ns.READY_WAITING)
        else
            ns.timeRemaining = remaining
            ns.SetState(remaining <= (p.warningDuration or 60) and ns.PREPARE or ns.RUNNING)
        end
    elseif state == ns.PAUSED or state == ns.READY_WAITING then
        ns.timeRemaining = remaining
        ns.resumeState = t.resumeState
        ns.SetState(state)
    end
    ns.Log("TIMER_RESTORED", string.format("Resumed after %ds, %ds left", gap, math.floor(ns.timeRemaining)))
end

local function InitDB()
    if type(EagleEye20DB) ~= "table" then
        EagleEye20DB = {}
    end
    if type(EagleEye20DB.profiles) ~= "table" then
        EagleEye20DB.profiles = {}
        -- Migrate legacy single profile into "Default"
        if type(EagleEye20DB.profile) == "table" then
            EagleEye20DB.profiles["Default"] = deepCopy(EagleEye20DB.profile)
        else
            EagleEye20DB.profiles["Default"] = deepCopy(defaults.profile)
        end
        -- Seed starter activity profiles on first migration
        for pname, overrides in pairs(PROFILE_PRESET_TEMPLATES) do
            if not EagleEye20DB.profiles[pname] then
                local prof = deepCopy(defaults.profile)
                for k, v in pairs(overrides) do
                    prof[k] = deepCopy(v)
                end
                EagleEye20DB.profiles[pname] = prof
            end
        end
    end
    if type(EagleEye20DB.profiles["Default"]) ~= "table" then
        EagleEye20DB.profiles["Default"] = deepCopy(defaults.profile)
    end
    if type(EagleEye20DB.charProfiles) ~= "table" then
        EagleEye20DB.charProfiles = {}
    end
    local charKey = ns.GetCharacterKey()
    local activeName = EagleEye20DB.charProfiles[charKey]
    if not activeName or not EagleEye20DB.profiles[activeName] then
        activeName = "Default"
        EagleEye20DB.charProfiles[charKey] = activeName
    end
    EagleEye20DB.profile = EagleEye20DB.profiles[activeName]

    if type(EagleEye20DB.stats) ~= "table" then EagleEye20DB.stats = {} end
    if type(EagleEye20DB.streaks) ~= "table" then EagleEye20DB.streaks = {} end
    if type(EagleEye20DB.achievements) ~= "table" then EagleEye20DB.achievements = {} end
    if type(EagleEye20DB.logs) ~= "table" then EagleEye20DB.logs = {} end
    fillDefaults(EagleEye20DB.profile, defaults.profile)
    fillDefaults(EagleEye20DB.stats, defaults.stats)
    fillDefaults(EagleEye20DB.streaks, defaults.streaks)
    while #EagleEye20DB.logs > 100 do
        table.remove(EagleEye20DB.logs, 1)
    end

    ns.db = EagleEye20DB
    ns.ApplyPreset(true)
    ns.CheckStreakRollover()
    ns.EvaluateAchievements(true)
    ns.hydrationRemaining = (ns.db.profile.hydrationIntervalMinutes or 60) * 60
    dbReady = true

    ns.timeRemaining = ns.db.profile.workDuration
    ns.SetState(ns.db.profile.enabled and ns.RUNNING or ns.PAUSED)
    ns.RestoreTimer()

    for i = 1, #initQueue do
        local ok, err = pcall(initQueue[i])
        if not ok then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff3333EagleEye20 init error:|r " .. tostring(err))
        end
    end

    ns.Log("SESSION_START", "Eagle Eye " .. ns.version .. " loaded (" .. tostring(ns.db.profile.preset) .. ")")
    ns.Fire("DBReady")
    ns.Fire("TimersChanged")
end

local boot = CreateFrame("Frame", "EagleEye20Boot")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGOUT")
boot:SetScript("OnEvent", function(self, event, arg1)
    if event == "PLAYER_LOGOUT" then
        ns.SaveTimer()
        return
    end
    if event == "ADDON_LOADED" and arg1 == AddonName then
        self:UnregisterEvent("ADDON_LOADED")
        InitDB()
    end
end)

-- Taint block history for /ee20 taint. Records every
-- ADDON_ACTION_BLOCKED aimed at this addon during the session.
ns.taintBlocks = {}
local MAX_TAINT_BLOCKS = 20

function ns.TaintBlockRecord(fnName)
    table.insert(ns.taintBlocks, {
        time = date("%H:%M:%S"),
        fn = tostring(fnName or "?"),
    })
    while #ns.taintBlocks > MAX_TAINT_BLOCKS do
        table.remove(ns.taintBlocks, 1)
    end
end

local function PrintTaintReport()
    local n = #ns.taintBlocks
    if n == 0 then
        ns.Print("No taint blocks recorded this session. The popup (if seen) came from another addon or an earlier session.")
        return
    end
    ns.Print(n .. " taint block(s) this session:")
    for _, b in ipairs(ns.taintBlocks) do
        ns.Print("  [" .. b.time .. "] blocked call: " .. b.fn)
    end
    ns.Print("Enable /console taintLog 2, /reload, then check WoW Logs\\taint.log for the full call chain.")
end

local function PrintHelp()
    ns.Print("Commands:")
    ns.Print("  /ee20 start | pause | reset")
    ns.Print("  /ee20 safe | confirm  - start the break when safe")
    ns.Print("  /ee20 action  - smart action (Safe Now / Pause / Shift=Snooze / Ctrl=Reset)")
    ns.Print("  /ee20 snooze [seconds]")
    ns.Print("  /ee20 preset [20|30|45|60|custom]")
    ns.Print("  /ee20 profile [name|list|new <name>|delete <name>]")
    ns.Print("  /ee20 defaults  - reset active profile to factory defaults")
    ns.Print("  /ee20 hydrate | exercise  - preview wellness prompts")
    ns.Print("  /ee20 log")
    ns.Print("  /ee20 lock  - lock or unlock the floating widget")
    ns.Print("  /ee20 style [panel|button|macro]  - switch widget/action bar mode")
    ns.Print("  /ee20 macro  - create & pick up an Action Bar macro")
    ns.Print("  /ee20 widget | show  - show or hide the floating countdown widget")
    ns.Print("  /ee20 minimap  - show or hide the minimap button")
    ns.Print("  /ee20 panic  - force-clear the break overlay if it gets stuck")
    ns.Print("  /ee20 taint  - show which protected calls were blocked this session")
    ns.Print("  /ee20 test  - 5 second test cycle")
end

function ns.DoSmartAction()
    if not ns.db then return false end
    local p = ns.db.profile
    if IsControlKeyDown and IsControlKeyDown() then
        ns.ResetTimer()
        ns.Print("Timer reset to " .. ns.FormatTime(ns.timeRemaining) .. ".")
        return true
    end
    if IsShiftKeyDown and IsShiftKeyDown() then
        if ns.Snooze() then
            ns.Print("Snoozed. Next gate in " .. ns.FormatTime(ns.timeRemaining) .. ".")
            return true
        end
        return false
    end
    if not p.enabled then
        ns.SetEnabled(true)
        ns.Print("Timer enabled (" .. ns.FormatTime(ns.timeRemaining) .. " remaining).")
        return true
    end
    if ns.state == ns.READY_WAITING or ns.state == ns.PREPARE or ns.taxiPrompt or ns.craftPrompt then
        return ns.ConfirmSafe(ns.taxiPrompt or ns.craftPrompt)
    elseif ns.state == ns.PAUSED then
        if ns.ResumeTimer() then
            ns.Print("Timer resumed (" .. ns.FormatTime(ns.timeRemaining) .. " remaining).")
            return true
        end
        return false
    elseif ns.state == ns.RESTING then
        ns.Print("Eye break in progress (" .. tostring(math.max(0, math.ceil(ns.restTimer))) .. "s left).")
        return false
    else
        if ns.PauseTimer() then
            ns.Print("Timer paused (" .. ns.FormatTime(ns.timeRemaining) .. " remaining).")
            return true
        end
        return false
    end
end

function ns.CreateOrPickupMacro()
    if InCombatLockdown and InCombatLockdown() then
        ns.Print("Cannot create or pick up macros while in combat.")
        return false
    end
    if not (GetMacroIndexByName and CreateMacro and PickupMacro) then
        ns.Print("Macro API is not available on this client.")
        return false
    end
    local macroName = "EagleEye20"
    local macroIcon = "Ability_Hunter_EagleEye"
    local macroBody = "/ee20 action"
    local idx = GetMacroIndexByName(macroName)
    if not idx or idx == 0 then
        local ok, res = pcall(CreateMacro, macroName, macroIcon, macroBody, false)
        if not ok or not res or res == 0 then
            -- Fallback to per-character macro slot if account-wide slots are full
            ok, res = pcall(CreateMacro, macroName, macroIcon, macroBody, true)
        end
        if ok and res and res > 0 then
            idx = res
            ns.Print("Created macro '" .. macroName .. "'. Drop it onto any action bar slot!")
        else
            ns.Print("Could not create macro (macro slots may be full).")
            return false
        end
    else
        if EditMacro then
            pcall(EditMacro, idx, macroName, macroIcon, macroBody)
        end
        ns.Print("Picked up '" .. macroName .. "' macro. Drop it onto any action bar slot!")
    end
    pcall(PickupMacro, idx)
    return true
end

local function Trim(s)
    return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function HandlePresetCommand(arg)
    arg = Trim(arg)
    if arg == "" then
        local p = ns.db.profile
        local label = p.preset == "CUSTOM" and "CUSTOM" or tostring(p.preset)
        ns.Print(string.format("Active preset: %s - %d min work, %ds rest, look %d ft away.", label, math.floor(p.workDuration / 60 + 0.5), p.restDuration, p.distanceFeet))
        ns.Print("Options: 20/20/20, 30/30/20, 45/45/20, 60/60/20, custom")
        return
    end
    local key = (string.match(arg, "^(%S+)") or ""):lower()
    ns.SetPreset(key)
end

local function SlashHandler(msg)
    if not ns.db then
        ns.Print("Still loading, try again in a moment.")
        return
    end
    local full = Trim(msg)
    local cmd, rest = string.match(full, "^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" then
        if ns.OpenConfig then
            ns.OpenConfig()
        end
    elseif cmd == "start" then
        if ns.ResumeTimer() then
            ns.Print("Timer resumed.")
        elseif ns.state == ns.RUNNING then
            ns.Print("Timer is already running.")
        else
            ns.ResetTimer()
            ns.Print("Timer started.")
        end
    elseif cmd == "pause" then
        if ns.PauseTimer() then
            ns.Print("Timer paused.")
        elseif ns.state == ns.PAUSED then
            ns.Print("Timer is already paused.")
        end
    elseif cmd == "reset" then
        ns.ResetTimer()
        ns.Print("Timer reset to " .. ns.FormatTime(ns.timeRemaining) .. ".")
    elseif cmd == "safe" or cmd == "confirm" then
        ns.ConfirmSafe()
    elseif cmd == "action" then
        ns.DoSmartAction()
    elseif cmd == "macro" then
        ns.CreateOrPickupMacro()
    elseif cmd == "overlay" then
        if ns.DebugMacroOverlay then
            ns.DebugMacroOverlay()
        else
            ns.Print("UI_MacroOverlay.lua is not loaded yet — do a full WoW exit and relaunch (not just /reload) so WoW reads the updated .toc.")
        end
    elseif cmd == "style" then
        if ns.db then
            local p = ns.db.profile
            local arg = (rest or ""):lower()
            if arg == "button" or arg == "action" or arg == "actionbar" then
                p.widgetStyle = "ACTION_BUTTON"
                p.showWidget = true
            elseif arg == "macro" or arg == "bar" or arg == "none" then
                p.widgetStyle = "MACRO_ONLY"
                p.showWidget = false
            elseif arg == "panel" or arg == "standard" or arg == "classic" or arg == "widget" then
                p.widgetStyle = "PANEL"
                p.showWidget = true
            else
                if p.widgetStyle == "ACTION_BUTTON" then
                    p.widgetStyle = "MACRO_ONLY"
                    p.showWidget = false
                elseif p.widgetStyle == "MACRO_ONLY" then
                    p.widgetStyle = "PANEL"
                    p.showWidget = true
                else
                    p.widgetStyle = "ACTION_BUTTON"
                    p.showWidget = true
                end
            end
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
            ns.Fire("SettingsChanged")
            ns.Fire("ConfigRefresh")
            local modeLabel = (p.widgetStyle == "ACTION_BUTTON" and "Action Bar Button")
                or (p.widgetStyle == "MACRO_ONLY" and "Action Bar Macro Only")
                or "Standard Panel"
            ns.Print("Display mode set to: " .. modeLabel .. ".")
        end
    elseif cmd == "snooze" then
        if ns.Snooze(tonumber(rest)) then
            ns.Print("Snoozed. Next gate in " .. ns.FormatTime(ns.timeRemaining) .. ".")
        end
    elseif cmd == "log" then
        if ns.ToggleLog then ns.ToggleLog() end
    elseif cmd == "lock" then
        if ns.db then
            local p = ns.db.profile
            p.locked = not p.locked
            ns.Fire("SettingsChanged")
            ns.Fire("ConfigRefresh")
            ns.Print("Floating widget " .. (p.locked and "locked." or "unlocked."))
        end
    elseif cmd == "center" then
        if ns.db then
            local p = ns.db.profile
            p.widgetPoint = "CENTER"
            p.widgetRelPoint = "CENTER"
            p.widgetX = 0
            p.widgetY = 0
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
            ns.Print("Floating countdown widget centered and shown.")
        end
    elseif cmd == "widget" or cmd == "show" then
        if ns.db then
            local p = ns.db.profile
            p.showWidget = not p.showWidget
            if ns.ApplyWidgetSettings then ns.ApplyWidgetSettings() end
            ns.Fire("SettingsChanged")
            ns.Fire("ConfigRefresh")
            ns.Print("Floating countdown widget " .. (p.showWidget and "shown" or "hidden") .. ".")
        end
    elseif cmd == "minimap" then
        if ns.db then
            local p = ns.db.profile
            p.showMinimap = not p.showMinimap
            if ns.ApplyMinimapSettings then ns.ApplyMinimapSettings() end
            ns.Fire("SettingsChanged")
            ns.Fire("ConfigRefresh")
            ns.Print("Minimap button " .. (p.showMinimap and "shown" or "hidden") .. ".")
        end
    elseif cmd == "taint" then
        PrintTaintReport()
    elseif cmd == "test" then
        ns.TestBreak()
    elseif cmd == "panic" or cmd == "dismiss" then
        -- Recovery hatch: the break overlay covers the screen and blocks
        -- clicks by design, so provide a way to force-clear it.
        if ns.DismissBlackout then ns.DismissBlackout() end
        if ns.state == ns.RESTING then
            ns.AbortRest("Panic command")
        end
        ns.Print("Overlay cleared.")
    elseif cmd == "preset" then
        HandlePresetCommand(rest)
    elseif cmd == "profile" then
        local sub, arg = string.match(Trim(rest), "^(%S*)%s*(.-)$")
        local subLower = (sub or ""):lower()
        if subLower == "" or subLower == "list" then
            ns.Print("Active profile: " .. ns.GetActiveProfileName())
            ns.Print("Available: " .. table.concat(ns.GetProfileNames(), ", "))
        elseif subLower == "new" or subLower == "create" then
            ns.CreateProfile(arg, true)
        elseif subLower == "delete" or subLower == "remove" then
            ns.DeleteProfile(arg)
        else
            -- Match case-insensitively against existing profiles
            local matched
            for _, pname in ipairs(ns.GetProfileNames()) do
                if pname:lower() == Trim(rest):lower() then
                    matched = pname
                    break
                end
            end
            if ns.SwitchProfile(matched or Trim(rest)) then
                ns.Print("Active profile: " .. ns.GetActiveProfileName())
            end
        end
    elseif cmd == "defaults" then
        ns.ResetProfileToDefaults()
    elseif cmd == "hydrate" then
        ns.TestHydration()
    elseif cmd == "exercise" then
        ns.Fire("ShowPostBreakExercise", true)
    elseif cmd == "help" then
        PrintHelp()
    else
        PrintHelp()
    end
end

SLASH_EAGLEEYE201 = "/ee20"
SLASH_EAGLEEYE202 = "/eagleeye20"
SLASH_EAGLEEYE203 = "/202020"
SlashCmdList["EAGLEEYE20"] = SlashHandler
