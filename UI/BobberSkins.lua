local ADDON, ns = ...

ns.UI = ns.UI or {}

local Theme = ns.UI.Theme
local palette = Theme.palette
local L = ns.L

local BobberSkins = {}
ns.UI.BobberSkins = BobberSkins

local RING_SIZE = 56
local RING_ICON_SIZE = 39
local RING_RIM_SIZE = 43
local RING_SEPARATOR_SIZE = 45
local RING_OUTER_SIZE = 58
local RING_SHADOW_SIZE = 62
local BAR_WIDTH = 248
local BAR_HEIGHT = 48
local BAR_FACE_SIZE = 38
local BAR_FACE_INSET = 5
local BAR_ICON_INSET = 2
local BAR_MIDDLE_GAP = 8
local BAR_RIGHT_RESERVE = BAR_FACE_INSET + BAR_FACE_SIZE + BAR_MIDDLE_GAP
local BAR_MIDDLE_LEFT = BAR_FACE_INSET + BAR_FACE_SIZE + BAR_MIDDLE_GAP
local BAR_CAST_TOP = -21
local BAR_CAST_HEIGHT = 10
local BAR_LURE_TOP = -35
local BAR_LURE_HEIGHT = 5
local BAR_TEXT_TOP = -6
local SQUARE_SIZE = 46
local SQUARE_ICON_INSET = 2
local SQUARE_BAR_HEIGHT = 5
local SQUARE_BAR_GAP = -4
local SQUARE_TEXT_GAP = -12
local SQUARE_HOTKEY_X = 4
local SQUARE_HOTKEY_Y = -3
local ICON_ID = 136245
local ICON_INSET = 2
local FRAME_ATLAS = "UI-HUD-ActionBar-IconFrame"
local FLASH_ATLAS = "UI-HUD-ActionBar-IconFrame-Flash"
local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local STATUSBAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local CIRCLE_MASK_ATLAS = "CircleMaskScalable"
local SPARK_TEXTURE = "Interface\\CastingBar\\UI-CastingBar-Spark"
local IDLE_TRACK_ALPHA = 0.45
local ACTIVE_TRACK_ALPHA = 0.75
local RING_SWIPE_ALPHA = 0.9
local BAR_SWIPE_ALPHA = 0.75
local SQUARE_SWIPE_ALPHA = 0.45
local LURE_RING_SIZE = 28
local LURE_RING_ICON = 19
local LURE_RING_RIM = 22
local LURE_RING_OUTER = 30
local LURE_RING_SHADOW = 32
local LURE_GLOW_SIZE = 36
local LURE_BAR_SIZE = 38
local LURE_BAR_GLOW_SIZE = LURE_BAR_SIZE + 6
local LURE_SQUARE_SIZE = 32
local LURE_SQUARE_GLOW_SIZE = LURE_SQUARE_SIZE + 6
local LURE_SQUARE_BAR_HEIGHT = 5
local LURE_SQUARE_BAR_GAP = -4
local LURE_SQUARE_SCRIM_HEIGHT = 11
local LURE_BAR_SCRIM_HEIGHT = 12
local LURE_GLOW_COLOR = { 1, 0.82, 0.2 }
local SHADOW_COLOR = { 0, 0, 0, 0.45 }
local TRACK_COLOR = { 0.05, 0.04, 0.03 }
local BAR_TRACK_COLOR = { 0.04, 0.03, 0.02 }
local PANEL_TOP = { 0x1f / 255, 0x17 / 255, 0x10 / 255 }
local PANEL_BOTTOM = { 0x11 / 255, 0x0c / 255, 0x08 / 255 }
local PANEL_OUTER = { 0x08 / 255, 0x06 / 255, 0x04 / 255 }
local BAR_TIME_COLOR = { 0xf5 / 255, 0xeb / 255, 0xd6 / 255 }

-- Pixel snapping makes 1px borders vanish at fractional scales, which is what
-- happened at the default 1.15 button scale.
local function disablePixelSnap(texture)
    if not texture then
        return
    end
    if type(texture.SetSnapToPixelGrid) == "function" then
        pcall(texture.SetSnapToPixelGrid, texture, false)
    end
    if type(texture.SetTexelSnappingBias) == "function" then
        pcall(texture.SetTexelSnappingBias, texture, 0)
    end
end

local function setAtlas(texture, name)
    if type(texture.SetAtlas) ~= "function" then
        return false
    end
    return pcall(texture.SetAtlas, texture, name) == true
end

-- A plain frame built from four textures, used when an atlas is missing and
-- for the thin borders the bar style draws.
local function createBorder(parent, color, alpha, size, inset, layer, subLevel)
    local edgeSize = size or (Theme.backdrop and Theme.backdrop.edgeSize) or 1
    inset = inset or 0
    local edges = {}
    local sides = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
    for index = 1, #sides do
        local side = sides[index]
        local texture = parent:CreateTexture(nil, layer or "OVERLAY", nil, subLevel)
        texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
        disablePixelSnap(texture)
        if side == "TOP" then
            texture:SetHeight(edgeSize)
            texture:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
            texture:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -inset)
        elseif side == "BOTTOM" then
            texture:SetHeight(edgeSize)
            texture:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset, inset)
            texture:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
        elseif side == "LEFT" then
            texture:SetWidth(edgeSize)
            texture:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
            texture:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset, inset)
        else
            texture:SetWidth(edgeSize)
            texture:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -inset)
            texture:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
        end
        edges[#edges + 1] = texture
    end
    return edges
end

local function createFallbackBorder(parent, size)
    return createBorder(parent, palette.windowBorder, 1, size)
end

local function setEdgesShown(edges, shown)
    if not edges then
        return
    end
    for index = 1, #edges do
        if shown then
            edges[index]:Show()
        else
            edges[index]:Hide()
        end
    end
end

-- Panel background, double border and hairlines: bar style only.
local function setPanelShown(skin, shown)
    local pieces = {
        skin.panelBg,
        skin.panelLine,
        skin.panelShade,
    }
    for index = 1, #pieces do
        local piece = pieces[index]
        if piece then
            if shown then
                piece:Show()
            else
                piece:Hide()
            end
        end
    end
    setEdgesShown(skin.panelEdges, shown)
    setEdgesShown(skin.panelInnerEdges, shown)
end

local function hideBorder(skin)
    if skin.border then
        skin.border:Hide()
    end
    setEdgesShown(skin.edges, false)
end

local function showBorder(skin)
    if skin.border then
        skin.border:Show()
    end
    setEdgesShown(skin.edges, true)
end

local function hideBar(skin)
    if skin.bar then
        skin.bar:Hide()
    end
    if skin.barBg then
        skin.barBg:Hide()
    end
    setEdgesShown(skin.barEdges, false)
    if skin.barGloss then
        skin.barGloss:Hide()
    end
    if skin.barTime then
        skin.barTime:Hide()
    end
    if skin.spark then
        skin.spark:Hide()
    end
end

local function showBar(skin)
    if skin.bar then
        skin.bar:Show()
    end
    if skin.barBg then
        skin.barBg:Show()
    end
    setEdgesShown(skin.barEdges, true)
    if skin.barGloss then
        skin.barGloss:Show()
    end
    if skin.barTime then
        skin.barTime:Show()
    end
end

-- A vertical gradient gives the bars some depth; older clients fall back to a
-- flat fill.
local function applyBarColor(bar, color)
    local texture = type(bar.GetStatusBarTexture) == "function" and bar:GetStatusBarTexture()
    if texture and type(texture.SetGradient) == "function" and type(CreateColor) == "function" then
        local top = CreateColor(color[1], color[2], color[3], 1)
        local bottom = CreateColor(color[1] * 0.52, color[2] * 0.52, color[3] * 0.52, 1)
        local ok = pcall(texture.SetGradient, texture, "VERTICAL", bottom, top)
        if not ok then
            ok = pcall(texture.SetGradient, texture, bottom, top)
        end
        if ok then
            return
        end
    end
    bar:SetStatusBarColor(color[1], color[2], color[3])
end

function BobberSkins:SetBarColor(bar, color)
    if bar and color then
        applyBarColor(bar, color)
    end
end

local function setBarTexture(bar, path)
    if type(bar.SetStatusBarTexture) ~= "function" then
        return false
    end
    local ok = pcall(bar.SetStatusBarTexture, bar, path)
    if not ok and path ~= WHITE_TEXTURE then
        ok = pcall(bar.SetStatusBarTexture, bar, WHITE_TEXTURE)
    end
    return ok
end

local function setCircleMask(mask)
    if not mask then
        return
    end
    if type(mask.SetAtlas) == "function" then
        local ok = pcall(mask.SetAtlas, mask, CIRCLE_MASK_ATLAS)
        if ok then
            return
        end
    end
    mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
end

local function setPanelBackground(texture)
    if type(CreateColor) == "function" and type(texture.SetGradient) == "function" then
        texture:SetTexture(WHITE_TEXTURE)
        local top = CreateColor(PANEL_TOP[1], PANEL_TOP[2], PANEL_TOP[3], 0.94)
        local bottom = CreateColor(PANEL_BOTTOM[1], PANEL_BOTTOM[2], PANEL_BOTTOM[3], 0.94)
        local ok = pcall(texture.SetGradient, texture, "VERTICAL", bottom, top)
        if not ok then
            ok = pcall(texture.SetGradient, texture, bottom, top)
        end
        if ok then
            return
        end
    end
    texture:SetColorTexture(palette.windowBg[1], palette.windowBg[2], palette.windowBg[3], 0.94)
end

local function hasStatusText(skin)
    local status = skin.status
    if not status or not status:IsShown() then
        return false
    end
    local text = status:GetText()
    return type(text) == "string" and text ~= ""
end

-- Dark pill behind the floating status text so it stays readable over water
-- and snow; bar style shows the status inside its panel instead.
local function syncStatusPill(skin)
    local pill = skin.statusBg
    if not pill then
        return
    end
    if skin.style == "bar" or not hasStatusText(skin) then
        pill:Hide()
        return
    end
    local width = math.max(44, (skin.status:GetStringWidth() or 0) + 14)
    pill:SetSize(width, 18)
    pill:Show()
end

local function syncHotkeyPill(skin)
    local pill = skin.hotkeyBg
    if not pill then
        return
    end
    local hotkey = skin.hotkey
    if skin.style ~= "ring" or not hotkey or not hotkey:IsShown() then
        pill:Hide()
        return
    end
    local text = hotkey:GetText()
    if type(text) ~= "string" or text == "" then
        pill:Hide()
        return
    end
    local width = math.max(18, (hotkey:GetStringWidth() or 0) + 8)
    pill:SetSize(width, 13)
    pill:Show()
end

-- The flash lives on a different texture per style so each can keep its look:
-- circle, atlas art or the minimal white square.
local function activeFlash(skin)
    if skin.style == "ring" then
        return skin.circleFlash
    end
    if skin.style == "square" then
        return skin.squareFlash
    end
    return skin.flash
end

-- Build is called once. OnEnter/OnLeave must already be set on the button:
-- the skin hooks them to drive its own mouseover highlight.
function BobberSkins:Build(button)
    if button.skin then
        return button.skin
    end

    local level = button:GetFrameLevel() or 1
    local skin = { flashToken = 0, phase = "idle", baseLevel = level }

    -- Soft drop shadow shared by every style.
    local shadow = button:CreateTexture(nil, "BACKGROUND", nil, -9)
    shadow:SetTexture(WHITE_TEXTURE)
    shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
    shadow:Hide()
    skin.shadow = shadow

    -- Ring style: dark progress channel and its metallic outer rim.
    local track = button:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(CIRCLE)
    track:SetVertexColor(TRACK_COLOR[1], TRACK_COLOR[2], TRACK_COLOR[3], ACTIVE_TRACK_ALPHA)
    track:Hide()
    skin.track = track

    local rimRing = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    rimRing:SetTexture(CIRCLE)
    rimRing:SetVertexColor(palette.windowBorder[1], palette.windowBorder[2], palette.windowBorder[3], 0.85)
    rimRing:Hide()
    skin.rimRing = rimRing

    -- Bar style: one panel holds the icon, the text row and both bars.
    local panelBg = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    panelBg:SetAllPoints(button)
    setPanelBackground(panelBg)
    panelBg:Hide()
    skin.panelBg = panelBg

    skin.panelEdges = createBorder(button, PANEL_OUTER, 1)
    setEdgesShown(skin.panelEdges, false)

    skin.panelInnerEdges = createBorder(button, palette.windowBorder, 1, 1, 1)
    setEdgesShown(skin.panelInnerEdges, false)

    local panelLine = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    panelLine:SetColorTexture(1, 0.95, 0.85, 0.12)
    panelLine:SetHeight(1)
    panelLine:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
    panelLine:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
    disablePixelSnap(panelLine)
    panelLine:Hide()
    skin.panelLine = panelLine

    local panelShade = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    panelShade:SetColorTexture(0, 0, 0, 0.35)
    panelShade:SetHeight(1)
    panelShade:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 2, 2)
    panelShade:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
    disablePixelSnap(panelShade)
    panelShade:Hide()
    skin.panelShade = panelShade

    local face = CreateFrame("Frame", nil, button)
    face:SetAllPoints(button)
    face:SetFrameLevel(level + 1)
    face:Hide()
    skin.face = face

    -- Ring style: dark separator and gold bezel around the masked icon.
    local separator = face:CreateTexture(nil, "ARTWORK", nil, -2)
    separator:SetTexture(CIRCLE)
    separator:SetVertexColor(0, 0, 0, 0.85)
    separator:Hide()
    skin.separator = separator

    local rim = face:CreateTexture(nil, "ARTWORK", nil, -1)
    rim:SetTexture(CIRCLE)
    rim:SetVertexColor(palette.primaryBorder[1], palette.primaryBorder[2], palette.primaryBorder[3], 1)
    rim:Hide()
    skin.rim = rim

    local icon = face:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON_ID)
    skin.icon = icon
    button.icon = icon

    if type(face.CreateMaskTexture) == "function" then
        local mask = face:CreateMaskTexture()
        if mask then
            setCircleMask(mask)
            skin.iconMask = mask
        end
    end

    local border = face:CreateTexture(nil, "OVERLAY")
    if setAtlas(border, FRAME_ATLAS) then
        border:SetAllPoints(face)
        border:SetVertexColor(1, 0.97, 0.92, 1)
        skin.border = border
    else
        border:Hide()
        skin.edges = createFallbackBorder(face, 2)
        setEdgesShown(skin.edges, false)
    end

    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cooldown:SetFrameLevel(level + 2)
    cooldown:SetDrawEdge(false)
    cooldown:SetReverse(true)
    cooldown:SetHideCountdownNumbers(false)
    skin.cooldown = cooldown
    button.cooldown = cooldown

    -- Bar style: a status bar to the right of a square icon, hidden in the rest.
    local bar = CreateFrame("StatusBar", nil, button)
    bar:SetFrameLevel(level + 1)
    setBarTexture(bar, STATUSBAR_TEXTURE)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetHeight(BAR_CAST_HEIGHT)
    bar:Hide()
    skin.bar = bar

    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetColorTexture(BAR_TRACK_COLOR[1], BAR_TRACK_COLOR[2], BAR_TRACK_COLOR[3], 0.82)
    barBg:SetAllPoints(bar)
    skin.barBg = barBg

    skin.barEdges = createBorder(bar, palette.panelBorder, 1)
    setEdgesShown(skin.barEdges, false)

    local barGloss = bar:CreateTexture(nil, "OVERLAY")
    barGloss:SetColorTexture(1, 1, 1, 0.16)
    barGloss:SetHeight(2)
    barGloss:SetPoint("TOPLEFT", bar, "TOPLEFT", 1, -1)
    barGloss:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -1, -1)
    disablePixelSnap(barGloss)
    barGloss:Hide()
    skin.barGloss = barGloss

    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture(SPARK_TEXTURE)
    spark:SetBlendMode("ADD")
    spark:SetSize(10, 20)
    spark:Hide()
    skin.spark = spark

    -- Hotkey, status, flash and highlight sit above the swipe.
    local overlay = CreateFrame("Frame", nil, button)
    overlay:SetAllPoints(button)
    overlay:SetFrameLevel(level + 4)
    skin.overlay = overlay

    local flash = overlay:CreateTexture(nil, "OVERLAY")
    if not setAtlas(flash, FLASH_ATLAS) then
        flash:SetTexture(WHITE_TEXTURE)
    end
    flash:SetBlendMode("ADD")
    flash:Hide()
    skin.flash = flash
    button.Flash = flash

    local circleFlash = overlay:CreateTexture(nil, "OVERLAY")
    circleFlash:SetTexture(CIRCLE)
    circleFlash:SetBlendMode("ADD")
    circleFlash:Hide()
    skin.circleFlash = circleFlash

    local highlight = overlay:CreateTexture(nil, "OVERLAY", nil, 5)
    if not setAtlas(highlight, "UI-HUD-ActionBar-IconFrame-Mouseover") then
        highlight:SetColorTexture(1, 1, 1, 0.15)
    end
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(0.6)
    highlight:Hide()
    skin.highlight = highlight

    local circleHighlight = overlay:CreateTexture(nil, "OVERLAY", nil, 5)
    circleHighlight:SetTexture(CIRCLE)
    circleHighlight:SetBlendMode("ADD")
    circleHighlight:SetVertexColor(1, 1, 1, 0.2)
    circleHighlight:Hide()
    skin.circleHighlight = circleHighlight

    -- Minimal square highlight and flash: plain white overlays instead of the
    -- action-button atlas art.
    local squareHighlight = overlay:CreateTexture(nil, "OVERLAY", nil, 5)
    squareHighlight:SetTexture(WHITE_TEXTURE)
    squareHighlight:SetBlendMode("ADD")
    squareHighlight:SetAlpha(0.15)
    squareHighlight:Hide()
    skin.squareHighlight = squareHighlight

    local squareFlash = overlay:CreateTexture(nil, "OVERLAY")
    squareFlash:SetTexture(WHITE_TEXTURE)
    squareFlash:SetBlendMode("ADD")
    squareFlash:SetAlpha(0.45)
    squareFlash:Hide()
    skin.squareFlash = squareFlash

    button:HookScript("OnEnter", function()
        local current
        if skin.style == "ring" then
            current = skin.circleHighlight
        elseif skin.style == "square" then
            current = skin.squareHighlight
        else
            current = skin.highlight
        end
        if current then
            current:Show()
        end
    end)
    button:HookScript("OnLeave", function()
        if skin.highlight then
            skin.highlight:Hide()
        end
        if skin.circleHighlight then
            skin.circleHighlight:Hide()
        end
        if skin.squareHighlight then
            skin.squareHighlight:Hide()
        end
    end)

    local hotkey = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(hotkey, nil, "small", "OUTLINE")
    hotkey:SetJustifyH("RIGHT")
    skin.hotkey = hotkey
    button.HotKey = hotkey

    local status = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(status, "GameFontNormalSmall", "label")
    status:SetShadowOffset(1, -1)
    status:SetShadowColor(0, 0, 0, 1)
    status:SetJustifyH("CENTER")
    skin.status = status
    button.status = status

    local barTime = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(barTime, nil, "small", "OUTLINE")
    barTime:SetJustifyH("RIGHT")
    barTime:SetTextColor(BAR_TIME_COLOR[1], BAR_TIME_COLOR[2], BAR_TIME_COLOR[3])
    barTime:Hide()
    skin.barTime = barTime

    local statusBg = CreateFrame("Frame", nil, button)
    statusBg:SetFrameLevel(level + 3)
    local statusBgColor = statusBg:CreateTexture(nil, "BACKGROUND")
    statusBgColor:SetAllPoints(statusBg)
    statusBgColor:SetColorTexture(palette.windowBg[1], palette.windowBg[2], palette.windowBg[3], 0.84)
    skin.statusBgColor = statusBgColor
    skin.statusBgEdges = createBorder(statusBg, palette.windowBorder, 0.75)
    statusBg:SetPoint("CENTER", status, "CENTER")
    statusBg:Hide()
    skin.statusBg = statusBg

    local hotkeyBg = CreateFrame("Frame", nil, button)
    hotkeyBg:SetFrameLevel(level + 3)
    local hotkeyBgColor = hotkeyBg:CreateTexture(nil, "BACKGROUND")
    hotkeyBgColor:SetAllPoints(hotkeyBg)
    hotkeyBgColor:SetColorTexture(palette.windowBg[1], palette.windowBg[2], palette.windowBg[3], 0.8)
    skin.hotkeyBgColor = hotkeyBgColor
    skin.hotkeyBgEdges = createBorder(hotkeyBg, palette.windowBorder, 0.6)
    hotkeyBg:SetPoint("CENTER", hotkey, "CENTER")
    hotkeyBg:Hide()
    skin.hotkeyBg = hotkeyBg

    button.skin = skin
    return skin
end

function BobberSkins:Apply(button, style)
    local skin = button and button.skin
    if not skin then
        return
    end
    -- Unknown styles use square.
    if style ~= "ring" and style ~= "bar" and style ~= "square" then
        style = "square"
    end
    skin.style = style

    local barStyle = style == "bar"
    setPanelShown(skin, barStyle)
    if skin.spark then
        skin.spark:Hide()
    end

    local face = skin.face
    local icon = skin.icon
    local cooldown = skin.cooldown
    local hotkey = skin.hotkey
    local status = skin.status
    local shadow = skin.shadow
    local level = skin.baseLevel

    if style == "ring" then
        button:SetSize(RING_SIZE, RING_SIZE)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(CIRCLE)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetSize(RING_SHADOW_SIZE, RING_SHADOW_SIZE)
            shadow:SetPoint("CENTER", button, "CENTER")
            shadow:Show()
        end

        local rimRing = skin.rimRing
        rimRing:ClearAllPoints()
        rimRing:SetTexture(CIRCLE)
        rimRing:SetVertexColor(palette.windowBorder[1], palette.windowBorder[2], palette.windowBorder[3], 0.85)
        rimRing:SetSize(RING_OUTER_SIZE, RING_OUTER_SIZE)
        rimRing:SetPoint("CENTER", button, "CENTER")
        rimRing:Show()

        local track = skin.track
        track:ClearAllPoints()
        track:SetAllPoints(button)
        track:SetTexture(CIRCLE)
        track:SetVertexColor(TRACK_COLOR[1], TRACK_COLOR[2], TRACK_COLOR[3],
            skin.phase == "idle" and IDLE_TRACK_ALPHA or ACTIVE_TRACK_ALPHA)
        track:Show()

        cooldown:ClearAllPoints()
        cooldown:SetAllPoints(button)
        cooldown:SetFrameLevel(level + 1)
        cooldown:SetSwipeTexture(CIRCLE)
        if type(cooldown.SetUseCircularEdge) == "function" then
            cooldown:SetUseCircularEdge(true)
        end
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)

        face:SetFrameLevel(level + 2)
        face:ClearAllPoints()
        face:SetAllPoints(button)
        hideBar(skin)
        hideBorder(skin)

        local separator = skin.separator
        separator:ClearAllPoints()
        separator:SetTexture(CIRCLE)
        separator:SetVertexColor(0, 0, 0, 0.85)
        separator:SetSize(RING_SEPARATOR_SIZE, RING_SEPARATOR_SIZE)
        separator:SetPoint("CENTER", face, "CENTER")
        separator:Show()

        local rim = skin.rim
        rim:ClearAllPoints()
        rim:SetTexture(CIRCLE)
        rim:SetSize(RING_RIM_SIZE, RING_RIM_SIZE)
        rim:SetPoint("CENTER", face, "CENTER")
        rim:Show()

        icon:ClearAllPoints()
        icon:SetSize(RING_ICON_SIZE, RING_ICON_SIZE)
        icon:SetPoint("CENTER", face, "CENTER")
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetDrawLayer("ARTWORK", 1)

        local mask = skin.iconMask
        if mask and not skin.masked then
            mask:ClearAllPoints()
            mask:SetAllPoints(icon)
            if type(icon.AddMaskTexture) == "function" then
                pcall(icon.AddMaskTexture, icon, mask)
            end
            skin.masked = true
        end

        hotkey:ClearAllPoints()
        hotkey:SetPoint("BOTTOM", face, "BOTTOM", 0, 7)
        hotkey:SetJustifyH("CENTER")
        hotkey:SetAlpha(1)
        hotkey:SetTextColor(palette.text[1], palette.text[2], palette.text[3])
        local hotkeyCfg = ns.db and ns.db.settings and ns.db.settings.button
        if not (hotkeyCfg and hotkeyCfg.hotkey == false) then
            hotkey:Show()
        else
            hotkey:Hide()
        end

        status:ClearAllPoints()
        status:SetPoint("TOP", button, "BOTTOM", 0, -6)
        status:SetJustifyH("CENTER")

        local flash = skin.circleFlash
        flash:ClearAllPoints()
        flash:SetAllPoints(button)
        flash:SetVertexColor(1, 1, 1, 1)
        flash:Hide()
        skin.flash:Hide()
        skin.squareFlash:Hide()

        local highlight = skin.circleHighlight
        highlight:ClearAllPoints()
        highlight:SetAllPoints(icon)
        highlight:Hide()
        skin.highlight:Hide()
        skin.squareHighlight:Hide()
    elseif style == "bar" then
        button:SetSize(BAR_WIDTH, BAR_HEIGHT)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(WHITE_TEXTURE)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
            shadow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
            shadow:Show()
        end

        skin.track:Hide()
        skin.rimRing:Hide()
        cooldown:SetAlpha(0)

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetSize(BAR_FACE_SIZE, BAR_FACE_SIZE)
        face:SetPoint("LEFT", button, "LEFT", BAR_FACE_INSET, 0)

        skin.rim:Hide()
        skin.separator:Hide()
        showBorder(skin)

        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", face, "TOPLEFT", BAR_ICON_INSET, -BAR_ICON_INSET)
        icon:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -BAR_ICON_INSET, BAR_ICON_INSET)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetDrawLayer("ARTWORK", 0)

        local mask = skin.iconMask
        if mask and skin.masked then
            if type(icon.RemoveMaskTexture) == "function" then
                pcall(icon.RemoveMaskTexture, icon, mask)
            end
            skin.masked = false
        end

        -- The status line already names the key.
        hotkey:ClearAllPoints()
        hotkey:Hide()
        hotkey:SetAlpha(0)

        local bar = skin.bar
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", button, "TOPLEFT", BAR_MIDDLE_LEFT, BAR_CAST_TOP)
        bar:SetPoint("TOPRIGHT", button, "TOPRIGHT", -BAR_RIGHT_RESERVE, BAR_CAST_TOP)
        bar:SetHeight(BAR_CAST_HEIGHT)
        showBar(skin)

        local spark = skin.spark
        local fill = type(bar.GetStatusBarTexture) == "function" and bar:GetStatusBarTexture()
        if spark and fill then
            spark:ClearAllPoints()
            spark:SetPoint("CENTER", fill, "RIGHT", 0, 0)
        end

        local barTime = skin.barTime
        barTime:ClearAllPoints()
        barTime:SetPoint("TOPRIGHT", button, "TOPRIGHT", -BAR_RIGHT_RESERVE, BAR_TEXT_TOP)
        barTime:SetJustifyH("RIGHT")
        barTime:SetTextColor(BAR_TIME_COLOR[1], BAR_TIME_COLOR[2], BAR_TIME_COLOR[3])

        status:ClearAllPoints()
        status:SetPoint("TOPLEFT", button, "TOPLEFT", BAR_MIDDLE_LEFT, BAR_TEXT_TOP)
        status:SetPoint("TOPRIGHT", barTime, "TOPLEFT", -4, 0)
        status:SetJustifyH("LEFT")

        local flash = skin.flash
        flash:ClearAllPoints()
        flash:SetAllPoints(face)
        flash:Hide()
        skin.circleFlash:Hide()
        skin.squareFlash:Hide()

        local highlight = skin.highlight
        highlight:ClearAllPoints()
        highlight:SetAllPoints(face)
        highlight:Hide()
        skin.circleHighlight:Hide()
        skin.squareHighlight:Hide()
    else
        button:SetSize(SQUARE_SIZE, SQUARE_SIZE)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(WHITE_TEXTURE)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
            shadow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
            shadow:Show()
        end

        skin.track:Hide()
        skin.rimRing:Hide()

        cooldown:ClearAllPoints()
        cooldown:SetPoint("TOPLEFT", face, "TOPLEFT", SQUARE_ICON_INSET, -SQUARE_ICON_INSET)
        cooldown:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -SQUARE_ICON_INSET, SQUARE_ICON_INSET)
        cooldown:SetFrameLevel(level + 2)
        cooldown:SetSwipeTexture(WHITE_TEXTURE)
        if type(cooldown.SetUseCircularEdge) == "function" then
            cooldown:SetUseCircularEdge(false)
        end
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetSwipeColor(0, 0, 0, SQUARE_SWIPE_ALPHA)
        cooldown:SetAlpha(1)

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetAllPoints(button)

        skin.rim:Hide()
        skin.separator:Hide()
        showBorder(skin)

        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", face, "TOPLEFT", SQUARE_ICON_INSET, -SQUARE_ICON_INSET)
        icon:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -SQUARE_ICON_INSET, SQUARE_ICON_INSET)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetDrawLayer("ARTWORK", 0)

        local mask = skin.iconMask
        if mask and skin.masked then
            if type(icon.RemoveMaskTexture) == "function" then
                pcall(icon.RemoveMaskTexture, icon, mask)
            end
            skin.masked = false
        end

        hotkey:ClearAllPoints()
        hotkey:SetPoint("TOPLEFT", button, "TOPLEFT", SQUARE_HOTKEY_X, SQUARE_HOTKEY_Y)
        hotkey:SetJustifyH("LEFT")
        hotkey:SetAlpha(1)
        hotkey:SetTextColor(palette.text[1], palette.text[2], palette.text[3])
        local hotkeyCfg = ns.db and ns.db.settings and ns.db.settings.button
        if not (hotkeyCfg and hotkeyCfg.hotkey == false) then
            hotkey:Show()
        else
            hotkey:Hide()
        end

        status:ClearAllPoints()
        status:SetPoint("TOP", button, "BOTTOM", 0, SQUARE_TEXT_GAP)
        status:SetJustifyH("CENTER")

        -- The time bar sits right under the cell; the panel art stays off.
        local bar = skin.bar
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, SQUARE_BAR_GAP)
        bar:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, SQUARE_BAR_GAP)
        bar:SetHeight(SQUARE_BAR_HEIGHT)
        showBar(skin)
        if skin.barTime then
            skin.barTime:Hide()
        end
        if skin.spark then
            skin.spark:Hide()
        end

        local flash = skin.squareFlash
        flash:ClearAllPoints()
        flash:SetPoint("TOPLEFT", face, "TOPLEFT", SQUARE_ICON_INSET, -SQUARE_ICON_INSET)
        flash:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -SQUARE_ICON_INSET, SQUARE_ICON_INSET)
        flash:Hide()
        skin.flash:Hide()
        skin.circleFlash:Hide()

        local highlight = skin.squareHighlight
        highlight:ClearAllPoints()
        highlight:SetPoint("TOPLEFT", face, "TOPLEFT", SQUARE_ICON_INSET, -SQUARE_ICON_INSET)
        highlight:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -SQUARE_ICON_INSET, SQUARE_ICON_INSET)
        highlight:Hide()
        skin.highlight:Hide()
        skin.circleHighlight:Hide()
    end

    face:Show()
    icon:Show()
    cooldown:Show()
    skin.overlay:Show()
    syncStatusPill(skin)
    syncHotkeyPill(skin)
end

function BobberSkins:Flash(button, phase)
    local skin = button and button.skin
    if not skin then
        return
    end
    local texture = activeFlash(skin)
    if not texture then
        return
    end
    local alert = ns.db and ns.db.settings and ns.db.settings.alert
    if alert and alert.flash == false then
        return
    end
    local escaped = phase == "escaped"
    local color = escaped and palette.missing or palette.ok
    texture:SetVertexColor(color[1], color[2], color[3])
    texture:Show()
    skin.flashToken = skin.flashToken + 1
    local token = skin.flashToken
    local duration = escaped and 0.6 or 0.3
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(duration, function()
            if skin.flashToken == token then
                texture:Hide()
            end
        end)
    else
        texture:Hide()
    end
end

-- state = { phase = "idle"|"fishing"|"caught"|"escaped", fraction, seconds,
--           color = {r,g,b}, hint = string }
function BobberSkins:Update(button, state)
    local skin = button and button.skin
    if not skin then
        return
    end
    state = state or {}
    local phase = state.phase or "idle"
    local color = state.color

    if skin.style == "bar" then
        local bar = skin.bar
        local timeText = skin.barTime
        local barColor
        if phase == "fishing" then
            bar:SetValue(state.fraction or 0)
            barColor = color
            if skin.status then
                skin.status:SetText(state.hint or "")
                if color then
                    skin.status:SetTextColor(color[1], color[2], color[3])
                end
            end
            timeText:SetText(math.ceil(state.seconds or 0) .. "s")
        elseif phase == "caught" or phase == "escaped" then
            bar:SetValue(1)
            barColor = phase == "escaped" and palette.missing or palette.ok
            if skin.status then
                skin.status:SetText(state.hint or "")
                skin.status:SetTextColor(barColor[1], barColor[2], barColor[3])
            end
            timeText:SetText("")
        else
            bar:SetValue(0)
            barColor = palette.textDim
            if skin.status then
                skin.status:SetText(L.STATUS_READY)
                skin.status:SetTextColor(palette.textDim[1], palette.textDim[2], palette.textDim[3])
            end
            timeText:SetText("")
        end
        if barColor then
            applyBarColor(bar, barColor)
        end

        local spark = skin.spark
        if spark then
            local fraction = tonumber(state.fraction) or 0
            if phase == "fishing" and fraction > 0.01 and fraction < 0.99 then
                spark:Show()
            else
                spark:Hide()
            end
        end
    elseif skin.style == "square" then
        -- The thin bar under the cell carries the progress; the cell keeps a
        -- plain black swipe without numbers.
        local bar = skin.bar
        local barColor
        if phase == "fishing" then
            bar:SetValue(state.fraction or 0)
            barColor = color
        elseif phase == "caught" or phase == "escaped" then
            bar:SetValue(1)
            barColor = phase == "escaped" and palette.missing or palette.ok
        else
            bar:SetValue(0)
            barColor = palette.textDim
        end
        if barColor then
            applyBarColor(bar, barColor)
        end
        if skin.status then
            skin.status:SetText(state.hint or "")
            if color then
                skin.status:SetTextColor(color[1], color[2], color[3])
            end
        end
    elseif skin.status then
        skin.status:SetText(state.hint or "")
        if color then
            skin.status:SetTextColor(color[1], color[2], color[3])
        end
    end

    if skin.style == "ring" then
        if skin.track then
            local alpha = phase == "idle" and IDLE_TRACK_ALPHA or ACTIVE_TRACK_ALPHA
            skin.track:SetVertexColor(TRACK_COLOR[1], TRACK_COLOR[2], TRACK_COLOR[3], alpha)
        end
        if skin.rim then
            local bezel = phase == "fishing" and palette.title or palette.primaryBorder
            skin.rim:SetVertexColor(bezel[1], bezel[2], bezel[3], 1)
        end
    end

    if skin.cooldown and color then
        if skin.style == "ring" then
            skin.cooldown:SetSwipeColor(color[1], color[2], color[3], RING_SWIPE_ALPHA)
        elseif skin.style == "bar" then
            skin.cooldown:SetSwipeColor(color[1], color[2], color[3], BAR_SWIPE_ALPHA)
        end
    end

    syncStatusPill(skin)
    syncHotkeyPill(skin)

    if phase ~= skin.phase then
        skin.phase = phase
        if phase == "caught" or phase == "escaped" then
            BobberSkins:Flash(button, phase)
        end
    end
end

-- Lure pieces. BuildLure runs once and exposes every field on the button so
-- LureButton.lua drives them without knowing which style is active.
function BobberSkins:BuildLure(lureButton)
    if lureButton.lureSkin then
        return lureButton.lureSkin
    end

    local level = lureButton:GetFrameLevel() or 1
    local skin = { baseLevel = level, masked = false }

    local shadow = lureButton:CreateTexture(nil, "BACKGROUND", nil, -9)
    shadow:SetTexture(WHITE_TEXTURE)
    shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
    shadow:Hide()
    skin.shadow = shadow

    local track = lureButton:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(CIRCLE)
    track:SetVertexColor(TRACK_COLOR[1], TRACK_COLOR[2], TRACK_COLOR[3], ACTIVE_TRACK_ALPHA)
    track:Hide()
    skin.track = track

    local outerRing = lureButton:CreateTexture(nil, "BACKGROUND", nil, -1)
    outerRing:SetTexture(CIRCLE)
    outerRing:SetVertexColor(palette.windowBorder[1], palette.windowBorder[2], palette.windowBorder[3], 0.85)
    outerRing:Hide()
    skin.outerRing = outerRing

    -- Ring reminder glow: a round halo behind the icon.
    local ringGlow = lureButton:CreateTexture(nil, "BACKGROUND", nil, -2)
    ringGlow:SetTexture(CIRCLE)
    ringGlow:SetVertexColor(LURE_GLOW_COLOR[1], LURE_GLOW_COLOR[2], LURE_GLOW_COLOR[3])
    ringGlow:SetBlendMode("ADD")
    ringGlow:SetSize(LURE_GLOW_SIZE, LURE_GLOW_SIZE)
    ringGlow:Hide()
    local ringGlowAnim = ringGlow:CreateAnimationGroup()
    ringGlowAnim:SetLooping("BOUNCE")
    local ringFade = ringGlowAnim:CreateAnimation("Alpha")
    ringFade:SetFromAlpha(0.25)
    ringFade:SetToAlpha(0.9)
    ringFade:SetDuration(0.9)
    ringFade:SetSmoothing("IN_OUT")
    skin.ringGlow = ringGlow
    skin.ringGlowAnim = ringGlowAnim

    -- Square halo glow: bar and square share it, sized to the lure cell.
    local barGlow = lureButton:CreateTexture(nil, "BACKGROUND", nil, -2)
    barGlow:SetTexture(WHITE_TEXTURE)
    barGlow:SetVertexColor(LURE_GLOW_COLOR[1], LURE_GLOW_COLOR[2], LURE_GLOW_COLOR[3])
    barGlow:SetBlendMode("ADD")
    barGlow:SetSize(LURE_BAR_GLOW_SIZE, LURE_BAR_GLOW_SIZE)
    barGlow:Hide()
    local barGlowAnim = barGlow:CreateAnimationGroup()
    barGlowAnim:SetLooping("BOUNCE")
    local barFade = barGlowAnim:CreateAnimation("Alpha")
    barFade:SetFromAlpha(0.25)
    barFade:SetToAlpha(0.9)
    barFade:SetDuration(0.9)
    barFade:SetSmoothing("IN_OUT")
    skin.barGlow = barGlow
    skin.barGlowAnim = barGlowAnim

    local face = CreateFrame("Frame", nil, lureButton)
    face:SetAllPoints(lureButton)
    face:SetFrameLevel(level + 1)
    skin.face = face

    local separator = face:CreateTexture(nil, "ARTWORK", nil, -2)
    separator:SetTexture(CIRCLE)
    separator:SetVertexColor(0, 0, 0, 0.85)
    separator:Hide()
    skin.separator = separator

    local rim = face:CreateTexture(nil, "ARTWORK", nil, -1)
    rim:SetTexture(CIRCLE)
    rim:SetVertexColor(palette.primaryBorder[1], palette.primaryBorder[2], palette.primaryBorder[3], 1)
    rim:Hide()
    skin.rim = rim

    local icon = face:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON_ID)
    skin.icon = icon
    lureButton.icon = icon

    if type(face.CreateMaskTexture) == "function" then
        local mask = face:CreateMaskTexture()
        if mask then
            setCircleMask(mask)
            skin.iconMask = mask
        end
    end

    local border = face:CreateTexture(nil, "OVERLAY")
    if setAtlas(border, FRAME_ATLAS) then
        border:SetAllPoints(face)
        border:SetVertexColor(1, 0.97, 0.92, 1)
        skin.border = border
    else
        border:Hide()
        skin.edges = createFallbackBorder(face, 2)
        setEdgesShown(skin.edges, false)
    end

    local cooldown = CreateFrame("Cooldown", nil, lureButton, "CooldownFrameTemplate")
    cooldown:SetFrameLevel(level + 2)
    cooldown:SetDrawEdge(false)
    cooldown:SetReverse(true)
    cooldown:SetHideCountdownNumbers(true)
    skin.cooldown = cooldown
    lureButton.cooldown = cooldown

    -- Thin lure timer: inside the bobber panel in bar style, under the lure
    -- cell in square style.
    local timeBar = CreateFrame("StatusBar", nil, lureButton)
    timeBar:SetFrameLevel(level + 1)
    setBarTexture(timeBar, STATUSBAR_TEXTURE)
    timeBar:SetMinMaxValues(0, 1)
    timeBar:SetValue(0)
    timeBar:SetHeight(BAR_LURE_HEIGHT)
    timeBar:SetStatusBarColor(palette.sectionLabel[1], palette.sectionLabel[2], palette.sectionLabel[3])
    timeBar:Hide()
    skin.timeBar = timeBar
    lureButton.timeBar = timeBar

    local timeBarBg = timeBar:CreateTexture(nil, "BACKGROUND")
    timeBarBg:SetColorTexture(BAR_TRACK_COLOR[1], BAR_TRACK_COLOR[2], BAR_TRACK_COLOR[3], 0.82)
    timeBarBg:SetAllPoints(timeBar)
    skin.timeBarBg = timeBarBg

    skin.timeBarEdges = createBorder(timeBar, palette.panelBorder, 1)

    local timeGloss = timeBar:CreateTexture(nil, "OVERLAY")
    timeGloss:SetColorTexture(1, 1, 1, 0.16)
    timeGloss:SetHeight(2)
    timeGloss:SetPoint("TOPLEFT", timeBar, "TOPLEFT", 1, -1)
    timeGloss:SetPoint("TOPRIGHT", timeBar, "TOPRIGHT", -1, -1)
    disablePixelSnap(timeGloss)
    skin.timeGloss = timeGloss

    -- Dark scrim or pill behind the remaining time so it stays readable over
    -- bright lure icons.
    local timerBg = CreateFrame("Frame", nil, lureButton)
    timerBg:SetFrameLevel(level + 3)
    local timerBgColor = timerBg:CreateTexture(nil, "BACKGROUND")
    timerBgColor:SetAllPoints(timerBg)
    timerBgColor:SetColorTexture(palette.windowBg[1], palette.windowBg[2], palette.windowBg[3], 0.82)
    skin.timerBgColor = timerBgColor
    skin.timerEdges = createBorder(timerBg, palette.windowBorder, 0.75)
    timerBg:Hide()
    skin.timerBg = timerBg
    lureButton.timerBg = timerBg

    local overlay = CreateFrame("Frame", nil, lureButton)
    overlay:SetAllPoints(lureButton)
    overlay:SetFrameLevel(level + 4)
    skin.overlay = overlay

    local count = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(count, nil, "small", "OUTLINE")
    count:SetJustifyH("RIGHT")
    skin.count = count
    lureButton.Count = count

    local timer = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(timer, nil, "small", "OUTLINE")
    timer:SetJustifyH("CENTER")
    skin.timer = timer
    lureButton.timerText = timer

    local hotkey = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(hotkey, nil, "small", "OUTLINE")
    hotkey:SetJustifyH("RIGHT")
    skin.hotkey = hotkey
    lureButton.HotKey = hotkey

    lureButton.lureSkin = skin
    return skin
end

-- Never called in combat: size, anchors and protected visibility change here.
function BobberSkins:LayoutLure(lureButton, bobberButton, style)
    local skin = lureButton and lureButton.lureSkin
    if not skin then
        return
    end
    -- Unknown styles use square, like the bobber skin.
    if style ~= "ring" and style ~= "bar" and style ~= "square" then
        style = "square"
    end
    skin.style = style

    local level = skin.baseLevel
    local face = skin.face
    local icon = skin.icon
    local cooldown = skin.cooldown
    local hotkey = skin.hotkey
    local timer = skin.timer
    local count = skin.count
    local timeBar = skin.timeBar
    local shadow = skin.shadow
    local barStyle = style == "bar"
    if timeBar then
        timeBar:Hide()
    end
    if skin.timerBg then
        skin.timerBg:Hide()
    end
    if not barStyle then
        cooldown:SetSwipeColor(1, 1, 1, 1)
    end
    -- Each style has its own glow texture and animation; bar and square share
    -- the square halo, so the pair the button exposes must follow the style.
    local nextGlow, nextGlowAnim
    if style == "ring" then
        nextGlow, nextGlowAnim = skin.ringGlow, skin.ringGlowAnim
    else
        nextGlow, nextGlowAnim = skin.barGlow, skin.barGlowAnim
    end
    local previousGlow, previousGlowAnim = lureButton.glow, lureButton.glowAnim

    if style == "ring" then
        lureButton:SetSize(LURE_RING_SIZE, LURE_RING_SIZE)
        lureButton:ClearAllPoints()
        lureButton:SetPoint("CENTER", bobberButton, "CENTER", 35, -21)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(CIRCLE)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetSize(LURE_RING_SHADOW, LURE_RING_SHADOW)
            shadow:SetPoint("CENTER", lureButton, "CENTER")
            shadow:Show()
        end

        local outerRing = skin.outerRing
        outerRing:ClearAllPoints()
        outerRing:SetTexture(CIRCLE)
        outerRing:SetVertexColor(palette.windowBorder[1], palette.windowBorder[2], palette.windowBorder[3], 0.85)
        outerRing:SetSize(LURE_RING_OUTER, LURE_RING_OUTER)
        outerRing:SetPoint("CENTER", lureButton, "CENTER")
        outerRing:Show()

        skin.track:ClearAllPoints()
        skin.track:SetAllPoints(lureButton)
        skin.track:SetTexture(CIRCLE)
        skin.track:SetVertexColor(TRACK_COLOR[1], TRACK_COLOR[2], TRACK_COLOR[3], ACTIVE_TRACK_ALPHA)
        skin.track:Show()

        cooldown:ClearAllPoints()
        cooldown:SetAllPoints(lureButton)
        cooldown:SetFrameLevel(level + 1)
        cooldown:SetSwipeTexture(CIRCLE)
        if type(cooldown.SetUseCircularEdge) == "function" then
            cooldown:SetUseCircularEdge(true)
        end
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)

        face:SetFrameLevel(level + 2)
        face:ClearAllPoints()
        face:SetAllPoints(lureButton)
        hideBorder(skin)

        local separator = skin.separator
        separator:ClearAllPoints()
        separator:SetTexture(CIRCLE)
        separator:SetVertexColor(0, 0, 0, 0.85)
        separator:SetSize(LURE_RING_RIM + 2, LURE_RING_RIM + 2)
        separator:SetPoint("CENTER", face, "CENTER")
        separator:Show()

        local rim = skin.rim
        rim:ClearAllPoints()
        rim:SetTexture(CIRCLE)
        rim:SetSize(LURE_RING_RIM, LURE_RING_RIM)
        rim:SetPoint("CENTER", face, "CENTER")
        rim:Show()

        icon:ClearAllPoints()
        icon:SetSize(LURE_RING_ICON, LURE_RING_ICON)
        icon:SetPoint("CENTER", face, "CENTER")
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetDrawLayer("ARTWORK", 1)

        local mask = skin.iconMask
        if mask and not skin.masked then
            mask:ClearAllPoints()
            mask:SetAllPoints(icon)
            if type(icon.AddMaskTexture) == "function" then
                pcall(icon.AddMaskTexture, icon, mask)
            end
            skin.masked = true
        end

        local ringGlow = skin.ringGlow
        ringGlow:ClearAllPoints()
        ringGlow:SetSize(LURE_GLOW_SIZE, LURE_GLOW_SIZE)
        ringGlow:SetPoint("CENTER", lureButton, "CENTER")

        hotkey:Hide()

        timer:ClearAllPoints()
        timer:SetPoint("LEFT", lureButton, "RIGHT", 9, 0)
        timer:SetJustifyH("LEFT")

        count:ClearAllPoints()
        count:SetPoint("TOPRIGHT", lureButton, "TOPRIGHT", -1, -1)
    elseif style == "bar" then
        lureButton:SetSize(LURE_BAR_SIZE, LURE_BAR_SIZE)
        lureButton:ClearAllPoints()
        lureButton:SetPoint("RIGHT", bobberButton, "RIGHT", -BAR_FACE_INSET, 0)

        -- The lure cell sits inside the bobber panel, which already draws the
        -- outer drop shadow; a second one here would break the symmetry with
        -- the bobber icon cell on the left.
        if shadow then
            shadow:Hide()
        end

        skin.track:Hide()
        skin.outerRing:Hide()
        skin.separator:Hide()
        skin.rim:Hide()
        showBorder(skin)

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetAllPoints(lureButton)

        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", face, "TOPLEFT", BAR_ICON_INSET, -BAR_ICON_INSET)
        icon:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -BAR_ICON_INSET, BAR_ICON_INSET)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetDrawLayer("ARTWORK", 0)

        local mask = skin.iconMask
        if mask and skin.masked then
            if type(icon.RemoveMaskTexture) == "function" then
                pcall(icon.RemoveMaskTexture, icon, mask)
            end
            skin.masked = false
        end

        cooldown:ClearAllPoints()
        cooldown:SetPoint("TOPLEFT", face, "TOPLEFT", BAR_ICON_INSET, -BAR_ICON_INSET)
        cooldown:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -BAR_ICON_INSET, BAR_ICON_INSET)
        cooldown:SetFrameLevel(level + 2)
        cooldown:SetSwipeTexture(WHITE_TEXTURE)
        if type(cooldown.SetUseCircularEdge) == "function" then
            cooldown:SetUseCircularEdge(false)
        end
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)
        -- The remaining time is shown by the lure bar, so keep the swipe black.
        cooldown:SetSwipeColor(0, 0, 0, 0.5)

        local barGlow = skin.barGlow
        barGlow:ClearAllPoints()
        barGlow:SetSize(LURE_BAR_GLOW_SIZE, LURE_BAR_GLOW_SIZE)
        barGlow:SetPoint("CENTER", lureButton, "CENTER")

        hotkey:Hide()

        timer:ClearAllPoints()
        timer:SetPoint("BOTTOM", lureButton, "BOTTOM", 0, 2)
        timer:SetJustifyH("CENTER")

        count:ClearAllPoints()
        count:SetPoint("TOPRIGHT", lureButton, "TOPRIGHT", -3, -3)

        -- The lure bar spans the same middle area as the bobber's cast bar.
        local bobberBar = bobberButton and bobberButton.skin and bobberButton.skin.bar
        if timeBar and bobberBar then
            timeBar:ClearAllPoints()
            timeBar:SetPoint("TOPLEFT", bobberBar, "TOPLEFT", 0, BAR_LURE_TOP - BAR_CAST_TOP)
            timeBar:SetPoint("TOPRIGHT", bobberBar, "TOPRIGHT", 0, BAR_LURE_TOP - BAR_CAST_TOP)
            timeBar:SetHeight(BAR_LURE_HEIGHT)
        end
    else
        lureButton:SetSize(LURE_SQUARE_SIZE, LURE_SQUARE_SIZE)
        lureButton:ClearAllPoints()
        lureButton:SetPoint("BOTTOMLEFT", bobberButton, "BOTTOMRIGHT", 6, 0)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(WHITE_TEXTURE)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetPoint("TOPLEFT", lureButton, "TOPLEFT", -2, 2)
            shadow:SetPoint("BOTTOMRIGHT", lureButton, "BOTTOMRIGHT", 2, -2)
            shadow:Show()
        end

        skin.track:Hide()
        skin.outerRing:Hide()
        skin.separator:Hide()
        skin.rim:Hide()
        showBorder(skin)

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetAllPoints(lureButton)

        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", face, "TOPLEFT", ICON_INSET, -ICON_INSET)
        icon:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -ICON_INSET, ICON_INSET)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetDrawLayer("ARTWORK", 0)

        local mask = skin.iconMask
        if mask and skin.masked then
            if type(icon.RemoveMaskTexture) == "function" then
                pcall(icon.RemoveMaskTexture, icon, mask)
            end
            skin.masked = false
        end

        cooldown:ClearAllPoints()
        cooldown:SetPoint("TOPLEFT", face, "TOPLEFT", ICON_INSET, -ICON_INSET)
        cooldown:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -ICON_INSET, ICON_INSET)
        cooldown:SetFrameLevel(level + 2)
        cooldown:SetSwipeTexture(WHITE_TEXTURE)
        if type(cooldown.SetUseCircularEdge) == "function" then
            cooldown:SetUseCircularEdge(false)
        end
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)
        -- The lure time bar carries the colour, so keep the swipe black.
        cooldown:SetSwipeColor(0, 0, 0, 0.5)

        local barGlow = skin.barGlow
        barGlow:ClearAllPoints()
        barGlow:SetSize(LURE_SQUARE_GLOW_SIZE, LURE_SQUARE_GLOW_SIZE)
        barGlow:SetPoint("CENTER", lureButton, "CENTER")

        hotkey:Hide()

        timer:ClearAllPoints()
        timer:SetPoint("BOTTOM", lureButton, "BOTTOM", 0, 2)
        timer:SetJustifyH("CENTER")

        count:ClearAllPoints()
        count:SetPoint("TOPRIGHT", lureButton, "TOPRIGHT", -2, -2)

        -- The cell time bar sits right under the lure, like the bobber's.
        if timeBar then
            timeBar:ClearAllPoints()
            timeBar:SetPoint("TOPLEFT", lureButton, "BOTTOMLEFT", 0, LURE_SQUARE_BAR_GAP)
            timeBar:SetPoint("TOPRIGHT", lureButton, "BOTTOMRIGHT", 0, LURE_SQUARE_BAR_GAP)
            timeBar:SetHeight(LURE_SQUARE_BAR_HEIGHT)
        end
    end

    if previousGlow ~= nextGlow and previousGlow and previousGlowAnim and previousGlowAnim:IsPlaying() then
        previousGlowAnim:Stop()
        previousGlow:Hide()
        nextGlow:Show()
        nextGlowAnim:Play()
    end
    lureButton.glow = nextGlow
    lureButton.glowAnim = nextGlowAnim

    face:Show()
    icon:Show()
    cooldown:Show()
    skin.overlay:Show()

    local timerText = timer and timer:GetText()
    if type(timerText) == "string" and timerText ~= "" then
        BobberSkins:SyncLureTimer(lureButton, true)
    end
end

-- Shows, sizes and colors the dark pill (ring) or bottom scrim (bar, square)
-- behind the remaining lure time. Called by LureButton.lua on every refresh.
function BobberSkins:SyncLureTimer(lureButton, active)
    local skin = lureButton and lureButton.lureSkin
    if not skin then
        return
    end
    local timerBg = skin.timerBg
    if not timerBg then
        return
    end
    local timer = skin.timer
    local text = timer and timer:GetText()
    if not active or type(text) ~= "string" or text == "" then
        timerBg:Hide()
        return
    end

    local style = skin.style
    timerBg:ClearAllPoints()
    if style == "ring" then
        if skin.timerBgColor then
            skin.timerBgColor:SetColorTexture(palette.windowBg[1], palette.windowBg[2], palette.windowBg[3], 0.82)
        end
        setEdgesShown(skin.timerEdges, true)
        local width = math.max(24, (timer:GetStringWidth() or 0) + 10)
        timerBg:SetSize(width, 16)
        timerBg:SetPoint("LEFT", timer, "LEFT", -5, 0)
    elseif style == "bar" then
        if skin.timerBgColor then
            skin.timerBgColor:SetColorTexture(0, 0, 0, 0.68)
        end
        setEdgesShown(skin.timerEdges, false)
        timerBg:SetHeight(LURE_BAR_SCRIM_HEIGHT)
        timerBg:SetPoint("BOTTOMLEFT", lureButton, "BOTTOMLEFT", BAR_ICON_INSET, BAR_ICON_INSET)
        timerBg:SetPoint("BOTTOMRIGHT", lureButton, "BOTTOMRIGHT", -BAR_ICON_INSET, BAR_ICON_INSET)
    else
        if skin.timerBgColor then
            skin.timerBgColor:SetColorTexture(0, 0, 0, 0.68)
        end
        setEdgesShown(skin.timerEdges, false)
        timerBg:SetHeight(LURE_SQUARE_SCRIM_HEIGHT)
        timerBg:SetPoint("BOTTOMLEFT", lureButton, "BOTTOMLEFT", ICON_INSET, ICON_INSET)
        timerBg:SetPoint("BOTTOMRIGHT", lureButton, "BOTTOMRIGHT", -ICON_INSET, ICON_INSET)
    end
    timerBg:Show()
end
