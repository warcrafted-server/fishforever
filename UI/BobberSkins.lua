local ADDON, ns = ...

ns.UI = ns.UI or {}

local Theme = ns.UI.Theme
local palette = Theme.palette
local L = ns.L

local BobberSkins = {}
ns.UI.BobberSkins = BobberSkins

local SQUARE_SIZE = 44
local RING_SIZE = 52
local RING_ICON_SIZE = 38
local RING_RIM_SIZE = 42
local BAR_WIDTH = 240
local BAR_HEIGHT = 44
local BAR_FACE_SIZE = 36
local BAR_FACE_INSET = 4
local BAR_ICON_INSET = 1
local BAR_MIDDLE_GAP = 8
local BAR_RIGHT_RESERVE = 48
local BAR_MIDDLE_LEFT = BAR_FACE_INSET + BAR_FACE_SIZE + BAR_MIDDLE_GAP
local BAR_CAST_TOP = -21
local BAR_CAST_HEIGHT = 9
local BAR_LURE_TOP = -34
local BAR_LURE_HEIGHT = 4
local BAR_TEXT_TOP = -6
local SQUARE_BAR_HEIGHT = 3
local SQUARE_BAR_GAP = -3
local SQUARE_TEXT_GAP = -9
local SQUARE_HOTKEY_INSET = 3
local ICON_ID = 136245
local ICON_INSET = 1
local FRAME_ATLAS = "UI-HUD-ActionBar-IconFrame"
local FLASH_ATLAS = "UI-HUD-ActionBar-IconFrame-Flash"
local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local SPARK_TEXTURE = "Interface\\CastingBar\\UI-CastingBar-Spark"
local IDLE_TRACK_ALPHA = 0.35
local ACTIVE_TRACK_ALPHA = 0.55
local RING_SWIPE_ALPHA = 0.9
local BAR_SWIPE_ALPHA = 0.75
local SQUARE_SWIPE_ALPHA = 0.55
local LURE_RING_SIZE = 24
local LURE_RING_ICON = 18
local LURE_RING_RIM = 20
local LURE_GLOW_SIZE = 30
local LURE_BAR_SIZE = 36
local LURE_BAR_GLOW_SIZE = LURE_BAR_SIZE + 6
local LURE_SQUARE_SIZE = 28
local LURE_SQUARE_GLOW_SIZE = LURE_SQUARE_SIZE + 6
local LURE_SQUARE_BAR_HEIGHT = 3
local LURE_SQUARE_BAR_GAP = -3
local LURE_GLOW_COLOR = { 1, 0.82, 0.2 }

local function setAtlas(texture, name)
    if type(texture.SetAtlas) ~= "function" then
        return false
    end
    return pcall(texture.SetAtlas, texture, name) == true
end

-- A plain 1px frame built from four textures, used when the atlas is missing
-- and for the thin borders the bar style draws.
local function createBorder(parent, color, alpha)
    local size = (Theme.backdrop and Theme.backdrop.edgeSize) or 1
    local edges = {}
    local sides = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
    for index = 1, #sides do
        local side = sides[index]
        local texture = parent:CreateTexture(nil, "OVERLAY")
        texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
        if side == "TOP" or side == "BOTTOM" then
            texture:SetHeight(size)
            texture:SetPoint(side .. "LEFT", parent, side .. "LEFT", 0, 0)
            texture:SetPoint(side .. "RIGHT", parent, side .. "RIGHT", 0, 0)
        else
            texture:SetWidth(size)
            texture:SetPoint("TOP" .. side, parent, "TOP" .. side, 0, 0)
            texture:SetPoint("BOTTOM" .. side, parent, "BOTTOM" .. side, 0, 0)
        end
        edges[#edges + 1] = texture
    end
    return edges
end

local function createFallbackBorder(parent)
    return createBorder(parent, palette.panelBorder, 1)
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

-- Panel background, border and inner line: bar style only.
local function setPanelShown(skin, shown)
    if skin.panelBg then
        if shown then
            skin.panelBg:Show()
        else
            skin.panelBg:Hide()
        end
    end
    setEdgesShown(skin.panelEdges, shown)
    if skin.panelLine then
        if shown then
            skin.panelLine:Show()
        else
            skin.panelLine:Hide()
        end
    end
end

local function hideBorder(skin)
    if skin.border then
        skin.border:Hide()
    end
    if skin.edges then
        for index = 1, #skin.edges do
            skin.edges[index]:Hide()
        end
    end
end

local function hideBar(skin)
    if skin.bar then
        skin.bar:Hide()
    end
    if skin.barBg then
        skin.barBg:Hide()
    end
    if skin.barEdges then
        for index = 1, #skin.barEdges do
            skin.barEdges[index]:Hide()
        end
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
    if skin.barEdges then
        for index = 1, #skin.barEdges do
            skin.barEdges[index]:Show()
        end
    end
    if skin.barTime then
        skin.barTime:Show()
    end
end

-- A vertical gradient gives the cast bar some depth; older clients fall back
-- to a flat fill.
local function applyBarColor(bar, color)
    local texture = type(bar.GetStatusBarTexture) == "function" and bar:GetStatusBarTexture()
    if texture and type(texture.SetGradient) == "function" and type(CreateColor) == "function" then
        local top = CreateColor(color[1], color[2], color[3], 1)
        local bottom = CreateColor(color[1] * 0.55, color[2] * 0.55, color[3] * 0.55, 1)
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

    -- Ring track: a dark disc behind every other piece, ring style only.
    local track = button:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(CIRCLE)
    track:SetVertexColor(0, 0, 0, ACTIVE_TRACK_ALPHA)
    track:Hide()
    skin.track = track

    -- Bar style: one panel holds the icon, the text row and both bars.
    local panelBg = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    panelBg:SetColorTexture(palette.windowBg[1], palette.windowBg[2], palette.windowBg[3], 0.9)
    panelBg:SetAllPoints(button)
    panelBg:Hide()
    skin.panelBg = panelBg

    skin.panelEdges = createBorder(button, palette.windowBorder, 1)
    setEdgesShown(skin.panelEdges, false)

    local panelLine = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    panelLine:SetColorTexture(1, 1, 1, 0.06)
    panelLine:SetHeight(1)
    panelLine:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    panelLine:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
    panelLine:Hide()
    skin.panelLine = panelLine

    local face = CreateFrame("Frame", nil, button)
    face:SetAllPoints(button)
    face:SetFrameLevel(level + 1)
    skin.face = face

    local icon = face:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON_ID)
    skin.icon = icon
    button.icon = icon

    -- Gold rim behind the icon while the ring style is active.
    local rim = face:CreateTexture(nil, "ARTWORK", nil, -1)
    rim:SetTexture(CIRCLE)
    rim:SetVertexColor(palette.primaryBorder[1], palette.primaryBorder[2], palette.primaryBorder[3], 1)
    rim:Hide()
    skin.rim = rim

    if type(face.CreateMaskTexture) == "function" then
        local mask = face:CreateMaskTexture()
        if mask then
            mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            skin.iconMask = mask
        end
    end

    local border = face:CreateTexture(nil, "OVERLAY")
    if setAtlas(border, FRAME_ATLAS) then
        border:SetAllPoints(face)
        skin.border = border
    else
        border:Hide()
        skin.edges = createFallbackBorder(face)
    end

    -- Thin border the bar style uses instead of the action-button atlas.
    skin.faceEdges = createBorder(face, palette.primaryBorder, 0.9)
    setEdgesShown(skin.faceEdges, false)

    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cooldown:SetFrameLevel(level + 2)
    cooldown:SetDrawEdge(true)
    cooldown:SetReverse(true)
    cooldown:SetHideCountdownNumbers(false)
    skin.cooldown = cooldown
    button.cooldown = cooldown

    -- Bar style: a status bar to the right of a square icon, hidden in the rest.
    local bar = CreateFrame("StatusBar", nil, button)
    bar:SetFrameLevel(level + 1)
    bar:SetStatusBarTexture(WHITE_TEXTURE)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetHeight(BAR_CAST_HEIGHT)
    bar:Hide()
    skin.bar = bar

    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetColorTexture(0, 0, 0, 0.55)
    barBg:SetAllPoints(bar)
    barBg:Hide()
    skin.barBg = barBg

    skin.barEdges = createFallbackBorder(bar)
    setEdgesShown(skin.barEdges, false)

    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture(SPARK_TEXTURE)
    spark:SetBlendMode("ADD")
    spark:SetSize(12, 22)
    spark:Hide()
    skin.spark = spark

    -- Hotkey, status, flash and highlight sit above the swipe.
    local overlay = CreateFrame("Frame", nil, button)
    overlay:SetAllPoints(button)
    overlay:SetFrameLevel(level + 3)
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
    Theme:SetFont(hotkey, "NumberFontNormalSmallGray", "small")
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
    Theme:SetFont(barTime, "GameFontHighlightSmall", "small")
    barTime:SetJustifyH("RIGHT")
    barTime:Hide()
    skin.barTime = barTime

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
    -- Panel pieces are bar only; the thin face border follows bar and square.
    setPanelShown(skin, barStyle)
    setEdgesShown(skin.faceEdges, style ~= "ring")
    if skin.spark then
        skin.spark:Hide()
    end

    local face = skin.face
    local icon = skin.icon
    local cooldown = skin.cooldown
    local hotkey = skin.hotkey
    local status = skin.status
    local level = skin.baseLevel

    if style == "ring" then
        button:SetSize(RING_SIZE, RING_SIZE)

        local track = skin.track
        track:ClearAllPoints()
        track:SetAllPoints(button)
        track:SetVertexColor(0, 0, 0,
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

        local rim = skin.rim
        rim:ClearAllPoints()
        rim:SetSize(RING_RIM_SIZE, RING_RIM_SIZE)
        rim:SetPoint("CENTER", face, "CENTER")
        rim:Show()
        hideBorder(skin)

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
        local hotkeyCfg = ns.db and ns.db.settings and ns.db.settings.button
        if not (hotkeyCfg and hotkeyCfg.hotkey == false) then
            hotkey:Show()
        else
            hotkey:Hide()
        end

        status:ClearAllPoints()
        status:SetPoint("TOP", button, "BOTTOM", 0, -4)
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

        skin.track:Hide()
        cooldown:SetAlpha(0)

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetSize(BAR_FACE_SIZE, BAR_FACE_SIZE)
        face:SetPoint("LEFT", button, "LEFT", BAR_FACE_INSET, 0)

        skin.rim:Hide()
        hideBorder(skin)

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

        skin.track:Hide()

        cooldown:ClearAllPoints()
        cooldown:SetPoint("TOPLEFT", face, "TOPLEFT", ICON_INSET, -ICON_INSET)
        cooldown:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -ICON_INSET, ICON_INSET)
        cooldown:SetFrameLevel(level + 2)
        cooldown:SetSwipeTexture(WHITE_TEXTURE)
        if type(cooldown.SetUseCircularEdge) == "function" then
            cooldown:SetUseCircularEdge(false)
        end
        cooldown:SetDrawEdge(true)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetSwipeColor(0, 0, 0, SQUARE_SWIPE_ALPHA)
        cooldown:SetAlpha(1)

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetAllPoints(button)

        skin.rim:Hide()
        hideBorder(skin)
        setEdgesShown(skin.faceEdges, true)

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

        hotkey:ClearAllPoints()
        hotkey:SetPoint("TOPLEFT", button, "TOPLEFT", SQUARE_HOTKEY_INSET, -SQUARE_HOTKEY_INSET)
        hotkey:SetJustifyH("LEFT")
        hotkey:SetAlpha(1)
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
        bar:Show()
        if skin.barBg then
            skin.barBg:Show()
        end
        setEdgesShown(skin.barEdges, false)
        if skin.spark then
            skin.spark:Hide()
        end
        if skin.barTime then
            skin.barTime:Hide()
        end

        local flash = skin.squareFlash
        flash:ClearAllPoints()
        flash:SetAllPoints(face)
        flash:Hide()
        skin.flash:Hide()
        skin.circleFlash:Hide()

        local highlight = skin.squareHighlight
        highlight:ClearAllPoints()
        highlight:SetAllPoints(face)
        highlight:Hide()
        skin.highlight:Hide()
        skin.circleHighlight:Hide()
    end

    face:Show()
    icon:Show()
    cooldown:Show()
    skin.overlay:Show()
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

    if skin.track and skin.style == "ring" then
        local alpha = phase == "idle" and IDLE_TRACK_ALPHA or ACTIVE_TRACK_ALPHA
        skin.track:SetVertexColor(0, 0, 0, alpha)
    end

    if skin.cooldown and color then
        if skin.style == "ring" then
            skin.cooldown:SetSwipeColor(color[1], color[2], color[3], RING_SWIPE_ALPHA)
        elseif skin.style == "bar" then
            skin.cooldown:SetSwipeColor(color[1], color[2], color[3], BAR_SWIPE_ALPHA)
        end
    end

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

    local track = lureButton:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(CIRCLE)
    track:SetVertexColor(0, 0, 0, ACTIVE_TRACK_ALPHA)
    track:Hide()
    skin.track = track

    -- Ring reminder glow: a round halo behind the icon.
    local ringGlow = lureButton:CreateTexture(nil, "BACKGROUND", nil, -1)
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
    local barGlow = lureButton:CreateTexture(nil, "BACKGROUND", nil, -1)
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

    local icon = face:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON_ID)
    skin.icon = icon
    lureButton.icon = icon

    local rim = face:CreateTexture(nil, "ARTWORK", nil, -1)
    rim:SetTexture(CIRCLE)
    rim:SetVertexColor(palette.primaryBorder[1], palette.primaryBorder[2], palette.primaryBorder[3], 1)
    rim:Hide()
    skin.rim = rim

    if type(face.CreateMaskTexture) == "function" then
        local mask = face:CreateMaskTexture()
        if mask then
            mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            skin.iconMask = mask
        end
    end

    local border = face:CreateTexture(nil, "OVERLAY")
    if setAtlas(border, FRAME_ATLAS) then
        border:SetAllPoints(face)
        skin.border = border
    else
        border:Hide()
        skin.edges = createFallbackBorder(face)
    end

    -- Thin border the bar style uses instead of the action-button atlas.
    skin.cellEdges = createBorder(face, palette.primaryBorder, 0.9)
    setEdgesShown(skin.cellEdges, false)

    local cooldown = CreateFrame("Cooldown", nil, lureButton, "CooldownFrameTemplate")
    cooldown:SetFrameLevel(level + 2)
    cooldown:SetReverse(true)
    cooldown:SetHideCountdownNumbers(true)
    skin.cooldown = cooldown
    lureButton.cooldown = cooldown

    -- Thin lure timer: inside the bobber panel in bar style, under the lure
    -- cell in square style.
    local timeBar = CreateFrame("StatusBar", nil, lureButton)
    timeBar:SetFrameLevel(level + 1)
    timeBar:SetStatusBarTexture(WHITE_TEXTURE)
    timeBar:SetMinMaxValues(0, 1)
    timeBar:SetValue(0)
    timeBar:SetHeight(BAR_LURE_HEIGHT)
    timeBar:SetStatusBarColor(palette.sectionLabel[1], palette.sectionLabel[2], palette.sectionLabel[3])
    timeBar:Hide()
    skin.timeBar = timeBar
    lureButton.timeBar = timeBar

    local timeBarBg = timeBar:CreateTexture(nil, "BACKGROUND")
    timeBarBg:SetColorTexture(0, 0, 0, 0.55)
    timeBarBg:SetAllPoints(timeBar)
    skin.timeBarBg = timeBarBg

    local overlay = CreateFrame("Frame", nil, lureButton)
    overlay:SetAllPoints(lureButton)
    overlay:SetFrameLevel(level + 3)
    skin.overlay = overlay

    local count = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(count, "NumberFontNormalSmall", "small")
    count:SetJustifyH("RIGHT")
    skin.count = count
    lureButton.Count = count

    local timer = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(timer, "GameFontHighlightSmallOutline", "small", "OUTLINE")
    timer:SetJustifyH("CENTER")
    skin.timer = timer
    lureButton.timerText = timer

    local hotkey = overlay:CreateFontString(nil, "OVERLAY")
    Theme:SetFont(hotkey, "NumberFontNormalSmallGray", "small")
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
    local barStyle = style == "bar"
    -- Thin cell border and lure bar belong to the bar and square skins.
    setEdgesShown(skin.cellEdges, style ~= "ring")
    if timeBar then
        timeBar:Hide()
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
        lureButton:SetPoint("CENTER", bobberButton, "CENTER", 36, -26)

        skin.track:ClearAllPoints()
        skin.track:SetAllPoints(lureButton)
        skin.track:SetVertexColor(0, 0, 0, ACTIVE_TRACK_ALPHA)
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

        local rim = skin.rim
        rim:ClearAllPoints()
        rim:SetSize(LURE_RING_RIM, LURE_RING_RIM)
        rim:SetPoint("CENTER", face, "CENTER")
        rim:Show()
        hideBorder(skin)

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
        timer:SetPoint("LEFT", lureButton, "RIGHT", 1, 0)
        timer:SetJustifyH("LEFT")

        count:ClearAllPoints()
        count:SetPoint("BOTTOMRIGHT", lureButton, "BOTTOMRIGHT", -1, 1)
    elseif style == "bar" then
        lureButton:SetSize(LURE_BAR_SIZE, LURE_BAR_SIZE)
        lureButton:ClearAllPoints()
        lureButton:SetPoint("RIGHT", bobberButton, "RIGHT", -4, 0)

        skin.track:Hide()
        skin.rim:Hide()
        hideBorder(skin)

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
        cooldown:SetSwipeColor(0, 0, 0, 0.6)

        local barGlow = skin.barGlow
        barGlow:ClearAllPoints()
        barGlow:SetSize(LURE_BAR_GLOW_SIZE, LURE_BAR_GLOW_SIZE)
        barGlow:SetPoint("CENTER", lureButton, "CENTER")

        hotkey:Hide()

        timer:ClearAllPoints()
        timer:SetPoint("BOTTOM", lureButton, "BOTTOM", 0, 2)
        timer:SetJustifyH("CENTER")

        count:ClearAllPoints()
        count:SetPoint("TOPRIGHT", lureButton, "TOPRIGHT", -2, -2)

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
        lureButton:SetPoint("BOTTOMLEFT", bobberButton, "BOTTOMRIGHT", 4, 0)

        skin.track:Hide()
        skin.rim:Hide()
        hideBorder(skin)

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
        cooldown:SetDrawEdge(true)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)
        -- The lure time bar carries the colour, so keep the swipe black.
        cooldown:SetSwipeColor(0, 0, 0, 0.6)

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
end
