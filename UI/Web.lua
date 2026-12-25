local ADDON, NS = ...

-- Ventana con la dirección de la guía del addon en la web: un addon no puede abrir el navegador, así que se copia.
-- El mismo archivo vale para todos los addons; solo cambia lo que se le pasa.
local URL = "https://campfire.techmarc.es/"
local es = GetLocale() == "esES" or GetLocale() == "esMX"
local frame

local function build()
    frame = CreateFrame("Frame", nil, UIParent, "ButtonFrameTemplate")
    frame:SetSize(400, 236)
    frame:SetPoint("CENTER", 0, 120)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if _G.ButtonFrameTemplate_HidePortrait then _G.ButtonFrameTemplate_HidePortrait(frame) end
    if _G.ButtonFrameTemplate_HideButtonBar then _G.ButtonFrameTemplate_HideButtonBar(frame) end
    if frame.Inset then frame.Inset:Hide() end

    local logo = frame:CreateTexture(nil, "ARTWORK")
    logo:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Campfire")
    logo:SetSize(180, 90)
    logo:SetPoint("TOP", 0, -30)

    frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.text:SetPoint("TOPLEFT", 22, -128)
    frame.text:SetPoint("TOPRIGHT", -22, -128)
    frame.text:SetSpacing(2)

    local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    box:SetPoint("BOTTOMLEFT", 32, 42)
    box:SetPoint("BOTTOMRIGHT", -26, 42)
    box:SetHeight(22)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", function() frame:Hide() end)
    box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(frame.link) self:HighlightText() end end)
    box:SetScript("OnMouseUp", function(self) self:SetFocus() self:HighlightText() end)
    box:SetScript("OnKeyDown", function(_, key)
        if key == "C" and (IsControlKeyDown() or IsMetaKeyDown()) then
            frame.hint:SetText(es and "Copiado. Pégalo en tu navegador." or "Copied. Paste it in your browser.")
        end
    end)
    frame.box = box

    frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.hint:SetPoint("BOTTOM", 0, 20)

    -- La caja se queda el teclado: en combate estorba.
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:SetScript("OnEvent", frame.Hide)
end

-- name: el del addon; page: su página en la web.
function NS.OpenWeb(name, page)
    if not frame then build() end
    frame.link = URL .. page
    if frame.SetTitle then frame:SetTitle(name) end
    frame.text:SetText(string.format(es and "La guía con imágenes de %s, y todos nuestros addons." or "The illustrated guide to %s, and all our addons.", name))
    frame.hint:SetText(es and "Pulsa Ctrl+C para copiar la dirección." or "Press Ctrl+C to copy the address.")
    frame:Show()
    frame.box:SetText(frame.link)
    frame.box:SetCursorPosition(0)
    frame.box:SetFocus()
    frame.box:HighlightText()
    return frame
end
