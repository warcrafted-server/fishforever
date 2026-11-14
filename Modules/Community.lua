local ADDON, ns = ...

local Community = ns:NewModule("Community")

local INSTALL_ID_LENGTH = 12
local CHECK_DELAY = 20
local CHECK_INTERVAL = 600
local DAY_SECONDS = 86400
local HEX = "0123456789abcdef"

local fishing = false
local reminderStarted = false
local reminderTicker

local function isSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
end

local function currentTime()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and type(value) == "number" and not isSecret(value) then
            return value
        end
    end
    return 0
end

local function currentUptime()
    if type(GetTime) == "function" then
        local ok, value = pcall(GetTime)
        if ok and type(value) == "number" and not isSecret(value) then
            return value
        end
    end
    return 0
end

local function ensureInstallId()
    if ns.readOnlyData then
        return
    end
    local db = ns.db
    if type(db) ~= "table" then
        return
    end
    if type(db.installId) == "string" and db.installId ~= "" then
        return
    end

    -- This client does not expose math.randomseed; it seeds math.random itself.
    local seed = math.floor(currentTime() + currentUptime() * 1000)
    if type(math.randomseed) == "function" then
        pcall(math.randomseed, seed)
    end
    local chars = {}
    for index = 1, INSTALL_ID_LENGTH do
        local position = (math.random(1, #HEX) + seed * index) % #HEX + 1
        chars[index] = HEX:sub(position, position)
    end
    db.installId = table.concat(chars)
end

local function isFishingSpell(spellID)
    if type(ns.IsFishingSpell) ~= "function" then
        return false
    end
    local ok, result = pcall(ns.IsFishingSpell, spellID)
    return ok and result == true
end

local function isFishingChannel()
    if type(UnitChannelInfo) ~= "function" then
        return false
    end
    local values = { pcall(UnitChannelInfo, "player") }
    if not values[1] or values[2] == nil then
        return false
    end
    -- Same index logic as Core/Diag.lua: the spellID moved between client generations.
    local count = #values
    local spellIndex = count >= 11 and 9 or (count == 10 and 10 or count)
    local spellID = values[spellIndex]
    return type(spellID) == "number" and isFishingSpell(spellID)
end

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, _, unit, _, spellID)
    if unit == "player" then
        fishing = isFishingSpell(spellID)
    end
end)

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, _, unit)
    if unit == "player" then
        fishing = false
    end
end)

local function windowShown(name)
    local frame = _G[name]
    if not frame or type(frame.IsShown) ~= "function" then
        return false
    end
    local ok, shown = pcall(frame.IsShown, frame)
    return ok and shown == true
end

local function otherWindowShown()
    return windowShown("FishForeverStats")
        or windowShown("FishForeverZones")
        or windowShown("FishForeverConsent")
        or windowShown("FishForeverExport")
end

local function pendingCount()
    local recorder = ns.modules and ns.modules.Recorder
    if not recorder or type(recorder.PendingCount) ~= "function" then
        return 0
    end
    local ok, value = pcall(recorder.PendingCount, recorder)
    if ok and type(value) == "number" and not isSecret(value) then
        return value
    end
    return 0
end

local function checkReminder()
    if ns.readOnlyData then
        return
    end
    local db = ns.db
    local consent = db and db.consent
    local community = consent and consent.community
    if type(consent) ~= "table" or type(community) ~= "table" then
        return
    end
    if consent.shareCommunity ~= true or community.neverAsk == true then
        return
    end

    if type(InCombatLockdown) == "function" then
        local ok, combat = pcall(InCombatLockdown)
        if not ok or combat then
            return
        end
    end
    if fishing or isFishingChannel() or otherWindowShown() then
        return
    end

    local pending = pendingCount()
    local now = currentTime()
    local catchThreshold = tonumber(community.catchThreshold) or 150
    local dayThreshold = tonumber(community.dayThreshold) or 14
    local thresholdReached = pending >= catchThreshold
    local dailyDue = pending > 0
        and (now - (tonumber(community.lastPrompt) or 0)) >= dayThreshold * DAY_SECONDS
    if not (thresholdReached or dailyDue) then
        return
    end

    local exportWindow = ns.UI and ns.UI.ExportWindow
    if not exportWindow or type(exportWindow.Show) ~= "function" then
        return
    end
    local ok, shown = pcall(exportWindow.Show, exportWindow, true)
    if ok and shown ~= false then
        community.lastPrompt = currentTime()
    end
end

local function startReminder()
    if reminderStarted then
        return
    end
    reminderStarted = true
    if type(C_Timer) ~= "table" then
        return
    end

    if type(C_Timer.After) == "function" then
        pcall(C_Timer.After, CHECK_DELAY, function()
            pcall(checkReminder)
        end)
    end
    if type(C_Timer.NewTicker) == "function" then
        local ok, ticker = pcall(C_Timer.NewTicker, CHECK_INTERVAL, function()
            pcall(checkReminder)
        end)
        if ok and ticker then
            reminderTicker = ticker
        end
    end
end

function Community:MarkSent()
    if ns.readOnlyData then
        return
    end
    local db = ns.db
    if type(db) ~= "table" then
        return
    end

    local finds = db.finds
    local catches = finds and finds.catches
    if type(catches) == "table" then
        for _, items in pairs(catches) do
            if type(items) == "table" then
                for _, entry in pairs(items) do
                    if type(entry) == "table" and type(entry.total) == "number"
                        and not isSecret(entry.total) then
                        entry.shared = entry.total
                    end
                end
            end
        end
    end

    local consent = db.consent
    local community = type(consent) == "table" and consent.community or nil
    if type(community) == "table" then
        local now = currentTime()
        community.lastExport = now
        community.lastPrompt = now
    end
end

ns:RegisterEvent("PLAYER_LOGIN", function()
    if ns.readOnlyData then
        return
    end
    ensureInstallId()
    startReminder()
end)
