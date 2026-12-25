local ADDON, ns = ...

ns.UI = ns.UI or {}

local function hex(value)
    return {
        tonumber(value:sub(1, 2), 16) / 255,
        tonumber(value:sub(3, 4), 16) / 255,
        tonumber(value:sub(5, 6), 16) / 255,
        1,
    }
end

-- Aspecto de la ventana de profesiones del juego: fondos marrones, bordes de bronce y títulos en dorado, ver docs/DISENO.md.
local palette = {
    windowBg = hex("1a120a"),
    barBg = hex("291c0f"),
    panelBg = hex("0d0905"),
    highlightBg = hex("422e17"),
    windowBorder = hex("9e804d"),
    panelBorder = hex("735938"),
    title = hex("ffd100"),
    sectionLabel = hex("ffd100"),
    text = hex("ffffff"),
    textDim = hex("b8b8b8"),
    ok = hex("7fe08a"),
    missing = hex("ff6b62"),
    amber = hex("f2d43a"),
    orange = hex("ff8a3d"),
    bite = hex("35d6ff"),
    primaryBg = hex("6b1d12"),
    primaryBorder = hex("b8914a"),
}

local GAME_FONT = "Fonts\\FRIZQT__.TTF"
local BODY_FONT = "Fonts\\ARIALN.TTF"

ns.UI.Theme = {
    palette = palette,
    font = {
        title = { GAME_FONT, 14 },
        label = { GAME_FONT, 11 },
        body = { BODY_FONT, 13 },
        small = { BODY_FONT, 11 },
    },
    backdrop = {
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    },
}

-- Timer colour from the remaining fraction (1 = just cast, 0 = about to expire).
function ns.UI.Theme:TimerColor(remaining)
    if remaining > 0.5 then
        return palette.ok
    elseif remaining > 0.2 then
        return palette.amber
    end
    return palette.missing
end

-- Native font objects keep the action buttons consistent with the client UI.
function ns.UI.Theme:SetFont(fontString, objectName, fallbackKey, flags)
    local object = objectName and _G[objectName]
    if object then
        fontString:SetFontObject(object)
        return
    end
    local font = self.font[fallbackKey] or self.font.small
    fontString:SetFont(font[1], font[2], flags)
end
