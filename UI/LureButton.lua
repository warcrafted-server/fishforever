local ADDON, ns = ...

ns.UI = ns.UI or {}

local LureButton = {}
ns.UI.LureButton = LureButton

local BUTTON_NAME = "FishForeverLureButton"
local BINDING = "CLICK " .. BUTTON_NAME .. ":LeftButton"
local MAIN_HAND = 16
local FALLBACK_ICON = 136245
local SWIPE_ALPHA = 0.85

local L = ns.L
local Theme = ns.UI.Theme
local BobberSkins = ns.UI.BobberSkins
local palette = Theme.palette

_G["BINDING_NAME_" .. BINDING] = L.BINDING_LURE

local button, icon, timerText, countText
local appliedItemID
local pendingUpdate = false
local pendingVisibility
local pendingStyle
local cooldownStart
local glowing = false

local function isSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
end

local function pack(...)
    return { n = select("#", ...), ... }
end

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

local function formatRemaining(seconds)
    if seconds >= 60 then
        return math.ceil(seconds / 60) .. "m"
    end
    return math.ceil(seconds) .. "s"
end

local function itemName(itemID)
    if C_Item and type(C_Item.GetItemNameByID) == "function" then
        local ok, name = pcall(C_Item.GetItemNameByID, itemID)
        if ok and type(name) == "string" and name ~= "" and not isSecret(name) then
            return name
        end
    end
    return "#" .. tostring(itemID)
end

local function isPoleEquipped()
    if type(GetInventoryItemID) ~= "function" then
        return false
    end
    local ok, itemID = pcall(GetInventoryItemID, "player", MAIN_HAND)
    if not ok or itemID == nil or isSecret(itemID) then
        return false
    end
    if not (C_Item and type(C_Item.GetItemInfoInstant) == "function") then
        return false
    end
    local values = pack(pcall(C_Item.GetItemInfoInstant, itemID))
    if not values[1] or isSecret(values[7]) or isSecret(values[8]) then
        return false
    end
    local weapon = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
    local pole = (Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
    return values[7] == weapon and values[8] == pole
end

local function applyAttributes(itemID)
    if InCombatLockdown() then
        pendingUpdate = true
        return
    end
    if itemID then
        button:SetAttribute("type1", "macro")
        button:SetAttribute("macrotext1", "/use item:" .. itemID .. "\n/use 16")
    else
        button:SetAttribute("type1", nil)
    end
    appliedItemID = itemID
    pendingUpdate = false
end

local function updateAttributes(force)
    if not button then
        return
    end
    local lure = ns.modules.Lure
    local itemID = lure and lure:FindBest()
    if not force and itemID == appliedItemID then
        return
    end
    if InCombatLockdown() then
        pendingUpdate = true
        return
    end
    applyAttributes(itemID)
end

-- The reminder glow is part of the lure skin; this only starts and stops it.
local function setGlow(on)
    on = on and true or false
    if on == glowing or not button then
        return
    end
    glowing = on
    local texture, anim = button.glow, button.glowAnim
    if not texture or not anim then
        return
    end
    if on then
        texture:Show()
        anim:Play()
    else
        anim:Stop()
        texture:Hide()
    end
end

local function refresh()
    if not button then
        return
    end
    local lure = ns.modules.Lure
    local itemID, bonus, count
    if lure then
        itemID, bonus, count = lure:FindBest()
    end

    local iconID
    if itemID and C_Item and type(C_Item.GetItemIconByID) == "function" then
        local ok, value = pcall(C_Item.GetItemIconByID, itemID)
        if ok and type(value) == "number" then
            iconID = value
        end
    end
    icon:SetTexture(iconID or FALLBACK_ICON)
    icon:SetDesaturated(itemID == nil)

    if countText then
        countText:SetText(count and count > 0 and tostring(count) or "")
    end

    local pole = isPoleEquipped()
    local hasLure, remaining = false, 0
    if lure then
        hasLure, remaining = lure:GetActive()
    end

    local showTimeBar = button.lureSkin and button.lureSkin.style ~= "ring"
    local timeBar = button.timeBar
    if pole and hasLure then
        local duration = lure and lure:Duration() or 0
        local fraction = duration > 0 and remaining / duration or 0
        local color = Theme:TimerColor(fraction)
        timerText:SetText(formatRemaining(remaining))
        timerText:SetTextColor(color[1], color[2], color[3])

        if timeBar then
            if showTimeBar then
                local barColor = remaining < 60 and palette.missing or palette.sectionLabel
                timeBar:SetValue(fraction)
                if type(BobberSkins.SetBarColor) == "function" then
                    BobberSkins:SetBarColor(timeBar, barColor)
                else
                    timeBar:SetStatusBarColor(barColor[1], barColor[2], barColor[3])
                end
                timeBar:Show()
            else
                timeBar:Hide()
            end
        end
        if type(BobberSkins.SyncLureTimer) == "function" then
            BobberSkins:SyncLureTimer(button, true)
        end

        local cooldown = button.cooldown
        if cooldown and duration > 0 then
            -- Re-anchor the swipe only when the remaining time has moved, so
            -- the countdown does not stutter on every refresh.
            local start = GetTime() - (duration - remaining)
            if not cooldownStart or math.abs(start - cooldownStart) > 1 then
                cooldownStart = start
                cooldown:SetCooldown(start, duration)
            end
            if showTimeBar then
                -- The lure time bar carries the colour in bar and square styles.
                cooldown:SetSwipeColor(0, 0, 0, 0.48)
            else
                cooldown:SetSwipeColor(color[1], color[2], color[3], SWIPE_ALPHA)
            end
        end
    else
        timerText:SetText("")
        if timeBar then
            timeBar:Hide()
        end
        if type(BobberSkins.SyncLureTimer) == "function" then
            BobberSkins:SyncLureTimer(button, false)
        end
        if button.cooldown then
            button.cooldown:Clear()
        end
        cooldownStart = nil
    end

    setGlow(pole and not hasLure and itemID ~= nil)

    local want = LureButton:WantsToShow()
    if want ~= button:IsShown() then
        if ns.Log then
            ns.Log:Record(("Lure button wants %s (best=%s, onPole=%s)"):format(tostring(want), tostring(itemID), tostring(hasLure)))
        end
        LureButton:ApplyVisibility()
    end
end

local function showTooltip(self)
    if not GameTooltip then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L.ADDON_NAME, palette.title[1], palette.title[2], palette.title[3])

    local lure = ns.modules.Lure
    local itemID, bonus, count
    if lure then
        itemID, bonus, count = lure:FindBest()
    end
    if itemID then
        GameTooltip:AddLine(itemName(itemID), 1, 1, 1, true)
        GameTooltip:AddLine(L.TIP_LURE_BONUS:format(bonus), 1, 1, 1, true)
        GameTooltip:AddLine(L.TIP_LURE_COUNT:format(count), palette.textDim[1], palette.textDim[2], palette.textDim[3], true)
    else
        GameTooltip:AddLine(L.TIP_LURE_NONE, palette.textDim[1], palette.textDim[2], palette.textDim[3], true)
    end

    local list = lure and lure:List() or {}
    if itemID and #list > 1 then
        GameTooltip:AddLine(L.TIP_LURE_CYCLE, palette.textDim[1], palette.textDim[2], palette.textDim[3], true)
        for index = 1, #list do
            local entry = list[index]
            if entry.itemID ~= itemID then
                GameTooltip:AddLine(L.TIP_LURE_OTHER:format(itemName(entry.itemID), entry.count), 1, 1, 1, true)
            end
        end
    end

    local hasLure, remaining = false, 0
    if lure then
        hasLure, remaining = lure:GetActive()
    end
    if hasLure and isPoleEquipped() then
        GameTooltip:AddLine(L.TIP_LURE_LEFT:format(formatRemaining(remaining)), palette.ok[1], palette.ok[2], palette.ok[3], true)
    end

    GameTooltip:AddLine(L.TIP_LURE_APPLY, 1, 1, 1, true)
    if not boundKey() then
        GameTooltip:AddLine(L.TIP_LURE_NO_KEY, palette.orange[1], palette.orange[2], palette.orange[3], true)
    end
    GameTooltip:Show()
end

local function create()
    local bobber = _G.FishForeverBobberButton
    if not bobber or button then
        return button ~= nil
    end

    button = CreateFrame("Button", BUTTON_NAME, bobber, "SecureActionButtonTemplate")
    button:SetFrameLevel((bobber:GetFrameLevel() or 1) + 5)
    button:RegisterForClicks("AnyUp", "AnyDown")

    BobberSkins:BuildLure(button)
    icon = button.icon
    countText = button.Count
    timerText = button.timerText
    icon:SetTexture(FALLBACK_ICON)

    -- The native mouseover frame is very bright; keep it as a hint only.
    local highlight = button:GetHighlightTexture()
    if highlight then
        highlight:SetAlpha(0.35)
    end

    local cfg = ns.db and ns.db.settings and ns.db.settings.button
    BobberSkins:LayoutLure(button, bobber, cfg and cfg.style)

    if button.HotKey then
        local function updateHotKey()
            button.HotKey:SetText(keyLabel())
        end
        updateHotKey()
        ns:RegisterEvent("UPDATE_BINDINGS", updateHotKey)
    end

    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    button:HookScript("OnClick", function(_, mouseButton, down)
        if mouseButton ~= "RightButton" or down then
            return
        end
        if InCombatLockdown() then
            ns:Print(L.MSG_NOT_IN_COMBAT)
            return
        end
        local lure = ns.modules.Lure
        if not lure then
            return
        end
        local itemID = lure:Cycle()
        if itemID then
            local list = lure:List()
            if #list > 1 then
                local _, bonus = lure:FindBest()
                ns:Print(L.MSG_LURE_SELECTED:format(itemName(itemID), bonus or 0))
            end
        end
        refresh()
    end)

    updateAttributes(true)
    refresh()
    LureButton:ApplyVisibility()
    -- The bobber button shows and hides with the minimap button and fishing
    -- mode; the lure button must re-check each time it becomes visible.
    -- Something outside this file can re-show the button (the game's action
    -- button code does for some templates): hide it again and say so.
    button:HookScript("OnShow", function()
        if not LureButton:WantsToShow() then
            if ns.Log then
                ns.Log:Record("Lure button was shown by something else; hiding it again")
            end
            LureButton:ApplyVisibility()
        end
    end)
    bobber:HookScript("OnShow", function()
        refresh()
        LureButton:ApplyVisibility()
    end)
    return true
end

local function setup()
    if create() then
        return
    end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0, setup)
    end
end

local function setVisible(show)
    if not button then
        return false
    end
    if InCombatLockdown() then
        pendingVisibility = show
        return false
    end
    pendingVisibility = nil
    if ns.Log and button:IsShown() ~= (show and true or false) then
        ns.Log:Record("Lure button " .. (show and "shown" or "hidden"))
    end
    button:SetShown(show)
    return true
end

-- The button follows the option; with "hide when none" it also needs a lure
-- in the bags or on the pole, so it does not sit there empty.
function LureButton:WantsToShow()
    local settings = ns.db and ns.db.settings
    local lureSettings = settings and settings.lure
    if not (lureSettings and lureSettings.button == true) then
        return false
    end
    if lureSettings.hideWhenNone == false then
        return true
    end
    local lure = ns.modules.Lure
    if not lure then
        return true
    end
    if lure:FindBest() then
        return true
    end
    local active = lure:GetActive()
    return active == true
end

function LureButton:ApplyVisibility()
    return setVisible(self:WantsToShow())
end

-- Anchors are protected, so a style change outside combat is applied now and
-- one during combat waits for PLAYER_REGEN_ENABLED.
function LureButton:ApplyStyle(style)
    if not button then
        return false
    end
    if InCombatLockdown() then
        pendingStyle = style
        return false
    end
    pendingStyle = nil
    local bobber = _G.FishForeverBobberButton or button:GetParent()
    BobberSkins:LayoutLure(button, bobber, style)
    return true
end

function ns.LureChanged()
    updateAttributes(false)
    refresh()
end

function ns.LureExpired()
    local settings = ns.db and ns.db.settings
    local lureSettings = settings and settings.lure
    if lureSettings and lureSettings.warn == false then
        return
    end
    local lure = ns.modules.Lure
    local itemID = lure and lure:FindBest()
    if not itemID then
        ns:Print(L.MSG_LURE_NONE_LEFT)
    else
        local key = boundKey()
        if key then
            ns:Print(L.MSG_LURE_EXPIRED:format(key))
        else
            ns:Print(L.MSG_LURE_EXPIRED_CLICK)
        end
    end
    if lureSettings and lureSettings.sound == true
        and type(PlaySound) == "function" and SOUNDKIT and SOUNDKIT.RAID_WARNING ~= nil then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
end

ns:RegisterEvent("PLAYER_LOGIN", setup)

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pendingUpdate then
        updateAttributes(true)
    end
    if pendingVisibility ~= nil then
        local show = pendingVisibility
        pendingVisibility = nil
        setVisible(show)
    end
    if pendingStyle ~= nil then
        LureButton:ApplyStyle(pendingStyle)
    end
end)

ns:RegisterEvent("UNIT_INVENTORY_CHANGED", function(_, _, unit)
    if unit == "player" then
        refresh()
    end
end)
