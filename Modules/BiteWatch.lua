local ADDON, ns = ...

-- The client fires no event when a fish bites, but the bobber has a single
-- sound, the splash of the bite, and sound handles are consecutive numbers.
-- A silent sound of our own tells the current number; the numbers skipped
-- since the last one are the game's sounds, and their volume tells the splash
-- apart. It works however low the player's volume is, as long as it is not zero.

local BiteWatch = ns:NewModule("BiteWatch")

local SPLASH_KIT = 3355
local STEP = 0.1
-- The splash plays at 0.74 to 0.85 of master x effects volume (measured in
-- game: 0.76 to 0.84); casting the line is 0.48 and ambient noises 0.25.
local QUIETEST, LOUDEST = 0.72, 0.87
local EARLIEST = 3 -- no fish bites in the first seconds
local WINDOW = 5   -- after this the hook is empty again
local MAX_SKIPPED = 40

local watcher = CreateFrame("Frame")
watcher:Hide()

local startedAt, lastHandle, bitAt
local waited = 0

local function volumeOf(name)
    return tonumber(C_CVar.GetCVar(name)) or 0
end

local function isSplash(handle)
    local volume = C_Sound.GetSoundScaledVolume(handle)
    local full = volumeOf("Sound_MasterVolume") * volumeOf("Sound_SFXVolume")
    if type(volume) ~= "number" or full <= 0 then
        return false
    end
    local share = volume / full
    return share >= QUIETEST and share <= LOUDEST
end

local function look()
    local _, handle = C_Sound.PlaySound(SPLASH_KIT, nil, false, false, nil, 0)
    if type(handle) ~= "number" then
        return
    end
    StopSound(handle)
    local previous = lastHandle
    lastHandle = handle
    if not previous or handle - previous > MAX_SKIPPED or GetTime() - startedAt < EARLIEST then
        return
    end
    for skipped = previous + 1, handle - 1 do
        if isSplash(skipped) then
            bitAt = GetTime()
            -- Blinks the taskbar button when the game is not the active window.
            if type(FlashClientIcon) == "function" then
                FlashClientIcon()
            end
            return
        end
    end
end

watcher:SetScript("OnUpdate", function(self, elapsed)
    waited = waited + elapsed
    if waited < STEP then
        return
    end
    waited = 0
    if not pcall(look) then
        self:Hide()
    end
end)

function BiteWatch:Start()
    local alert = ns.db and ns.db.settings.alert
    startedAt, lastHandle, bitAt, waited = GetTime(), nil, nil, 0
    watcher:SetShown(alert and alert.bite and C_Sound and C_Sound.PlaySound and C_Sound.GetSoundScaledVolume and true or false)
end

function BiteWatch:Stop()
    bitAt = nil
    watcher:Hide()
end

function BiteWatch:IsBiting()
    return bitAt ~= nil and GetTime() - bitAt < WINDOW
end

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, _, unit, _, spellID)
    if unit == "player" and ns.IsFishingSpell(spellID) then
        BiteWatch:Start()
    end
end)

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, _, unit, _, spellID)
    if unit == "player" and ns.IsFishingSpell(spellID) then
        BiteWatch:Stop()
    end
end)
