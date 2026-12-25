local ADDON, ns = ...

ns.UI = ns.UI or {}

local Theme = ns.UI.Theme
local palette = Theme.palette
local L = ns.L

local BobberSkins = {}
ns.UI.BobberSkins = BobberSkins

-- Art is resolved from the real addon folder, so a dev copy installed under a
-- different folder name finds its own Media/.
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local GLOW_RADIAL = MEDIA .. "glow-radial.tga"
local GLOW_RECT = MEDIA .. "glow-rect.tga"
local RING_MASK = MEDIA .. "ring-mask.tga"
local RING_TRACK = MEDIA .. "ring-track.tga"
local RING_SWIPE = MEDIA .. "ring-swipe.tga"
local RING_FRAME = MEDIA .. "ring-frame.tga"
local LURE_RING_FRAME = MEDIA .. "lure-ring-frame.tga"
local RING_BRIDGE = MEDIA .. "ring-bridge.tga"
local PILL_LEFT = MEDIA .. "pill-left.tga"
local PILL_MID = MEDIA .. "pill-mid.tga"
local PILL_RIGHT = MEDIA .. "pill-right.tga"
local PANEL_LEFT = MEDIA .. "bar-panel-left.tga"
local PANEL_MID = MEDIA .. "bar-panel-mid.tga"
local PANEL_RIGHT = MEDIA .. "bar-panel-right.tga"
local SLOT_FRAME = MEDIA .. "slot-frame.tga"
local BAR_TRACK = MEDIA .. "bar-track.tga"
local BAR_FILL = MEDIA .. "bar-fill.tga"
local SCRIM_BOTTOM = MEDIA .. "scrim-bottom.tga"

local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local CIRCLE_MASK_ATLAS = "CircleMaskScalable"
local CIRCLE_MASK_TEXTURE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local SPARK_TEXTURE = "Interface\\CastingBar\\UI-CastingBar-Spark"
local ICON_ID = 136245
local BITE_ICON = "Interface\\Icons\\INV_Misc_Fish_02"
local BITE_PULSE = 9 -- radians per second

-- Ring style: 68x68 compass medallion.
local RING_SIZE = 68
local RING_ICON_SIZE = 40
local RING_GLOW_SIZE = 108
local RING_SHADOW_SIZE = 84
local RING_TRACK_IDLE_ALPHA = 0.70
local RING_TRACK_ACTIVE_ALPHA = 0.95
local RING_SWIPE_ALPHA = 0.95

-- Bar style: rounded metallic HUD panel.
local BAR_WIDTH = 268
local BAR_HEIGHT = 54
local BAR_PANEL_CAP = 30
local BAR_PANEL_BLEED = 4
local BAR_CELL_SIZE = 40
local BAR_CELL_INSET = 7
local BAR_ICON_INSET = 4
local BAR_MIDDLE_INSET = BAR_CELL_INSET + BAR_CELL_SIZE + BAR_CELL_INSET
local BAR_TEXT_TOP = -8
local BAR_CAST_TOP = -24
local BAR_CAST_HEIGHT = 10
local BAR_LURE_TOP = -39
local BAR_LURE_HEIGHT = 6
local BAR_SWIPE_ALPHA = 0.48
local BAR_SCRIM_HEIGHT = 14
local BAR_SCRIM_INSET = 4

-- Square style: beveled jewel.
local SQUARE_SIZE = 50
local SQUARE_ICON_INSET = 5
local SQUARE_GLOW_SIZE = 76
local SQUARE_SHADOW_SIZE = 58
local SQUARE_BAR_GAP = -4
local SQUARE_BAR_HEIGHT = 6
local SQUARE_BAR_INSET = 1
local SQUARE_STATUS_GAP = -14
local SQUARE_HOTKEY_X = 5
local SQUARE_HOTKEY_Y = -4
local SQUARE_SWIPE_ALPHA = 0.45

-- Ring lure satellite.
local LURE_RING_SIZE = 36
local LURE_RING_ICON = 21
local LURE_RING_GLOW = 54
local LURE_RING_SHADOW = 44
local LURE_RING_BRIDGE_HEIGHT = 16
local LURE_RING_TIMER_GAP = -4
local LURE_TIMER_PILL_HEIGHT = 16

-- Bar and square lure cells.
local LURE_CELL_SIZE = 40
local LURE_CELL_ICON_INSET = 4
local LURE_CELL_GLOW = 46
local LURE_SQUARE_SIZE = 36
local LURE_SQUARE_GLOW = 50
local LURE_SQUARE_SHADOW = 46
local LURE_SQUARE_BRIDGE_HEIGHT = 12
local LURE_SQUARE_OFFSET_X = 10
local LURE_SQUARE_BAR_GAP = -4
local LURE_SQUARE_BAR_HEIGHT = 6
local LURE_SQUARE_BAR_INSET = 1
local LURE_SQUARE_SCRIM_HEIGHT = 13
local LURE_SQUARE_SCRIM_INSET = 4
local LURE_SQUARE_SWIPE_ALPHA = 0.48

local STATUS_PILL_HEIGHT = 22
local HOTKEY_PILL_HEIGHT = 15

local LURE_GLOW_COLOR = { 1, 0.82, 0.2 }
local SHADOW_COLOR = { 0, 0, 0, 0.55 }
local BAR_TIME_COLOR = { 0xf5 / 255, 0xeb / 255, 0xd6 / 255 }

local function setShown(region, shown)
    if not region then
        return
    end
    if shown then
        region:Show()
    else
        region:Hide()
    end
end

local function setColor(texture, color, alpha)
    if texture and color then
        texture:SetVertexColor(color[1], color[2], color[3], alpha or 1)
    end
end

-- Pixel snapping makes thin bevels vanish at fractional scales, which is what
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

local function setSwipeColor(cooldown, r, g, b, a)
    if cooldown and type(cooldown.SetSwipeColor) == "function" then
        pcall(cooldown.SetSwipeColor, cooldown, r, g, b, a)
    end
end

local function setCircularEdge(cooldown, circular)
    if cooldown and type(cooldown.SetUseCircularEdge) == "function" then
        pcall(cooldown.SetUseCircularEdge, cooldown, circular and true or false)
    end
end

-- 3-slice capsule pill: left and right caps are half the pill height wide, the
-- mid slice fills the rest.
local function addPillTextures(frame)
    local left = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    left:SetTexture(PILL_LEFT)
    local mid = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    mid:SetTexture(PILL_MID)
    local right = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    right:SetTexture(PILL_RIGHT)
    disablePixelSnap(left)
    disablePixelSnap(mid)
    disablePixelSnap(right)
    frame.pillLeft, frame.pillMid, frame.pillRight = left, mid, right
end

local function layoutPill(frame, width, height)
    local left, mid, right = frame.pillLeft, frame.pillMid, frame.pillRight
    if not left then
        return
    end
    local cap = math.floor(height * 0.5)
    frame:SetSize(width, height)
    left:ClearAllPoints()
    left:SetSize(cap, height)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    right:ClearAllPoints()
    right:SetSize(cap, height)
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    mid:ClearAllPoints()
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
end

local function setPillShown(frame, shown)
    if not frame then
        return
    end
    setShown(frame.pillLeft, shown)
    setShown(frame.pillMid, shown)
    setShown(frame.pillRight, shown)
end

-- Panel slices for the bar style: the outer caps keep the baked soft shadow.
local function setPanelShown(skin, shown)
    setShown(skin.panelLeft, shown)
    setShown(skin.panelMid, shown)
    setShown(skin.panelRight, shown)
end

local function layoutPanel(skin)
    local left, mid, right = skin.panelLeft, skin.panelMid, skin.panelRight
    local button = skin.button
    if not (left and mid and right and button) then
        return
    end
    left:ClearAllPoints()
    left:SetPoint("TOPLEFT", button, "TOPLEFT", -BAR_PANEL_BLEED, BAR_PANEL_BLEED)
    left:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", -BAR_PANEL_BLEED, -BAR_PANEL_BLEED)
    left:SetWidth(BAR_PANEL_CAP)
    right:ClearAllPoints()
    right:SetPoint("TOPRIGHT", button, "TOPRIGHT", BAR_PANEL_BLEED, BAR_PANEL_BLEED)
    right:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", BAR_PANEL_BLEED, -BAR_PANEL_BLEED)
    right:SetWidth(BAR_PANEL_CAP)
    mid:ClearAllPoints()
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
end

-- A vertical gradient gives the glossy bar fill some depth; older clients fall
-- back to a flat tint.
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
    mask:SetTexture(CIRCLE_MASK_TEXTURE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
end

-- The ring mask is a crisp anti-aliased disc; fall back to the client mask.
local function setRingMask(mask)
    if not mask then
        return
    end
    if type(mask.SetTexture) == "function" then
        local ok = pcall(mask.SetTexture, mask, RING_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        if ok then
            return
        end
    end
    setCircleMask(mask)
end

local function hasStatusText(skin)
    local status = skin.status
    if not status or not status:IsShown() then
        return false
    end
    local text = status:GetText()
    return type(text) == "string" and text ~= ""
end

-- Rounded 3-slice pill behind the floating status text so it stays readable
-- over water and snow; the bar style shows the status inside its panel.
local function syncStatusPill(skin)
    local pill = skin.statusBg
    if not pill then
        return
    end
    if skin.style == "bar" or not hasStatusText(skin) then
        pill:Hide()
        return
    end
    local width = math.max(56, (skin.status:GetStringWidth() or 0) + 20)
    layoutPill(pill, width, STATUS_PILL_HEIGHT)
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
    local width = math.max(20, (hotkey:GetStringWidth() or 0) + 10)
    layoutPill(pill, width, HOTKEY_PILL_HEIGHT)
    pill:Show()
end

-- Each style lights its own glow texture, so the flash keeps the same look.
local function activeFlash(skin)
    if skin.style == "ring" then
        return skin.circleFlash
    end
    if skin.style == "square" then
        return skin.squareFlash
    end
    return skin.flash
end

local function syncAmbientGlow(skin, phase, color)
    local glow = skin.glow
    if not glow then
        return
    end
    if phase == "bite" then
        setColor(glow, palette.bite, 1)
        glow:Show()
        return
    end
    if skin.style == "ring" then
        if phase == "fishing" then
            setColor(glow, color or palette.title, 0.36)
        elseif phase == "caught" then
            setColor(glow, palette.ok, 0.50)
        elseif phase == "escaped" then
            setColor(glow, palette.missing, 0.50)
        else
            setColor(glow, palette.title, 0.16)
        end
        glow:Show()
    elseif skin.style == "bar" then
        if phase == "fishing" then
            setColor(glow, color or palette.title, 0.22)
            glow:Show()
        elseif phase == "caught" then
            setColor(glow, palette.ok, 0.35)
            glow:Show()
        elseif phase == "escaped" then
            setColor(glow, palette.missing, 0.35)
            glow:Show()
        else
            glow:Hide()
        end
    else
        if phase == "fishing" then
            setColor(glow, color or palette.title, 0.30)
        elseif phase == "caught" then
            setColor(glow, palette.ok, 0.45)
        elseif phase == "escaped" then
            setColor(glow, palette.missing, 0.45)
        else
            setColor(glow, palette.title, 0.14)
        end
        glow:Show()
    end
end

-- Build is called once. OnEnter/OnLeave must already be set on the button:
-- the skin hooks them to drive its own mouseover highlight.
function BobberSkins:Build(button)
    if button.skin then
        return button.skin
    end

    local level = button:GetFrameLevel() or 1
    local skin = { flashToken = 0, phase = "idle", baseLevel = level, button = button }

    -- Soft drop shadow shared by every style.
    local shadow = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetTexture(GLOW_RECT)
    shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
    shadow:Hide()
    skin.shadow = shadow

    -- Ambient glow behind the whole button.
    local glow = button:CreateTexture(nil, "BACKGROUND", nil, -7)
    glow:SetTexture(GLOW_RADIAL)
    glow:SetBlendMode("ADD")
    glow:Hide()
    skin.glow = glow

    -- Bar style: 3-slice metallic panel with its shadow baked into the caps.
    local panelLeft = button:CreateTexture(nil, "BACKGROUND", nil, -6)
    panelLeft:SetTexture(PANEL_LEFT)
    disablePixelSnap(panelLeft)
    local panelMid = button:CreateTexture(nil, "BACKGROUND", nil, -6)
    panelMid:SetTexture(PANEL_MID)
    disablePixelSnap(panelMid)
    local panelRight = button:CreateTexture(nil, "BACKGROUND", nil, -6)
    panelRight:SetTexture(PANEL_RIGHT)
    disablePixelSnap(panelRight)
    skin.panelLeft, skin.panelMid, skin.panelRight = panelLeft, panelMid, panelRight
    setPanelShown(skin, false)

    -- Ring style: recessed compass channel.
    local track = button:CreateTexture(nil, "BACKGROUND", nil, -2)
    track:SetTexture(RING_TRACK)
    disablePixelSnap(track)
    track:Hide()
    skin.track = track

    local face = CreateFrame("Frame", nil, button)
    face:SetAllPoints(button)
    face:SetFrameLevel(level + 1)
    face:Hide()
    skin.face = face

    -- Ring bezel or icon slot frame, depending on the style.
    local bezel = face:CreateTexture(nil, "OVERLAY", nil, 1)
    bezel:SetTexture(SLOT_FRAME)
    bezel:Hide()
    skin.bezel = bezel

    local icon = face:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON_ID)
    skin.icon = icon
    button.icon = icon

    if type(face.CreateMaskTexture) == "function" then
        local mask = face:CreateMaskTexture()
        if mask then
            setRingMask(mask)
            skin.iconMask = mask
        end
    end

    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cooldown:SetFrameLevel(level + 2)
    cooldown:SetDrawEdge(false)
    cooldown:SetReverse(true)
    cooldown:SetHideCountdownNumbers(true)
    skin.cooldown = cooldown
    button.cooldown = cooldown

    -- Bar and square cast bar; hidden in ring style.
    local bar = CreateFrame("StatusBar", nil, button)
    bar:SetFrameLevel(level + 1)
    setBarTexture(bar, BAR_FILL)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetHeight(BAR_CAST_HEIGHT)
    bar:Hide()
    skin.bar = bar

    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetTexture(BAR_TRACK)
    barBg:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    barBg:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    skin.barBg = barBg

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
    flash:SetTexture(GLOW_RECT)
    flash:SetBlendMode("ADD")
    flash:Hide()
    skin.flash = flash
    button.Flash = flash

    local circleFlash = overlay:CreateTexture(nil, "OVERLAY")
    circleFlash:SetTexture(GLOW_RADIAL)
    circleFlash:SetBlendMode("ADD")
    circleFlash:Hide()
    skin.circleFlash = circleFlash

    local highlight = overlay:CreateTexture(nil, "OVERLAY", nil, 5)
    highlight:SetTexture(GLOW_RECT)
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(0.5)
    highlight:Hide()
    skin.highlight = highlight

    local circleHighlight = overlay:CreateTexture(nil, "OVERLAY", nil, 5)
    circleHighlight:SetTexture(RING_MASK)
    circleHighlight:SetBlendMode("ADD")
    circleHighlight:SetVertexColor(1, 1, 1, 0.3)
    circleHighlight:Hide()
    skin.circleHighlight = circleHighlight

    local squareHighlight = overlay:CreateTexture(nil, "OVERLAY", nil, 5)
    squareHighlight:SetTexture(GLOW_RECT)
    squareHighlight:SetBlendMode("ADD")
    squareHighlight:SetAlpha(0.35)
    squareHighlight:Hide()
    skin.squareHighlight = squareHighlight

    local squareFlash = overlay:CreateTexture(nil, "OVERLAY")
    squareFlash:SetTexture(GLOW_RECT)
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
    addPillTextures(statusBg)
    statusBg:Hide()
    skin.statusBg = statusBg

    local hotkeyBg = CreateFrame("Frame", nil, button)
    hotkeyBg:SetFrameLevel(level + 3)
    addPillTextures(hotkeyBg)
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

    local face = skin.face
    local icon = skin.icon
    local cooldown = skin.cooldown
    local hotkey = skin.hotkey
    local status = skin.status
    local shadow = skin.shadow
    local level = skin.baseLevel
    local bezel = skin.bezel

    -- Panel art only exists in bar style.
    setPanelShown(skin, style == "bar")
    if style == "bar" then
        layoutPanel(skin)
    end

    if style == "ring" then
        button:SetSize(RING_SIZE, RING_SIZE)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(GLOW_RADIAL)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetSize(RING_SHADOW_SIZE, RING_SHADOW_SIZE)
            shadow:SetPoint("CENTER", button, "CENTER")
            shadow:Show()
        end

        local glow = skin.glow
        glow:ClearAllPoints()
        glow:SetTexture(GLOW_RADIAL)
        glow:SetSize(RING_GLOW_SIZE, RING_GLOW_SIZE)
        glow:SetPoint("CENTER", button, "CENTER")
        glow:Show()

        local track = skin.track
        track:ClearAllPoints()
        track:SetTexture(RING_TRACK)
        track:SetAllPoints(button)
        track:SetVertexColor(1, 1, 1, RING_TRACK_IDLE_ALPHA)
        track:Show()

        cooldown:ClearAllPoints()
        cooldown:SetAllPoints(button)
        cooldown:SetFrameLevel(level + 1)
        cooldown:SetSwipeTexture(RING_SWIPE)
        setCircularEdge(cooldown, true)
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)
        setSwipeColor(cooldown, palette.title[1], palette.title[2], palette.title[3], RING_SWIPE_ALPHA)

        face:SetFrameLevel(level + 2)
        face:ClearAllPoints()
        face:SetAllPoints(button)

        bezel:ClearAllPoints()
        bezel:SetTexture(RING_FRAME)
        bezel:SetAllPoints(face)
        bezel:SetVertexColor(1, 1, 1, 1)
        bezel:Show()

        icon:ClearAllPoints()
        icon:SetSize(RING_ICON_SIZE, RING_ICON_SIZE)
        icon:SetPoint("CENTER", face, "CENTER")
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetDrawLayer("ARTWORK", 0)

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
        hotkey:SetPoint("BOTTOM", face, "BOTTOM", 0, 1)
        hotkey:SetJustifyH("CENTER")
        hotkey:SetAlpha(1)
        hotkey:SetTextColor(palette.text[1], palette.text[2], palette.text[3])
        local hotkeyCfg = ns.db and ns.db.settings and ns.db.settings.button
        if not (hotkeyCfg and hotkeyCfg.hotkey == false) then
            hotkey:Show()
        else
            hotkey:Hide()
        end

        local pill = skin.statusBg
        pill:ClearAllPoints()
        pill:SetPoint("TOP", button, "BOTTOM", 0, -6)
        status:ClearAllPoints()
        status:SetPoint("CENTER", pill, "CENTER")
        status:SetJustifyH("CENTER")

        local hotkeyPill = skin.hotkeyBg
        hotkeyPill:ClearAllPoints()
        hotkeyPill:SetPoint("CENTER", hotkey, "CENTER")

        -- The thin cast bar and its panel stay off in this style.
        setShown(skin.bar, false)
        setShown(skin.barBg, false)
        setShown(skin.barTime, false)
        setShown(skin.spark, false)

        local flash = skin.circleFlash
        flash:ClearAllPoints()
        flash:SetTexture(GLOW_RADIAL)
        flash:SetAllPoints(button)
        flash:Hide()
        skin.flash:Hide()
        skin.squareFlash:Hide()

        local highlight = skin.circleHighlight
        highlight:ClearAllPoints()
        highlight:SetTexture(RING_MASK)
        highlight:SetAllPoints(icon)
        highlight:Hide()
        skin.highlight:Hide()
        skin.squareHighlight:Hide()
    elseif style == "bar" then
        button:SetSize(BAR_WIDTH, BAR_HEIGHT)

        -- The panel art already carries a soft shadow.
        setShown(shadow, false)

        local glow = skin.glow
        glow:ClearAllPoints()
        glow:SetTexture(GLOW_RECT)
        glow:SetPoint("TOPLEFT", button, "TOPLEFT", -8, 8)
        glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 8, -8)
        glow:Hide()

        setShown(skin.track, false)

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetSize(BAR_CELL_SIZE, BAR_CELL_SIZE)
        face:SetPoint("LEFT", button, "LEFT", BAR_CELL_INSET, 0)

        bezel:ClearAllPoints()
        bezel:SetTexture(SLOT_FRAME)
        bezel:SetAllPoints(face)
        bezel:SetVertexColor(1, 1, 1, 1)
        bezel:Show()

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

        -- The cast bar in the middle carries the progress, so no swipe here.
        cooldown:SetFrameLevel(level + 2)
        cooldown:SetAlpha(0)

        -- The status line already names the key.
        hotkey:ClearAllPoints()
        hotkey:Hide()
        hotkey:SetAlpha(0)

        local bar = skin.bar
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", button, "TOPLEFT", BAR_MIDDLE_INSET, BAR_CAST_TOP)
        bar:SetPoint("TOPRIGHT", button, "TOPRIGHT", -BAR_MIDDLE_INSET, BAR_CAST_TOP)
        bar:SetHeight(BAR_CAST_HEIGHT)
        bar:Show()
        setShown(skin.barBg, true)

        local spark = skin.spark
        local fill = type(bar.GetStatusBarTexture) == "function" and bar:GetStatusBarTexture()
        if spark and fill then
            spark:ClearAllPoints()
            spark:SetPoint("CENTER", fill, "RIGHT", 0, 0)
        end

        local barTime = skin.barTime
        barTime:ClearAllPoints()
        barTime:SetPoint("TOPRIGHT", button, "TOPRIGHT", -BAR_MIDDLE_INSET, BAR_TEXT_TOP)
        barTime:SetJustifyH("RIGHT")
        barTime:SetTextColor(BAR_TIME_COLOR[1], BAR_TIME_COLOR[2], BAR_TIME_COLOR[3])
        barTime:Show()

        status:ClearAllPoints()
        status:SetPoint("TOPLEFT", button, "TOPLEFT", BAR_MIDDLE_INSET, BAR_TEXT_TOP)
        status:SetPoint("TOPRIGHT", barTime, "TOPLEFT", -4, 0)
        status:SetJustifyH("LEFT")

        local flash = skin.flash
        flash:ClearAllPoints()
        flash:SetTexture(GLOW_RECT)
        flash:SetAllPoints(face)
        flash:Hide()
        skin.circleFlash:Hide()
        skin.squareFlash:Hide()

        local highlight = skin.highlight
        highlight:ClearAllPoints()
        highlight:SetTexture(GLOW_RECT)
        highlight:SetAllPoints(face)
        highlight:Hide()
        skin.circleHighlight:Hide()
        skin.squareHighlight:Hide()
    else
        button:SetSize(SQUARE_SIZE, SQUARE_SIZE)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(GLOW_RECT)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetSize(SQUARE_SHADOW_SIZE, SQUARE_SHADOW_SIZE)
            shadow:SetPoint("CENTER", button, "CENTER")
            shadow:Show()
        end

        local glow = skin.glow
        glow:ClearAllPoints()
        glow:SetTexture(GLOW_RECT)
        glow:SetSize(SQUARE_GLOW_SIZE, SQUARE_GLOW_SIZE)
        glow:SetPoint("CENTER", button, "CENTER")
        glow:Show()

        setShown(skin.track, false)

        cooldown:ClearAllPoints()
        cooldown:SetPoint("TOPLEFT", face, "TOPLEFT", SQUARE_ICON_INSET, -SQUARE_ICON_INSET)
        cooldown:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -SQUARE_ICON_INSET, SQUARE_ICON_INSET)
        cooldown:SetFrameLevel(level + 2)
        cooldown:SetSwipeTexture(WHITE_TEXTURE)
        setCircularEdge(cooldown, false)
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)
        setSwipeColor(cooldown, 0, 0, 0, SQUARE_SWIPE_ALPHA)

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetAllPoints(button)

        bezel:ClearAllPoints()
        bezel:SetTexture(SLOT_FRAME)
        bezel:SetAllPoints(face)
        bezel:SetVertexColor(1, 1, 1, 1)
        bezel:Show()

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
        hotkey:SetTextColor(BAR_TIME_COLOR[1], BAR_TIME_COLOR[2], BAR_TIME_COLOR[3])
        local hotkeyCfg = ns.db and ns.db.settings and ns.db.settings.button
        if not (hotkeyCfg and hotkeyCfg.hotkey == false) then
            hotkey:Show()
        else
            hotkey:Hide()
        end

        local pill = skin.statusBg
        pill:ClearAllPoints()
        pill:SetPoint("TOP", button, "BOTTOM", 0, SQUARE_STATUS_GAP)
        status:ClearAllPoints()
        status:SetPoint("CENTER", pill, "CENTER")
        status:SetJustifyH("CENTER")

        -- The thin bar sits right under the cell.
        local bar = skin.bar
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", button, "BOTTOMLEFT", SQUARE_BAR_INSET, SQUARE_BAR_GAP)
        bar:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", -SQUARE_BAR_INSET, SQUARE_BAR_GAP)
        bar:SetHeight(SQUARE_BAR_HEIGHT)
        bar:Show()
        setShown(skin.barBg, true)
        setShown(skin.barTime, false)
        setShown(skin.spark, false)

        local flash = skin.squareFlash
        flash:ClearAllPoints()
        flash:SetTexture(GLOW_RECT)
        flash:SetPoint("TOPLEFT", face, "TOPLEFT", SQUARE_ICON_INSET, -SQUARE_ICON_INSET)
        flash:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -SQUARE_ICON_INSET, SQUARE_ICON_INSET)
        flash:Hide()
        skin.flash:Hide()
        skin.circleFlash:Hide()

        local highlight = skin.squareHighlight
        highlight:ClearAllPoints()
        highlight:SetTexture(GLOW_RECT)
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

-- A bite must be seen from the corner of the eye: another icon, another color
-- and a strong pulse until the line comes in.
local function syncBite(skin, biting)
    local texture = activeFlash(skin)
    if biting and texture then
        local wave = 0.5 + 0.5 * math.sin(GetTime() * BITE_PULSE)
        setColor(texture, palette.bite, 0.25 + 0.65 * wave)
        texture:Show()
    end
    if biting == (skin.biting or false) then
        return
    end
    skin.biting = biting
    skin.flashToken = skin.flashToken + 1
    if skin.icon then
        skin.icon:SetTexture(biting and BITE_ICON or ICON_ID)
    end
    if not biting and texture then
        texture:Hide()
    end
end

-- state = { phase = "idle"|"fishing"|"bite"|"caught"|"escaped", fraction, seconds,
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
        if phase == "fishing" or phase == "bite" then
            bar:SetValue(phase == "bite" and 1 or state.fraction or 0)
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
        if phase == "fishing" or phase == "bite" then
            bar:SetValue(phase == "bite" and 1 or state.fraction or 0)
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

    if skin.style == "ring" and skin.track then
        local alpha = phase == "idle" and RING_TRACK_IDLE_ALPHA or RING_TRACK_ACTIVE_ALPHA
        skin.track:SetVertexColor(1, 1, 1, alpha)
    end

    syncAmbientGlow(skin, phase, color)

    if skin.cooldown then
        if skin.style == "ring" then
            local swipe = color or palette.title
            setSwipeColor(skin.cooldown, swipe[1], swipe[2], swipe[3], RING_SWIPE_ALPHA)
        elseif skin.style == "bar" then
            setSwipeColor(skin.cooldown, 0, 0, 0, BAR_SWIPE_ALPHA)
        else
            setSwipeColor(skin.cooldown, 0, 0, 0, SQUARE_SWIPE_ALPHA)
        end
    end

    syncStatusPill(skin)
    syncHotkeyPill(skin)

    syncBite(skin, phase == "bite")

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

    -- Connector strut: BACKGROUND -6 keeps it behind the cell art and hides it
    -- together with the lure button.
    local bridge = lureButton:CreateTexture(nil, "BACKGROUND", nil, -6)
    bridge:SetTexture(RING_BRIDGE)
    bridge:Hide()
    skin.bridge = bridge

    local shadow = lureButton:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetTexture(GLOW_RECT)
    shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
    shadow:Hide()
    skin.shadow = shadow

    -- Ring reminder glow: a round halo behind the icon.
    local ringGlow = lureButton:CreateTexture(nil, "BACKGROUND", nil, -7)
    ringGlow:SetTexture(GLOW_RADIAL)
    ringGlow:SetVertexColor(LURE_GLOW_COLOR[1], LURE_GLOW_COLOR[2], LURE_GLOW_COLOR[3])
    ringGlow:SetBlendMode("ADD")
    ringGlow:SetSize(LURE_RING_GLOW, LURE_RING_GLOW)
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

    -- Bar and square share a rounded-rect halo sized to the lure cell.
    local cellGlow = lureButton:CreateTexture(nil, "BACKGROUND", nil, -7)
    cellGlow:SetTexture(GLOW_RECT)
    cellGlow:SetVertexColor(LURE_GLOW_COLOR[1], LURE_GLOW_COLOR[2], LURE_GLOW_COLOR[3])
    cellGlow:SetBlendMode("ADD")
    cellGlow:SetSize(LURE_CELL_GLOW, LURE_CELL_GLOW)
    cellGlow:Hide()
    local cellGlowAnim = cellGlow:CreateAnimationGroup()
    cellGlowAnim:SetLooping("BOUNCE")
    local cellFade = cellGlowAnim:CreateAnimation("Alpha")
    cellFade:SetFromAlpha(0.25)
    cellFade:SetToAlpha(0.9)
    cellFade:SetDuration(0.9)
    cellFade:SetSmoothing("IN_OUT")
    skin.cellGlow = cellGlow
    skin.cellGlowAnim = cellGlowAnim

    local track = lureButton:CreateTexture(nil, "BACKGROUND", nil, -2)
    track:SetTexture(RING_TRACK)
    disablePixelSnap(track)
    track:Hide()
    skin.track = track

    local face = CreateFrame("Frame", nil, lureButton)
    face:SetAllPoints(lureButton)
    face:SetFrameLevel(level + 1)
    skin.face = face

    local bezel = face:CreateTexture(nil, "OVERLAY", nil, 1)
    bezel:SetTexture(SLOT_FRAME)
    bezel:Hide()
    skin.bezel = bezel

    local icon = face:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON_ID)
    skin.icon = icon
    lureButton.icon = icon

    if type(face.CreateMaskTexture) == "function" then
        local mask = face:CreateMaskTexture()
        if mask then
            setRingMask(mask)
            skin.iconMask = mask
        end
    end

    local cooldown = CreateFrame("Cooldown", nil, lureButton, "CooldownFrameTemplate")
    cooldown:SetFrameLevel(level + 2)
    cooldown:SetDrawEdge(false)
    cooldown:SetReverse(true)
    cooldown:SetHideCountdownNumbers(true)
    skin.cooldown = cooldown
    lureButton.cooldown = cooldown

    -- Lure time bar: inside the bobber panel in bar style, under the cell in
    -- square style.
    local timeBar = CreateFrame("StatusBar", nil, lureButton)
    timeBar:SetFrameLevel(level + 1)
    setBarTexture(timeBar, BAR_FILL)
    timeBar:SetMinMaxValues(0, 1)
    timeBar:SetValue(0)
    timeBar:SetHeight(BAR_LURE_HEIGHT)
    timeBar:Hide()
    skin.timeBar = timeBar
    lureButton.timeBar = timeBar

    local timeBarBg = timeBar:CreateTexture(nil, "BACKGROUND")
    timeBarBg:SetTexture(BAR_TRACK)
    timeBarBg:SetPoint("TOPLEFT", timeBar, "TOPLEFT", -1, 1)
    timeBarBg:SetPoint("BOTTOMRIGHT", timeBar, "BOTTOMRIGHT", 1, -1)
    skin.timeBarBg = timeBarBg

    -- Ring style uses a rounded pill below the satellite; bar and square use a
    -- smooth bottom scrim over the icon.
    local timerBg = CreateFrame("Frame", nil, lureButton)
    timerBg:SetFrameLevel(level + 3)
    local scrim = timerBg:CreateTexture(nil, "BACKGROUND", nil, 0)
    scrim:SetTexture(SCRIM_BOTTOM)
    scrim:SetAllPoints(timerBg)
    scrim:Hide()
    skin.timerScrim = scrim
    addPillTextures(timerBg)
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
    local bridge = skin.bridge
    local bezel = skin.bezel
    local barStyle = style == "bar"
    if timeBar then
        timeBar:Hide()
    end
    if skin.timerBg then
        skin.timerBg:Hide()
    end
    if not barStyle then
        setSwipeColor(cooldown, 1, 1, 1, 1)
    end
    -- Each style has its own glow texture and animation; bar and square share
    -- the square halo, so the pair the button exposes must follow the style.
    local nextGlow, nextGlowAnim
    if style == "ring" then
        nextGlow, nextGlowAnim = skin.ringGlow, skin.ringGlowAnim
    else
        nextGlow, nextGlowAnim = skin.cellGlow, skin.cellGlowAnim
    end
    local previousGlow, previousGlowAnim = lureButton.glow, lureButton.glowAnim

    if style == "ring" then
        lureButton:SetSize(LURE_RING_SIZE, LURE_RING_SIZE)
        lureButton:ClearAllPoints()
        lureButton:SetPoint("LEFT", bobberButton, "RIGHT", 14, 0)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(GLOW_RECT)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetSize(LURE_RING_SHADOW, LURE_RING_SHADOW)
            shadow:SetPoint("CENTER", lureButton, "CENTER")
            shadow:Show()
        end

        bridge:ClearAllPoints()
        bridge:SetTexture(RING_BRIDGE)
        bridge:SetHeight(LURE_RING_BRIDGE_HEIGHT)
        bridge:SetPoint("LEFT", bobberButton, "RIGHT", -5, 0)
        bridge:SetPoint("RIGHT", lureButton, "LEFT", 4, 0)
        bridge:Show()

        skin.track:ClearAllPoints()
        skin.track:SetTexture(RING_TRACK)
        skin.track:SetAllPoints(lureButton)
        skin.track:SetVertexColor(1, 1, 1, RING_TRACK_ACTIVE_ALPHA)
        skin.track:Show()

        cooldown:ClearAllPoints()
        cooldown:SetAllPoints(lureButton)
        cooldown:SetFrameLevel(level + 1)
        cooldown:SetSwipeTexture(RING_SWIPE)
        setCircularEdge(cooldown, true)
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)

        face:SetFrameLevel(level + 2)
        face:ClearAllPoints()
        face:SetAllPoints(lureButton)

        bezel:ClearAllPoints()
        bezel:SetTexture(LURE_RING_FRAME)
        bezel:SetAllPoints(face)
        bezel:SetVertexColor(0.95, 0.88, 0.74, 1)
        bezel:Show()

        icon:ClearAllPoints()
        icon:SetSize(LURE_RING_ICON, LURE_RING_ICON)
        icon:SetPoint("CENTER", face, "CENTER")
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetDrawLayer("ARTWORK", 0)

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
        ringGlow:SetSize(LURE_RING_GLOW, LURE_RING_GLOW)
        ringGlow:SetPoint("CENTER", lureButton, "CENTER")

        hotkey:Hide()

        timer:ClearAllPoints()
        timer:SetPoint("CENTER", skin.timerBg, "CENTER", 0, 0)
        timer:SetJustifyH("CENTER")

        count:ClearAllPoints()
        count:SetPoint("TOPRIGHT", lureButton, "TOPRIGHT", -1, -1)
    elseif style == "bar" then
        lureButton:SetSize(LURE_CELL_SIZE, LURE_CELL_SIZE)
        lureButton:ClearAllPoints()
        lureButton:SetPoint("RIGHT", bobberButton, "RIGHT", -BAR_CELL_INSET, 0)

        -- The lure cell sits inside the bobber panel, which already draws the
        -- outer drop shadow and the connector is not used here.
        setShown(shadow, false)
        setShown(bridge, false)

        skin.track:Hide()

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetAllPoints(lureButton)

        bezel:ClearAllPoints()
        bezel:SetTexture(SLOT_FRAME)
        bezel:SetAllPoints(face)
        bezel:SetVertexColor(1, 1, 1, 1)
        bezel:Show()

        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", face, "TOPLEFT", LURE_CELL_ICON_INSET, -LURE_CELL_ICON_INSET)
        icon:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -LURE_CELL_ICON_INSET, LURE_CELL_ICON_INSET)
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
        cooldown:SetPoint("TOPLEFT", face, "TOPLEFT", LURE_CELL_ICON_INSET, -LURE_CELL_ICON_INSET)
        cooldown:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -LURE_CELL_ICON_INSET, LURE_CELL_ICON_INSET)
        cooldown:SetFrameLevel(level + 2)
        cooldown:SetSwipeTexture(WHITE_TEXTURE)
        setCircularEdge(cooldown, false)
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)
        -- The remaining time is shown by the lure bar, so keep the swipe black.
        setSwipeColor(cooldown, 0, 0, 0, BAR_SWIPE_ALPHA)

        local cellGlow = skin.cellGlow
        cellGlow:ClearAllPoints()
        cellGlow:SetSize(LURE_CELL_GLOW, LURE_CELL_GLOW)
        cellGlow:SetPoint("CENTER", lureButton, "CENTER")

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
        lureButton:SetPoint("BOTTOMLEFT", bobberButton, "BOTTOMRIGHT", LURE_SQUARE_OFFSET_X, 0)

        if shadow then
            shadow:ClearAllPoints()
            shadow:SetTexture(GLOW_RECT)
            shadow:SetVertexColor(SHADOW_COLOR[1], SHADOW_COLOR[2], SHADOW_COLOR[3], SHADOW_COLOR[4])
            shadow:SetSize(LURE_SQUARE_SHADOW, LURE_SQUARE_SHADOW)
            shadow:SetPoint("CENTER", lureButton, "CENTER")
            shadow:Show()
        end

        bridge:ClearAllPoints()
        bridge:SetTexture(RING_BRIDGE)
        bridge:SetHeight(LURE_SQUARE_BRIDGE_HEIGHT)
        bridge:SetPoint("LEFT", bobberButton, "BOTTOMRIGHT", -4, LURE_SQUARE_SIZE * 0.5)
        bridge:SetPoint("RIGHT", lureButton, "LEFT", 4, 0)
        bridge:Show()

        skin.track:Hide()

        face:SetFrameLevel(level + 1)
        face:ClearAllPoints()
        face:SetAllPoints(lureButton)

        bezel:ClearAllPoints()
        bezel:SetTexture(SLOT_FRAME)
        bezel:SetAllPoints(face)
        bezel:SetVertexColor(1, 1, 1, 1)
        bezel:Show()

        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", face, "TOPLEFT", LURE_CELL_ICON_INSET, -LURE_CELL_ICON_INSET)
        icon:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -LURE_CELL_ICON_INSET, LURE_CELL_ICON_INSET)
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
        cooldown:SetPoint("TOPLEFT", face, "TOPLEFT", LURE_CELL_ICON_INSET, -LURE_CELL_ICON_INSET)
        cooldown:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -LURE_CELL_ICON_INSET, LURE_CELL_ICON_INSET)
        cooldown:SetFrameLevel(level + 2)
        cooldown:SetSwipeTexture(WHITE_TEXTURE)
        setCircularEdge(cooldown, false)
        cooldown:SetDrawEdge(false)
        cooldown:SetHideCountdownNumbers(true)
        cooldown:SetAlpha(1)
        -- The lure time bar carries the colour, so keep the swipe black.
        setSwipeColor(cooldown, 0, 0, 0, LURE_SQUARE_SWIPE_ALPHA)

        local cellGlow = skin.cellGlow
        cellGlow:ClearAllPoints()
        cellGlow:SetSize(LURE_SQUARE_GLOW, LURE_SQUARE_GLOW)
        cellGlow:SetPoint("CENTER", lureButton, "CENTER")

        hotkey:Hide()

        timer:ClearAllPoints()
        timer:SetPoint("BOTTOM", lureButton, "BOTTOM", 0, 2)
        timer:SetJustifyH("CENTER")

        count:ClearAllPoints()
        count:SetPoint("TOPRIGHT", lureButton, "TOPRIGHT", -3, -3)

        -- The cell time bar sits right under the lure, like the bobber's.
        if timeBar then
            timeBar:ClearAllPoints()
            timeBar:SetPoint("TOPLEFT", lureButton, "BOTTOMLEFT", LURE_SQUARE_BAR_INSET, LURE_SQUARE_BAR_GAP)
            timeBar:SetPoint("TOPRIGHT", lureButton, "BOTTOMRIGHT", -LURE_SQUARE_BAR_INSET, LURE_SQUARE_BAR_GAP)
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

-- Shows, sizes and colors the rounded pill (ring) or bottom scrim (bar, square)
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
        setPillShown(timerBg, true)
        setShown(skin.timerScrim, false)
        local width = math.max(30, (timer:GetStringWidth() or 0) + 14)
        layoutPill(timerBg, width, LURE_TIMER_PILL_HEIGHT)
        timerBg:SetPoint("TOP", lureButton, "BOTTOM", 0, LURE_RING_TIMER_GAP)
    elseif style == "bar" then
        setPillShown(timerBg, false)
        setShown(skin.timerScrim, true)
        timerBg:SetHeight(BAR_SCRIM_HEIGHT)
        timerBg:SetPoint("BOTTOMLEFT", lureButton, "BOTTOMLEFT", BAR_SCRIM_INSET, BAR_SCRIM_INSET)
        timerBg:SetPoint("BOTTOMRIGHT", lureButton, "BOTTOMRIGHT", -BAR_SCRIM_INSET, BAR_SCRIM_INSET)
    else
        setPillShown(timerBg, false)
        setShown(skin.timerScrim, true)
        timerBg:SetHeight(LURE_SQUARE_SCRIM_HEIGHT)
        timerBg:SetPoint("BOTTOMLEFT", lureButton, "BOTTOMLEFT", LURE_SQUARE_SCRIM_INSET, LURE_SQUARE_SCRIM_INSET)
        timerBg:SetPoint("BOTTOMRIGHT", lureButton, "BOTTOMRIGHT", -LURE_SQUARE_SCRIM_INSET, LURE_SQUARE_SCRIM_INSET)
    end
    timerBg:Show()
end
