local ADDON, ns = ...

-- Makes the splash of a bite audible: effects up, music and ambience down
-- while fishing. BiteWatch sees that same sound, so the game must also keep
-- its sound on when another window is active.

local SoundBoost = ns:NewModule("SoundBoost")

-- Absolute values for effects; music and ambience are scaled from the
-- player's own volume so they get quieter instead of disappearing.
local BOOST = {
    Sound_EnableSFX = "1",
    Sound_SFXVolume = "1.0",
}
local DIM_CVARS = { "Sound_MusicVolume", "Sound_AmbienceVolume" }
local MUTE_CVARS = { "Sound_MusicVolume", "Sound_AmbienceVolume", "Sound_DialogVolume" }
-- Not zero: the client stops the music at zero and does not take it up again.
local MUTED = 0.01

local BACKGROUND_CVAR = "Sound_EnableSoundWhenGameIsInBG"

local restoreToken = 0

local function restoreDelay()
    local alert = ns.db and ns.db.settings.alert
    local delay = alert and alert.restoreDelay
    if type(delay) ~= "number" then
        delay = 10
    end
    if delay < 0 then
        delay = 0
    elseif delay > 60 then
        delay = 60
    end
    return delay
end

local function getCVar(name)
    if C_CVar and C_CVar.GetCVar then
        return C_CVar.GetCVar(name)
    end
    return GetCVar(name)
end

local function setCVar(name, value)
    if C_CVar and C_CVar.SetCVar then
        C_CVar.SetCVar(name, value)
    else
        SetCVar(name, value)
    end
end

local function enabled()
    return ns.db and ns.db.settings.alert.sound
end

-- Originals live in SavedVariables so a crash or /reload mid-fishing can
-- still give the player their own volumes back.
function SoundBoost:Start()
    restoreToken = restoreToken + 1
    local alert = ns.db and ns.db.settings.alert
    local background = alert and alert.bite and alert.background
    if not alert or alert.savedVolumes or not (enabled() or background) then
        return
    end
    local saved = {}
    alert.savedVolumes = saved
    if background then
        saved[BACKGROUND_CVAR] = getCVar(BACKGROUND_CVAR)
        setCVar(BACKGROUND_CVAR, "1")
    end
    if not enabled() then
        return
    end
    if alert.boostSFX then
        for name, value in pairs(BOOST) do
            saved[name] = getCVar(name)
            setCVar(name, value)
        end
    end
    local percent = tonumber(alert.dim) or 30
    local factor = percent / 100
    if factor < 0 then
        factor = 0
    elseif factor > 1 then
        factor = 1
    end
    local names = alert.mute and MUTE_CVARS or DIM_CVARS
    for index = 1, #names do
        local name = names[index]
        local current = getCVar(name)
        saved[name] = current
        local number = tonumber(current)
        if number then
            setCVar(name, string.format("%.2f", alert.mute and math.min(number, MUTED) or number * factor))
        end
    end
end

function SoundBoost:Restore()
    restoreToken = restoreToken + 1
    local alert = ns.db and ns.db.settings.alert
    local saved = alert and alert.savedVolumes
    if not saved then
        return
    end
    for name, value in pairs(saved) do
        if value ~= nil then
            setCVar(name, value)
        end
    end
    alert.savedVolumes = nil
end

function SoundBoost:ScheduleRestore()
    restoreToken = restoreToken + 1
    local token = restoreToken
    C_Timer.After(restoreDelay(), function()
        if token == restoreToken then
            SoundBoost:Restore()
        end
    end)
end

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, _, unit, _, spellID)
    if unit == "player" and ns.IsFishingSpell(spellID) then
        SoundBoost:Start()
    end
end)

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, _, unit, _, spellID)
    if unit == "player" and ns.IsFishingSpell(spellID) then
        SoundBoost:ScheduleRestore()
    end
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
    SoundBoost:Restore()
end)

ns:RegisterEvent("PLAYER_LOGOUT", function()
    SoundBoost:Restore()
end)

ns:RegisterSlashCommand("sound", function()
    local alert = ns.db.settings.alert
    alert.sound = not alert.sound
    if not alert.sound then
        SoundBoost:Restore()
    end
    ns:Print(alert.sound and ns.L.MSG_SOUND_ON or ns.L.MSG_SOUND_OFF)
end, "SLASH_HELP_SOUND")
