local ADDON, ns = ...

-- One press = one action. The button is a SecureActionButton that casts
-- Fishing; while the bobber is out, the key bound to it is temporarily
-- overridden with the game's own INTERACTTARGET binding (the bobber is the
-- soft-interact target), so the next press loots. Nothing ever happens
-- without a player press.

local BUTTON_NAME = "FishForeverBobberButton"
local BINDING = "CLICK " .. BUTTON_NAME .. ":LeftButton"
local FISHING_SPELL = 7620
local RESULT_TIME = 2

local L = ns.L
local Theme = ns.UI.Theme
local BobberSkins = ns.UI.BobberSkins
local palette = Theme.palette

local BobberButton = ns:NewModule("BobberButton")

_G["BINDING_HEADER_FISHFOREVER"] = L.ADDON_NAME
_G["BINDING_NAME_" .. BINDING] = L.BINDING_CAST_LOOT

local button
local channel -- { startTime, endTime } in seconds while fishing
local bobberOut = false
local resultUntil = 0
local resultPhase, resultText, resultColor
local pendingShown
local pendingStyle

local STYLE_NAMES = {
    ring = "STYLE_RING",
    bar = "STYLE_BAR",
    square = "STYLE_SQUARE",
}

local STYLE_ALIASES = {
    ring = "ring",
    bar = "bar",
    square = "square",
    anillo = "ring",
    barra = "bar",
    cuadrado = "square",
}

local function styleName(style)
    local key = STYLE_NAMES[style]
    return key and L[key] or style
end

local function applyStyleNow(style)
    if button then
        BobberSkins:Apply(button, style)
    end
    local lure = ns.UI and ns.UI.LureButton
    if lure and type(lure.ApplyStyle) == "function" then
        lure:ApplyStyle(style)
    end
end

local function fishingSpell()
    if C_Spell and C_Spell.GetSpellName then
        local name = C_Spell.GetSpellName(FISHING_SPELL)
        if type(name) == "string" then
            return name
        end
    end
    return FISHING_SPELL
end

local function setCastAction()
    button:SetAttribute("type1", "spell")
    button:SetAttribute("spell1", fishingSpell())
end

-- Short label of the first key bound to the button, or nil when unbound.
local function boundKey()
    local key = GetBindingKey(BINDING)
    if not key then
        return nil
    end
    if type(GetBindingText) == "function" then
        local ok, text = pcall(GetBindingText, key)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return key
end

local function keyLabel()
    local key = GetBindingKey(BINDING)
    if not key then
        return ""
    end
    if type(GetBindingText) == "function" then
        local ok, text = pcall(GetBindingText, key, true)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return key
end

local function lootHint()
    local key = boundKey()
    return key and L.STATUS_LOOT_KEY:format(key) or L.STATUS_LOOT_MOUSE
end

-- Override bindings are protected: only touched out of combat.
-- The key that cast is still held when its binding is swapped to
-- INTERACTTARGET (and back after looting), so the button never sees the key
-- release and stays drawn as pushed. Reset the pressed look on every swap.
local function releasePressed()
    if button and not InCombatLockdown() then
        button:SetButtonState("NORMAL")
    end
end

local function armLoot()
    if InCombatLockdown() or bobberOut then
        return
    end
    for _, key in ipairs({ GetBindingKey(BINDING) }) do
        SetOverrideBinding(button, true, key, "INTERACTTARGET")
    end
    -- A mouse click on the button must not recast and lose the bobber. This
    -- client has no /interact, so only a key (or a click on the bobber) loots.
    button:SetAttribute("type1", nil)
    bobberOut = true
    releasePressed()
end

local function disarmLoot()
    if InCombatLockdown() then
        return
    end
    ClearOverrideBindings(button)
    setCastAction()
    bobberOut = false
    releasePressed()
end

local function showResult(phase, text, color)
    resultUntil = GetTime() + RESULT_TIME
    resultPhase, resultText, resultColor = phase, text, color
end

local function refresh()
    local now = GetTime()
    local state
    if channel then
        local total = channel.endTime - channel.startTime
        local remaining = total > 0 and math.max(0, (channel.endTime - now) / total) or 0
        state = {
            phase = "fishing",
            fraction = remaining,
            seconds = math.max(0, channel.endTime - now),
            color = Theme:TimerColor(remaining),
            hint = lootHint(),
        }
        if ns.modules.BiteWatch:IsBiting() then
            state.phase = "bite"
            state.color = palette.bite
            state.hint = L.STATUS_BITE
        end
    elseif resultPhase and now < resultUntil then
        state = { phase = resultPhase, hint = resultText, color = resultColor }
    else
        resultPhase = nil
        state = { phase = "idle" }
    end
    BobberSkins:Update(button, state)
end

local function savePosition()
    local point, _, _, x, y = button:GetPoint()
    local cfg = ns.db.settings.button
    cfg.point, cfg.x, cfg.y = point, x, y
end

local function showTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L.ADDON_NAME, palette.title[1], palette.title[2], palette.title[3])
    GameTooltip:AddLine(L.TIP_CAST, 1, 1, 1, true)
    GameTooltip:AddLine(L.TIP_LOOT, 1, 1, 1, true)
    GameTooltip:AddLine(L.TIP_MODE, 1, 1, 1, true)
    GameTooltip:AddLine(L.TIP_MOVE, palette.textDim[1], palette.textDim[2], palette.textDim[3], true)
    if not boundKey() then
        GameTooltip:AddLine(L.TIP_NO_KEY, palette.orange[1], palette.orange[2], palette.orange[3], true)
    end
    GameTooltip:Show()
end

local function create()
    local cfg = ns.db.settings.button

    button = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
    button:SetScale(1.15 * (cfg.scale or 1))
    button:SetPoint(cfg.point or "CENTER", UIParent, cfg.point or "CENTER", cfg.x or 0, cfg.y or -150)
    button:SetFrameStrata("MEDIUM")
    button:SetClampedToScreen(true)
    button:SetMovable(true)
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:RegisterForDrag("LeftButton")
    -- Left button only: a generic "type" would also cast on right click,
    -- which is reserved for toggling fishing mode.
    setCastAction()

    button:HookScript("OnClick", function(_, mouse, down)
        if mouse == "RightButton" and not down then
            ns.modules.FishingMode:Toggle()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        if not cfg.locked and IsShiftKeyDown() and not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    button:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
    end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    button:SetScript("OnUpdate", refresh)

    -- The skin hooks OnEnter/OnLeave for its mouseover highlight, so the
    -- tooltip scripts above must exist before building it.
    BobberSkins:Build(button)
    BobberSkins:Apply(button, cfg.style)

    local function updateHotKey()
        button.HotKey:SetText(keyLabel())
    end
    updateHotKey()
    ns:RegisterEvent("UPDATE_BINDINGS", updateHotKey)

    button:SetShown(cfg.shown)
    BobberButton:ApplyLook()
end

function BobberButton:SetShown(shown)
    if InCombatLockdown() then
        ns:Print(L.MSG_NOT_IN_COMBAT)
        return
    end
    ns.db.settings.button.shown = shown
    button:SetShown(shown)
end

function BobberButton:ApplyScale()
    if not button then
        return false
    end
    if InCombatLockdown() then
        ns:Print(L.MSG_NOT_IN_COMBAT)
        return false
    end
    local cfg = ns.db and ns.db.settings and ns.db.settings.button
    local scale = cfg and cfg.scale or 1
    button:SetScale(1.15 * (scale or 1))
    return true
end

function BobberButton:ApplyStyle(style)
    if type(style) ~= "string" or not STYLE_NAMES[style] then
        style = "ring"
    end
    local cfg = ns.db and ns.db.settings and ns.db.settings.button
    if cfg then
        cfg.style = style
    end
    if InCombatLockdown() then
        pendingStyle = style
        ns:Print(L.MSG_NOT_IN_COMBAT_STYLE)
        return false
    end
    pendingStyle = nil
    applyStyleNow(style)
    return true
end

function BobberButton:ApplyLook()
    local cfg = ns.db and ns.db.settings and ns.db.settings.button
    if button and button.status then
        if cfg and cfg.statusText == false then
            button.status:Hide()
        else
            button.status:Show()
        end
    end
    if button and button.HotKey then
        if cfg and cfg.hotkey == false then
            button.HotKey:Hide()
        else
            button.HotKey:Show()
        end
    end
end

local function applyShown(shown)
    if not button then
        return
    end
    if InCombatLockdown() then
        pendingShown = shown
        return
    end
    pendingShown = nil
    button:SetShown(shown)
    -- Keep the saved state in sync so a reload shows what the player saw.
    if not ns.readOnlyData and ns.db then
        ns.db.settings.button.shown = shown
    end
end

-- Called by FishingMode; nudges players who have not bound the key yet.
function ns.FishingModeChanged(active)
    local cfg = ns.db and ns.db.settings and ns.db.settings.button
    if cfg and cfg.showInFishingMode == true then
        applyShown(active and true or false)
    end
    if active and not boundKey() then
        ns:Print(L.TIP_NO_KEY)
    end
    if ns.modules.Advisor then
        pcall(ns.modules.Advisor.OnFishingMode, ns.modules.Advisor, active)
    end
end

ns:RegisterEvent("PLAYER_LOGIN", function()
    create()
end)

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, _, unit, _, spellID)
    if unit ~= "player" or not ns.IsFishingSpell(spellID) then
        return
    end
    local _, _, _, startMS, endMS = UnitChannelInfo("player")
    if type(startMS) == "number" and type(endMS) == "number" then
        channel = { startTime = startMS / 1000, endTime = endMS / 1000 }
        if button and button.cooldown then
            button.cooldown:SetCooldown(channel.startTime, channel.endTime - channel.startTime)
        end
    else
        channel = { startTime = GetTime(), endTime = GetTime() + 30 }
    end
    armLoot()
end)

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, _, unit, _, spellID)
    if unit ~= "player" or not ns.IsFishingSpell(spellID) then
        return
    end
    channel = nil
    if button and button.cooldown then
        button.cooldown:Clear()
    end
    disarmLoot()
end)

-- Last chance to clear protected bindings before the combat lockdown starts.
ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
    if bobberOut then
        ClearOverrideBindings(button)
        setCastAction()
        bobberOut = false
    end
end)

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pendingShown ~= nil then
        local shown = pendingShown
        pendingShown = nil
        applyShown(shown)
    end
    if pendingStyle then
        local style = pendingStyle
        pendingStyle = nil
        applyStyleNow(style)
    end
end)

ns:RegisterEvent("LOOT_OPENED", function()
    if type(IsFishingLoot) == "function" and IsFishingLoot() then
        showResult("caught", L.STATUS_CAUGHT, palette.ok)
    end
end)

ns:RegisterEvent("UI_INFO_MESSAGE", function(_, _, _, message)
    if ERR_FISH_ESCAPED and message == ERR_FISH_ESCAPED then
        showResult("escaped", L.STATUS_ESCAPED, palette.missing)
    end
end)

ns:RegisterSlashCommand("button", function()
    BobberButton:SetShown(not ns.db.settings.button.shown)
end, "SLASH_HELP_BUTTON")

ns:RegisterSlashCommand("lock", function()
    local cfg = ns.db.settings.button
    cfg.locked = not cfg.locked
    ns:Print(cfg.locked and L.MSG_LOCKED or L.MSG_UNLOCKED)
end, "SLASH_HELP_LOCK")

ns:RegisterSlashCommand("style", function(argument)
    local style = STYLE_ALIASES[strlower(strtrim(argument or ""))]
    if not style then
        local cfg = ns.db and ns.db.settings and ns.db.settings.button
        ns:Print(L.MSG_STYLE_CURRENT:format(styleName(cfg and cfg.style or "ring")))
        return
    end
    BobberButton:ApplyStyle(style)
    if not InCombatLockdown() then
        ns:Print(L.MSG_STYLE_SET:format(styleName(style)))
    end
end, "SLASH_HELP_STYLE")
