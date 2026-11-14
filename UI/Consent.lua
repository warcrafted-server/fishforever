local ADDON, ns = ...

ns.UI = ns.UI or {}

local Consent = {}
ns.UI.Consent = Consent

local FRAME_NAME = "FishForeverConsent"
local WIDTH = 460
local PADDING = 18
local TITLE_GAP = 8
local CHECK_GAP = 14
local CHECK_ROW = 20
local BODY_GAP = 14
local BUTTON_WIDTH = 90
local BUTTON_HEIGHT = 22

local Theme = ns.UI.Theme
local palette = Theme.palette
local L = ns.L

local frame, title, body, shareCheck, okButton, top
local NATIVE_TOP = 62
local ICON = 136245
local pending = false

local function inCombat()
    if type(InCombatLockdown) ~= "function" then
        return false
    end
    local ok, combat = pcall(InCombatLockdown)
    return ok and combat == true
end

local function shouldShowNotice()
    if ns.readOnlyData then
        return false
    end
    local consent = type(ns.db) == "table" and ns.db.consent or nil
    if type(consent) ~= "table" then
        return false
    end
    return (consent.noticeSeen or 0) < (ns.NOTICE_VERSION or 0)
end

local function markSeen()
    if ns.readOnlyData or type(ns.db) ~= "table" or type(ns.db.consent) ~= "table" then
        return
    end
    ns.db.consent.noticeSeen = ns.NOTICE_VERSION
end

local function createCheckbox(parent, text, key, top, gap)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(CHECK_ROW, CHECK_ROW)
    check:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -(gap or CHECK_GAP))
    check:SetScript("OnClick", function(self)
        if ns.readOnlyData or type(ns.db) ~= "table" or type(ns.db.consent) ~= "table" then
            return
        end
        ns.db.consent[key] = self:GetChecked() and true or false
    end)

    local label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", check, "RIGHT", 6, 0)
    label:SetWidth(WIDTH - PADDING * 2 - CHECK_ROW - 6)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    label:SetText(text)
    check.label = label
    return check
end

local function layout()
    local titleHeight, TITLE_GAP = top - PADDING, 0
    local bodyHeight = math.ceil(body:GetStringHeight() or 0)
    if bodyHeight < 40 then
        bodyHeight = 80
    end
    local checkHeight = CHECK_ROW
    if shareCheck.label and type(shareCheck.label.GetStringHeight) == "function" then
        local ok, value = pcall(shareCheck.label.GetStringHeight, shareCheck.label)
        if ok and type(value) == "number" and value > checkHeight then
            checkHeight = math.ceil(value)
        end
    end
    shareCheck:SetHeight(checkHeight)
    frame:SetHeight(PADDING + titleHeight + TITLE_GAP + bodyHeight + CHECK_GAP
        + checkHeight + BODY_GAP + BUTTON_HEIGHT + PADDING)
end

local function syncCheckbox()
    local consent = type(ns.db) == "table" and ns.db.consent or nil
    shareCheck:SetChecked(type(consent) == "table" and consent.shareCommunity == true)
end

local function show()
    syncCheckbox()
    layout()
    frame:Show()
    frame:Raise()
end

local function createFrame()
    local ok, created = pcall(CreateFrame, "Frame", FRAME_NAME, UIParent, "PortraitFrameTemplate")
    frame = ok and created or CreateFrame("Frame", FRAME_NAME, UIParent, "BackdropTemplate")
    local native = ok and created ~= nil
    top = native and NATIVE_TOP or 34
    frame:SetSize(WIDTH, 260)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    if native then
        if type(frame.SetPortraitToAsset) == "function" then
            pcall(frame.SetPortraitToAsset, frame, ICON)
        elseif type(frame.SetPortraitTextureRaw) == "function" then
            pcall(frame.SetPortraitTextureRaw, frame, ICON)
        end
        if type(frame.SetTitle) == "function" then
            pcall(frame.SetTitle, frame, L.CONSENT_TITLE)
        elseif frame.TitleText then
            frame.TitleText:SetText(L.CONSENT_TITLE)
        end
        local drag = frame.TitleContainer or frame
        drag:EnableMouse(true)
        drag:RegisterForDrag("LeftButton")
        drag:SetScript("OnDragStart", function()
            if not inCombat() then
                frame:StartMoving()
            end
        end)
        drag:SetScript("OnDragStop", function()
            frame:StopMovingOrSizing()
        end)
    else
        frame:SetBackdrop(Theme.backdrop)
        frame:SetBackdropColor(palette.windowBg[1], palette.windowBg[2], palette.windowBg[3], 1)
        frame:SetBackdropBorderColor(palette.windowBorder[1], palette.windowBorder[2], palette.windowBorder[3], 1)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", function(self)
            if not inCombat() then
                self:StartMoving()
            end
        end)
        frame:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
        end)
    end
    frame:Hide()
    frame:SetScript("OnHide", function()
        markSeen()
    end)

    title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", PADDING, -top)
    title:SetText("")
    title:Hide()

    body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -top)
    body:SetWidth(WIDTH - PADDING * 2)
    body:SetJustifyH("LEFT")
    body:SetSpacing(3)
    body:SetText(L.CONSENT_TEXT)

    shareCheck = createCheckbox(frame, L.CONSENT_SHARE, "shareCommunity", body, CHECK_GAP)

    okButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    okButton:SetSize(110, 24)
    okButton:SetText(L.CONSENT_OK)
    okButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PADDING, PADDING)
    okButton:SetScript("OnClick", function()
        markSeen()
        frame:Hide()
    end)

    if type(UISpecialFrames) == "table" then
        UISpecialFrames[#UISpecialFrames + 1] = FRAME_NAME
    end
end

local function ensureFrame()
    if not frame then
        createFrame()
    end
    return frame
end

function Consent:Show()
    if inCombat() then
        return false
    end
    ensureFrame()
    show()
    return true
end

ns:RegisterEvent("PLAYER_LOGIN", function()
    if not shouldShowNotice() then
        return
    end
    local function showNotice()
        if not shouldShowNotice() then
            return
        end
        if inCombat() then
            pending = true
            return
        end
        ensureFrame()
        show()
    end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(3, showNotice)
    else
        showNotice()
    end
end)

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if not pending then
        return
    end
    pending = false
    if shouldShowNotice() then
        ensureFrame()
        show()
    end
end)

ns:RegisterSlashCommand("privacy", function()
    if not Consent:Show() then
        ns:Print(L.MSG_NOT_IN_COMBAT)
    end
end, "SLASH_HELP_PRIVACY")
