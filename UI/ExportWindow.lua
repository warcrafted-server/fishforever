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
local SCROLLBAR_PAD = 26
local MIN_EDIT_HEIGHT = 200
local LINE_HEIGHT = 16
local ICON = 136245
local NATIVE_TOP = 62

local Theme = ns.UI.Theme
local palette = Theme.palette
local L = ns.L

local frame, content, help, scroll, editBox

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

local function layoutHelp()
    if not (help and scroll and content) then
        return
    end
    local height = HELP_HEIGHT
    if type(help.GetStringHeight) == "function" then
        local ok, value = pcall(help.GetStringHeight, help)
        if ok and type(value) == "number" and value > 0 then
            height = value
        end
    end
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(height + HELP_GAP))
    scroll:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -SCROLLBAR_PAD, 0)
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

    local okScroll, createdScroll = pcall(CreateFrame, "ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
    scroll = (okScroll and createdScroll) or CreateFrame("ScrollFrame", nil, content)
    scroll:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(HELP_HEIGHT + HELP_GAP))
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

    frame:SetScript("OnHide", function()
        if editBox and type(editBox.ClearFocus) == "function" then
            pcall(editBox.ClearFocus, editBox)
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

function ExportWindow:Show()
    if not ensureFrame() then
        return
    end

    local text, counts = buildExport()
    local empty = counts.pools == 0 and counts.zones == 0 and counts.items == 0
    local display = empty and L.EXPORT_EMPTY or text

    help:SetText(L.EXPORT_HELP:format(counts.pools, counts.zones, counts.items))
    setDisplayText(display)
    frame:Show()
    layoutHelp()
    frame:Raise()

    if type(editBox.SetFocus) == "function" then
        pcall(editBox.SetFocus, editBox)
    end
    if type(editBox.HighlightText) == "function" then
        pcall(editBox.HighlightText, editBox)
    end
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
