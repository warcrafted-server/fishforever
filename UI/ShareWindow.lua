local ADDON, ns = ...

ns.UI = ns.UI or {}

local ShareWindow = {}
ns.UI.ShareWindow = ShareWindow

local L = ns.L
local Share = ns.modules.Share

local URL = "https://campfire.techmarc.es/"
local DAY = 86400
local EVERY = 5 * DAY -- at most one reminder this often...
local FIRST = 1 * DAY -- ...the first one soon after installing
local ENOUGH = 50     -- ...and only with at least this many fish to share
local DELAY = 12

local frame
local fishing = false

local function yes(name, ...)
    local call = _G[name]
    return type(call) == "function" and call(...) and true or false
end

-- Worth asking and a good moment: resting, not fighting, not fishing.
function ShareWindow:Due()
    if ns.readOnlyData or not ns.db.settings.share.notice then
        return false
    end
    local share = ns.db.share
    if share.asked == 0 then
        share.asked = time() - EVERY + FIRST
    end
    -- One reminder per login, whichever of our addons asks first.
    return not _G.CampfireAsked and time() - share.asked >= EVERY and Share:Count() >= ENOUGH
        and yes("IsResting") and not yes("InCombatLockdown") and not yes("IsInInstance")
        and not fishing and not ns.modules.FishingMode:IsActive()
end

-- The name goes after the data, on its own: the page drops it unless the player wants to be on the ranking.
local function signed(code)
    local name = UnitName and UnitName("player")
    if type(name) ~= "string" or issecretvalue and issecretvalue(name) then
        return code
    end
    return code .. "!" .. (name:gsub(".", function(c)
        return ("%02x"):format(c:byte())
    end))
end

local function build()
    frame = CreateFrame("Frame", "FishForeverShare", UIParent, "ButtonFrameTemplate")
    frame:SetSize(420, 200)
    frame:SetPoint("TOP", 0, -140)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if frame.SetTitle then
        frame:SetTitle(L.ADDON_NAME)
    end
    if _G.ButtonFrameTemplate_HidePortrait then
        _G.ButtonFrameTemplate_HidePortrait(frame)
    end
    if _G.ButtonFrameTemplate_HideButtonBar then
        _G.ButtonFrameTemplate_HideButtonBar(frame)
    end
    if frame.Inset then
        frame.Inset:Hide()
    end

    frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.text:SetPoint("TOPLEFT", 22, -40)
    frame.text:SetPoint("TOPRIGHT", -22, -40)
    frame.text:SetJustifyH("LEFT")
    frame.text:SetSpacing(3)

    local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    box:SetPoint("BOTTOMLEFT", 28, 56)
    box:SetPoint("BOTTOMRIGHT", -22, 56)
    box:SetHeight(22)
    box:SetAutoFocus(false)
    box:SetMaxLetters(0)
    box:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    box:SetScript("OnTextChanged", function(self, user)
        if user then
            self:SetText(frame.link)
            self:HighlightText()
        end
    end)
    box:SetScript("OnMouseUp", function(self)
        self:SetFocus()
        self:HighlightText()
    end)
    box:SetScript("OnKeyDown", function(_, key)
        if key == "C" and (IsControlKeyDown() or IsMetaKeyDown()) then
            ShareWindow:Copied()
        end
    end)
    frame.box = box

    local never = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    never:SetSize(24, 24)
    never:SetPoint("BOTTOMLEFT", 18, 16)
    never:SetScript("OnClick", function(self)
        ns.db.settings.share.notice = not self:GetChecked()
    end)
    local label = never:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("LEFT", never, "RIGHT", 2, 0)
    label:SetText(L.SHARE_NEVER)
    frame.never = never

    local function button(width, x, click)
        local one = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        one:SetSize(width, 24)
        one:SetPoint("BOTTOMRIGHT", x, 16)
        one:SetScript("OnClick", click)
        return one
    end
    frame.no = button(100, -18, function()
        frame:Hide()
    end)
    frame.yes = button(110, -122, function()
        ShareWindow:Link()
    end)
end

local function show(link, asking)
    if not frame then
        build()
    end
    frame.link = link
    frame.box:SetShown(link ~= nil)
    frame.yes:SetShown(asking)
    frame.yes:SetText(L.SHARE_YES)
    frame.never:SetShown(asking)
    frame.never:SetChecked(not ns.db.settings.share.notice)
    frame.no:SetText(asking and L.SHARE_LATER or L.SHARE_CLOSE)
    frame:Show()
    ShareWindow.frame = frame
end

function ShareWindow:Ask()
    ns.db.share.asked = time()
    _G.CampfireAsked = true
    show(nil, true)
    frame.text:SetText(L.SHARE_ASK:format(Share:Count()))
end

-- With nothing new, the last link copied, in case it was never pasted.
function ShareWindow:Link()
    if ns.readOnlyData or yes("InCombatLockdown") then
        ns:Print(ns.readOnlyData and L.MSG_DATA_NEWER or L.MSG_NOT_IN_COMBAT)
        return
    end
    local code, fish, batch = Share:Build()
    self.code, self.batch = code, batch
    local text = code or (ns.db.share.last ~= "" and ns.db.share.last or nil)
    show(text and URL .. "#" .. signed(text), false)
    if not text then
        frame.text:SetText(L.SHARE_EMPTY)
        return
    end
    frame.text:SetText(code and L.SHARE_COPY:format(fish) or L.SHARE_AGAIN)
    frame.box:SetText(frame.link)
    frame.box:SetCursorPosition(0)
    frame.box:SetFocus()
    frame.box:HighlightText()
end

function ShareWindow:Copied()
    if not self.batch then
        return
    end
    Share:Taken(self.code, self.batch)
    ns.db.share.asked = time()
    self.batch = nil
    local left = Share:Count()
    frame.yes:SetShown(left > 0)
    frame.yes:SetText(L.SHARE_NEXT)
    frame.text:SetText(L.SHARE_COPIED .. (left > 0 and "\n" .. L.SHARE_LEFT:format(left) or ""))
end

function ShareWindow:Try()
    if self:Due() then
        self:Ask()
    end
end

local function later()
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(DELAY, function()
            ShareWindow:Try()
        end)
    end
end

ns:RegisterEvent("PLAYER_ENTERING_WORLD", later)
ns:RegisterEvent("PLAYER_UPDATE_RESTING", later)
ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
    if frame then
        frame:Hide()
    end
end)
ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, _, unit, _, spellID)
    if unit == "player" then
        fishing = ns.IsFishingSpell(spellID)
    end
end)
ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, _, unit)
    if unit == "player" then
        fishing = false
    end
end)

ns:RegisterSlashCommand("share", function()
    ShareWindow:Link()
end, "SLASH_HELP_SHARE")
