local ADDON, ns = ...

ns.UI = ns.UI or {}

local ExportWindow = {}
ns.UI.ExportWindow = ExportWindow

local FRAME_NAME = "FishForeverExport"
local WIDTH = 520
local HEIGHT = 420
local PADDING = 12
local HELP_GAP = 8
local HELP_HEIGHT = 34
local URL_HEIGHT = 20
local URL_HELP_GAP = 4
local URL_HELP_HEIGHT = 16
local SCROLL_GAP = 8
local SCROLLBAR_PAD = 26
local MIN_EDIT_HEIGHT = 200
local LINE_HEIGHT = 16
local BUTTON_WIDTH = 130
local BUTTON_HEIGHT = 22
local BUTTON_GAP = 8
local ICON = 136245
local NATIVE_TOP = 62

local Theme = ns.UI.Theme
local palette = Theme.palette
local L = ns.L

local frame, content, help, urlBox, urlHelp, scroll, editBox
local sentButton, laterButton, neverButton
local submitMode = false

local function tryFrame(template)
    local ok, created = pcall(CreateFrame, "Frame", FRAME_NAME, UIParent, template)
    if ok and created then
        return created
    end
    return nil
end

local function createText(parent, objectName, fallbackKey, color)
    local text = parent:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(text, objectName, fallbackKey)
    if color then
        text:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    end
    return text
end

local function buildExport()
    local export = ns.modules and ns.modules.Export
    if export and type(export.Build) == "function" then
        local ok, text, counts = pcall(export.Build, export)
        if ok and type(text) == "string" then
            counts = type(counts) == "table" and counts or {}
            return text, {
                pools = type(counts.pools) == "number" and counts.pools or 0,
                zones = type(counts.zones) == "number" and counts.zones or 0,
                items = type(counts.items) == "number" and counts.items or 0,
            }
        end
    end
    return "", { pools = 0, zones = 0, items = 0 }
end

local function currentTime()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and type(value) == "number" then
            return value
        end
    end
    return 0
end

local function createButton(parent, text, primary)
    local ok, button = pcall(CreateFrame, "Button", nil, parent, "BackdropTemplate")
    if not ok or not button then
        button = CreateFrame("Button", nil, parent)
    end
    button:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)

    if button.SetBackdrop then
        button:SetBackdrop(Theme.backdrop)
        local background = primary and palette.primaryBg or palette.panelBg
        local border = primary and palette.primaryBorder or palette.panelBorder
        if button.SetBackdropColor then
            button:SetBackdropColor(background[1], background[2], background[3], 1)
        end
        if button.SetBackdropBorderColor then
            button:SetBackdropBorderColor(border[1], border[2], border[3], 1)
        end
        if button.SetBackdropColor then
            button:SetScript("OnEnter", function(self)
                self:SetBackdropColor(palette.highlightBg[1], palette.highlightBg[2], palette.highlightBg[3], 1)
            end)
            button:SetScript("OnLeave", function(self)
                self:SetBackdropColor(background[1], background[2], background[3], 1)
            end)
        end
    end

    local label = button:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(label, "GameFontNormalSmall", "small")
    label:SetPoint("CENTER")
    label:SetTextColor(palette.text[1], palette.text[2], palette.text[3], 1)
    label:SetText(text)
    return button
end

local function measure(fontString, fallback)
    if fontString and type(fontString.GetStringHeight) == "function" then
        local ok, value = pcall(fontString.GetStringHeight, fontString)
        if ok and type(value) == "number" and value > 0 then
            return value
        end
    end
    return fallback
end

local function layoutContent()
    if not (help and urlBox and urlHelp and scroll and content) then
        return
    end
    local helpHeight = measure(help, HELP_HEIGHT)
    local urlHelpHeight = measure(urlHelp, URL_HELP_HEIGHT)

    urlBox:ClearAllPoints()
    urlBox:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(helpHeight + HELP_GAP))
    urlBox:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(helpHeight + HELP_GAP))

    urlHelp:ClearAllPoints()
    urlHelp:SetPoint("TOPLEFT", urlBox, "BOTTOMLEFT", 0, -URL_HELP_GAP)
    urlHelp:SetPoint("TOPRIGHT", urlBox, "BOTTOMRIGHT", 0, -URL_HELP_GAP)

    local scrollTop = helpHeight + HELP_GAP + URL_HEIGHT + URL_HELP_GAP + urlHelpHeight + SCROLL_GAP
    local scrollBottom = submitMode and (BUTTON_HEIGHT + BUTTON_GAP) or 0
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -scrollTop)
    scroll:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -SCROLLBAR_PAD, scrollBottom)
    if type(scroll.UpdateScrollChildRect) == "function" then
        pcall(scroll.UpdateScrollChildRect, scroll)
    end
end

local function setDisplayText(text)
    if not editBox then
        return
    end
    editBox.exportText = text
    editBox.updating = true
    editBox:SetText(text)
    editBox.updating = false

    local lines = 1
    for _ in text:gmatch("\n") do
        lines = lines + 1
    end
    local visualLines = lines + math.ceil(#text / 80)
    editBox:SetHeight(math.max(MIN_EDIT_HEIGHT, visualLines * LINE_HEIGHT + 20))
    if scroll and type(scroll.UpdateScrollChildRect) == "function" then
        pcall(scroll.UpdateScrollChildRect, scroll)
    end
    if scroll and type(scroll.SetVerticalScroll) == "function" then
        pcall(scroll.SetVerticalScroll, scroll, 0)
    end
end

local function createFrame()
    local native = true
    frame = tryFrame("PortraitFrameTemplate")
    if not frame then
        frame = tryFrame("ButtonFrameTemplate")
    end
    if not frame then
        native = false
        frame = tryFrame("BackdropTemplate") or CreateFrame("Frame", FRAME_NAME, UIParent)
    end

    frame.fishForeverTop = native and NATIVE_TOP or 34
    frame:SetFrameStrata("DIALOG")
    frame:SetWidth(WIDTH)
    frame:SetHeight(HEIGHT)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    if frame.EnableMouse then
        frame:EnableMouse(true)
    end
    frame:ClearAllPoints()
    frame:SetPoint("CENTER")

    if not native and frame.SetBackdrop then
        frame:SetBackdrop(Theme.backdrop)
        if frame.SetBackdropColor then
            frame:SetBackdropColor(palette.windowBg[1], palette.windowBg[2], palette.windowBg[3], 1)
        end
        if frame.SetBackdropBorderColor then
            frame:SetBackdropBorderColor(palette.windowBorder[1], palette.windowBorder[2], palette.windowBorder[3], 1)
        end
    end

    local hasTitle = false
    if type(frame.SetTitle) == "function" then
        local ok = pcall(frame.SetTitle, frame, L.EXPORT_TITLE)
        hasTitle = hasTitle or ok
    end
    if frame.TitleText and type(frame.TitleText.SetText) == "function" then
        local ok = pcall(frame.TitleText.SetText, frame.TitleText, L.EXPORT_TITLE)
        hasTitle = hasTitle or ok
    end
    if not hasTitle then
        local title = createText(frame, "GameFontNormalLarge", "title", palette.title)
        title:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -8)
        title:SetText(L.EXPORT_TITLE)
    end

    local hasPortrait = false
    if type(frame.SetPortraitToAsset) == "function" then
        local ok = pcall(frame.SetPortraitToAsset, frame, ICON)
        hasPortrait = hasPortrait or ok
    end
    if type(frame.SetPortraitTextureRaw) == "function" then
        local ok = pcall(frame.SetPortraitTextureRaw, frame, ICON)
        hasPortrait = hasPortrait or ok
    end
    if frame.PortraitContainer and type(frame.PortraitContainer.SetTexture) == "function" then
        local ok = pcall(frame.PortraitContainer.SetTexture, frame.PortraitContainer, ICON)
        hasPortrait = hasPortrait or ok
    end
    if not hasPortrait then
        local portrait = frame:CreateTexture(nil, "ARTWORK")
        portrait:SetSize(32, 32)
        portrait:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -6)
        portrait:SetTexture(ICON)
    end

    local close = frame.CloseButton
    if not close then
        local ok, created = pcall(CreateFrame, "Button", nil, frame, "UIPanelCloseButton")
        if ok then
            close = created
        end
    end
    if close then
        if close ~= frame.CloseButton then
            close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
        end
        close:SetScript("OnClick", function()
            ExportWindow:Hide()
        end)
    end

    if type(ButtonFrameTemplate_HideButtonBar) == "function" then
        pcall(ButtonFrameTemplate_HideButtonBar, frame)
    end
    if frame.ButtonBar and frame.ButtonBar.Hide then
        frame.ButtonBar:Hide()
    end

    local drag = frame.TitleContainer or frame
    if drag then
        if drag.EnableMouse then
            drag:EnableMouse(true)
        end
        if drag.RegisterForDrag then
            drag:RegisterForDrag("LeftButton")
        end
        drag:SetScript("OnDragStart", function()
            frame:StartMoving()
        end)
        drag:SetScript("OnDragStop", function()
            frame:StopMovingOrSizing()
        end)
    end

    content = frame.Inset
    if content and (type(content.CreateFontString) ~= "function" or type(content.CreateTexture) ~= "function") then
        content = nil
    end
    if not content then
        content = CreateFrame("Frame", nil, frame)
        content:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -frame.fishForeverTop)
        content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PADDING, PADDING)
    end

    help = content:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(help, "GameFontHighlightSmall", "small")
    help:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    help:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, 0)
    if type(help.SetJustifyH) == "function" then
        help:SetJustifyH("LEFT")
    end
    if type(help.SetWordWrap) == "function" then
        help:SetWordWrap(true)
    end
    help:SetTextColor(palette.textDim[1], palette.textDim[2], palette.textDim[3], 1)
    help:SetText("")

    urlBox = CreateFrame("EditBox", nil, content)
    urlBox:SetMultiLine(false)
    urlBox:SetAutoFocus(false)
    urlBox:SetMaxLetters(0)
    urlBox:SetHeight(URL_HEIGHT)
    urlBox:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(HELP_HEIGHT + HELP_GAP))
    urlBox:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(HELP_HEIGHT + HELP_GAP))
    if type(urlBox.SetTextInsets) == "function" then
        pcall(urlBox.SetTextInsets, urlBox, 4, 4, 2, 2)
    end
    if type(urlBox.SetJustifyH) == "function" then
        urlBox:SetJustifyH("LEFT")
    end
    urlBox:SetTextColor(palette.text[1], palette.text[2], palette.text[3], 1)
    Theme:SetFont(urlBox, "GameFontHighlightSmall", "small")
    if urlBox.EnableMouse then
        urlBox:EnableMouse(true)
    end

    local urlText = type(ns.COMMUNITY_URL) == "string" and ns.COMMUNITY_URL or ""
    urlBox.urlText = urlText
    urlBox.updating = true
    urlBox:SetText(urlText)
    urlBox.updating = false
    urlBox:SetScript("OnTextChanged", function(self)
        if self.updating then
            return
        end
        self.updating = true
        self:SetText(self.urlText or "")
        self.updating = false
    end)
    urlBox:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    urlBox:SetScript("OnEscapePressed", function()
        ExportWindow:Hide()
    end)

    urlHelp = content:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(urlHelp, "GameFontHighlightSmall", "small")
    urlHelp:SetPoint("TOPLEFT", urlBox, "BOTTOMLEFT", 0, -URL_HELP_GAP)
    urlHelp:SetPoint("TOPRIGHT", urlBox, "BOTTOMRIGHT", 0, -URL_HELP_GAP)
    if type(urlHelp.SetJustifyH) == "function" then
        urlHelp:SetJustifyH("LEFT")
    end
    if type(urlHelp.SetWordWrap) == "function" then
        urlHelp:SetWordWrap(true)
    end
    urlHelp:SetTextColor(palette.textDim[1], palette.textDim[2], palette.textDim[3], 1)
    urlHelp:SetText(L.EXPORT_URL_HELP)

    local okScroll, createdScroll = pcall(CreateFrame, "ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
    scroll = (okScroll and createdScroll) or CreateFrame("ScrollFrame", nil, content)
    scroll:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(HELP_HEIGHT + HELP_GAP + URL_HEIGHT + URL_HELP_GAP + URL_HELP_HEIGHT + SCROLL_GAP))
    scroll:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -SCROLLBAR_PAD, 0)

    editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetMaxLetters(0)
    editBox:SetWidth(WIDTH - PADDING * 2 - SCROLLBAR_PAD - 4)
    editBox:SetHeight(MIN_EDIT_HEIGHT)
    if type(editBox.SetTextInsets) == "function" then
        pcall(editBox.SetTextInsets, editBox, 4, 4, 4, 4)
    end
    if type(editBox.SetJustifyH) == "function" then
        editBox:SetJustifyH("LEFT")
    end
    if type(editBox.SetJustifyV) == "function" then
        editBox:SetJustifyV("TOP")
    end
    editBox:SetTextColor(palette.text[1], palette.text[2], palette.text[3], 1)

    local fontObject = _G.ChatFontNormal or _G.GameFontHighlight
    if fontObject and type(editBox.SetFontObject) == "function" then
        pcall(editBox.SetFontObject, editBox, fontObject)
    else
        Theme:SetFont(editBox, nil, "body")
    end
    if editBox.EnableMouse then
        editBox:EnableMouse(true)
    end

    scroll:SetScrollChild(editBox)
    scroll:SetScript("OnSizeChanged", function(self, width)
        if type(width) ~= "number" then
            width = self:GetWidth()
        end
        if type(width) == "number" and width > 0 then
            editBox:SetWidth(math.max(100, width - 4))
        end
    end)

    editBox:SetScript("OnEscapePressed", function()
        ExportWindow:Hide()
    end)
    editBox:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    editBox:SetScript("OnTextChanged", function(self)
        if self.updating then
            return
        end
        self.updating = true
        self:SetText(self.exportText or "")
        self.updating = false
    end)

    sentButton = createButton(content, L.EXPORT_SENT, true)
    sentButton:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", 0, 0)
    sentButton:SetScript("OnClick", function()
        local community = ns.modules and ns.modules.Community
        if community and type(community.MarkSent) == "function" then
            pcall(community.MarkSent, community)
        end
        ExportWindow:Hide()
    end)
    sentButton:Hide()

    laterButton = createButton(content, L.EXPORT_LATER, false)
    laterButton:SetPoint("LEFT", sentButton, "RIGHT", BUTTON_GAP, 0)
    laterButton:SetScript("OnClick", function()
        if not ns.readOnlyData then
            local db = ns.db
            local consent = db and db.consent
            local community = type(consent) == "table" and consent.community or nil
            if type(community) == "table" then
                community.lastPrompt = currentTime()
            end
        end
        ExportWindow:Hide()
    end)
    laterButton:Hide()

    neverButton = createButton(content, L.EXPORT_NEVER, false)
    neverButton:SetPoint("LEFT", laterButton, "RIGHT", BUTTON_GAP, 0)
    neverButton:SetScript("OnClick", function()
        if not ns.readOnlyData then
            local db = ns.db
            local consent = db and db.consent
            local community = type(consent) == "table" and consent.community or nil
            if type(community) == "table" then
                community.neverAsk = true
            end
        end
        ExportWindow:Hide()
    end)
    neverButton:Hide()

    frame:SetScript("OnHide", function()
        if editBox and type(editBox.ClearFocus) == "function" then
            pcall(editBox.ClearFocus, editBox)
        end
        if urlBox and type(urlBox.ClearFocus) == "function" then
            pcall(urlBox.ClearFocus, urlBox)
        end
    end)

    frame:Hide()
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

local function setShown(widget, shown)
    if not widget then
        return
    end
    if type(widget.SetShown) == "function" then
        widget:SetShown(shown)
    elseif shown then
        widget:Show()
    else
        widget:Hide()
    end
end

function ExportWindow:Show(isSubmit)
    if not ensureFrame() then
        return false
    end

    submitMode = isSubmit == true
    setShown(sentButton, submitMode)
    setShown(laterButton, submitMode)
    setShown(neverButton, submitMode)

    local text, counts = buildExport()
    local empty = counts.pools == 0 and counts.zones == 0 and counts.items == 0
    local display = empty and L.EXPORT_EMPTY or text

    help:SetText(L.EXPORT_HELP:format(counts.pools, counts.zones, counts.items))
    setDisplayText(display)
    frame:Show()
    layoutContent()
    frame:Raise()

    if type(editBox.SetFocus) == "function" then
        pcall(editBox.SetFocus, editBox)
    end
    if type(editBox.HighlightText) == "function" then
        pcall(editBox.HighlightText, editBox)
    end
    return true
end

function ExportWindow:Hide()
    if frame then
        frame:Hide()
    end
end

function ExportWindow:Toggle()
    if frame and type(frame.IsShown) == "function" and frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

ns:RegisterSlashCommand("export", function()
    ExportWindow:Toggle()
end, "SLASH_HELP_EXPORT")
