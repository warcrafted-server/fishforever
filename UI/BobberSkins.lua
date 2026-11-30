local ADDON, ns = ...

ns.UI = ns.UI or {}

local Theme = ns.UI.Theme
local palette = Theme.palette

local BobberSkins = {}
ns.UI.BobberSkins = BobberSkins

local SQUARE_SIZE = 46
local ICON_ID = 136245
local ICON_INSET = 3
local FRAME_ATLAS = "UI-HUD-ActionBar-IconFrame"
local FLASH_ATLAS = "UI-HUD-ActionBar-IconFrame-Flash"
local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"

local function setAtlas(texture, name)
    if type(texture.SetAtlas) ~= "function" then
        return false
    end
    return pcall(texture.SetAtlas, texture, name) == true
end

-- A plain 1px frame built from four textures for clients without the atlas.
local function createFallbackBorder(parent)
    local color = palette.panelBorder
    local size = (Theme.backdrop and Theme.backdrop.edgeSize) or 1
    local edges = {}
    local sides = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
    for index = 1, #sides do
        local side = sides[index]
        local texture = parent:CreateTexture(nil, "OVERLAY")
        texture:SetColorTexture(color[1], color[2], color[3], 1)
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

-- Build is called once. OnEnter/OnLeave must already be set on the button:
-- the skin hooks them to drive its own mouseover highlight.
function BobberSkins:Build(button)
    if button.skin then
        return button.skin
    end

    local level = button:GetFrameLevel() or 1
    local skin = { flashToken = 0, phase = "idle" }

    local face = CreateFrame("Frame", nil, button)
    face:SetAllPoints(button)
    face:SetFrameLevel(level + 1)
    skin.face = face

    local icon = face:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON_ID)
    skin.icon = icon
    button.icon = icon

    local border = face:CreateTexture(nil, "OVERLAY")
    if setAtlas(border, FRAME_ATLAS) then
        border:SetAllPoints(face)
        skin.border = border
    else
        border:Hide()
        skin.edges = createFallbackBorder(face)
    end

    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cooldown:SetFrameLevel(level + 2)
    cooldown:SetDrawEdge(true)
    cooldown:SetReverse(true)
    cooldown:SetHideCountdownNumbers(false)
    skin.cooldown = cooldown
    button.cooldown = cooldown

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

    local highlight = overlay:CreateTexture(nil, "OVERLAY", nil, 5)
    if not setAtlas(highlight, "UI-HUD-ActionBar-IconFrame-Mouseover") then
        highlight:SetColorTexture(1, 1, 1, 0.15)
    end
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(0.6)
    highlight:Hide()
    skin.highlight = highlight
    button:HookScript("OnEnter", function()
        highlight:Show()
    end)
    button:HookScript("OnLeave", function()
        highlight:Hide()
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

    button.skin = skin
    return skin
end

function BobberSkins:Apply(button, style)
    local skin = button and button.skin
    if not skin then
        return
    end
    -- Ring and bar have no skin yet; both use the square one.
    if style ~= "square" then
        style = "square"
    end
    skin.style = style
    local size = SQUARE_SIZE

    button:SetSize(size, size)

    local face = skin.face
    face:ClearAllPoints()
    face:SetAllPoints(button)

    local icon = skin.icon
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", face, "TOPLEFT", ICON_INSET, -ICON_INSET)
    icon:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -ICON_INSET, ICON_INSET)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    local cooldown = skin.cooldown
    cooldown:ClearAllPoints()
    cooldown:SetPoint("TOPLEFT", face, "TOPLEFT", ICON_INSET, -ICON_INSET)
    cooldown:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -ICON_INSET, ICON_INSET)

    local hotkey = skin.hotkey
    hotkey:ClearAllPoints()
    hotkey:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)

    local status = skin.status
    status:ClearAllPoints()
    status:SetPoint("TOP", button, "BOTTOM", 0, -4)

    local flash = skin.flash
    flash:ClearAllPoints()
    flash:SetAllPoints(button)

    local highlight = skin.highlight
    highlight:ClearAllPoints()
    highlight:SetAllPoints(button)

    if skin.border then
        skin.border:Show()
    elseif skin.edges then
        for index = 1, #skin.edges do
            skin.edges[index]:Show()
        end
    end

    face:Show()
    icon:Show()
    cooldown:Show()
    skin.overlay:Show()
    flash:Hide()
end

function BobberSkins:Flash(button, phase)
    local skin = button and button.skin
    if not skin or not skin.flash then
        return
    end
    local alert = ns.db and ns.db.settings and ns.db.settings.alert
    if alert and alert.flash == false then
        return
    end
    local escaped = phase == "escaped"
    local color = escaped and palette.missing or palette.ok
    skin.flash:SetVertexColor(color[1], color[2], color[3])
    skin.flash:Show()
    skin.flashToken = skin.flashToken + 1
    local token = skin.flashToken
    local duration = escaped and 0.6 or 0.3
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(duration, function()
            if skin.flash and skin.flashToken == token then
                skin.flash:Hide()
            end
        end)
    else
        skin.flash:Hide()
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

    if skin.status then
        skin.status:SetText(state.hint or "")
        if color then
            skin.status:SetTextColor(color[1], color[2], color[3])
        end
    end

    if skin.cooldown and color then
        skin.cooldown:SetSwipeColor(color[1], color[2], color[3], 0.75)
    end

    if phase ~= skin.phase then
        skin.phase = phase
        if phase == "caught" or phase == "escaped" then
            BobberSkins:Flash(button, phase)
        end
    end
end
