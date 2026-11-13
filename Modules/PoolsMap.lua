local ADDON, ns = ...

local PoolsMap = ns:NewModule("PoolsMap")

local PIN_SIZE = 22
local REFRESH_INTERVAL = 0.25
local ICON = 136245
local BORDER_ATLAS = "UI-HUD-ActionBar-IconFrame"
local MERGE_DISTANCE = 20

local L = ns.L

local status = "pending"
local hooked = false
local helper
local pins = {}
local pinCanvas
local lastMapID
local elapsed = 0

local function fail(name)
    status = name
    return false
end

local function isSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
end

local function validCanvas(canvas)
    return canvas ~= nil
        and type(canvas.GetWidth) == "function"
        and type(canvas.GetHeight) == "function"
end

local function getCanvas()
    local wmf = _G.WorldMapFrame
    local scroll = wmf and wmf.ScrollContainer
    if not scroll then
        return nil
    end
    local child = scroll.Child
    if validCanvas(child) then
        return child
    end
    if validCanvas(scroll) then
        return scroll
    end
    return nil
end

local function hideAll()
    for index = 1, #pins do
        pins[index]:Hide()
        pins[index].entry = nil
    end
end

local function buildEntries(mapID)
    local list = {}
    local poolsModule = ns.modules.Pools
    if not poolsModule then
        return list
    end
    local own = type(poolsModule.InMap) == "function" and poolsModule:InMap(mapID) or {}
    local known = type(poolsModule.Known) == "function" and poolsModule:Known(mapID) or {}

    for index = 1, #own do
        local entry = own[index]
        if type(entry) == "table" and type(entry.x) == "number" and type(entry.y) == "number" then
            list[#list + 1] = {
                name = entry.name,
                x = entry.x,
                y = entry.y,
                seen = entry.seen or 0,
                own = true,
            }
        end
    end

    for index = 1, #known do
        local entry = known[index]
        if type(entry) == "table" and type(entry.x) == "number" and type(entry.y) == "number" then
            local skip = false
            for ownIndex = 1, #own do
                local mine = own[ownIndex]
                if type(mine) == "table" and mine.name == entry.name
                    and type(mine.x) == "number" and type(mine.y) == "number" then
                    local dx, dy = mine.x - entry.x, mine.y - entry.y
                    if dx * dx + dy * dy <= MERGE_DISTANCE * MERGE_DISTANCE then
                        skip = true
                        break
                    end
                end
            end
            if not skip then
                list[#list + 1] = {
                    name = entry.name,
                    x = entry.x,
                    y = entry.y,
                    seen = entry.seen or 0,
                    own = false,
                }
            end
        end
    end

    return list
end

local function showTooltip(pin)
    local entry = pin.entry
    if not entry or not GameTooltip then
        return
    end
    local theme = ns.UI and ns.UI.Theme
    local palette = theme and theme.palette
    local title = palette and palette.title or { 1, 1, 1 }
    local dim = palette and palette.textDim or { 0.7, 0.7, 0.7 }

    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:AddLine(entry.name or "?", title[1], title[2], title[3])
    GameTooltip:AddLine(L.POOLS_MAP_TIP_APPROX, 1, 1, 1, true)
    if entry.own then
        GameTooltip:AddLine(L.POOLS_MAP_TIP_SEEN:format(entry.seen or 0), dim[1], dim[2], dim[3], true)
    end
    GameTooltip:Show()
end

local function createPin(canvas)
    local pin = CreateFrame("Frame", nil, canvas)
    pin:SetSize(PIN_SIZE, PIN_SIZE)
    pin:EnableMouse(true)

    local icon = pin:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexture(ICON)

    local border = pin:CreateTexture(nil, "OVERLAY")
    border:SetAllPoints(pin)
    if type(border.SetAtlas) == "function" then
        local ok = pcall(border.SetAtlas, border, BORDER_ATLAS)
        if not ok then
            border:Hide()
        end
    else
        border:Hide()
    end

    pin:SetScript("OnEnter", function(self)
        pcall(showTooltip, self)
    end)
    pin:SetScript("OnLeave", function()
        if GameTooltip then
            pcall(GameTooltip.Hide, GameTooltip)
        end
    end)
    pin:Hide()
    return pin
end

local function redraw(mapID)
    local canvas = getCanvas()
    if not canvas then
        hideAll()
        return false
    end
    local width = canvas:GetWidth()
    local height = canvas:GetHeight()
    if type(width) ~= "number" or type(height) ~= "number" or width <= 0 or height <= 0 then
        hideAll()
        return false
    end

    local scale = 1
    if type(canvas.GetScale) == "function" then
        local ok, value = pcall(canvas.GetScale, canvas)
        if ok and type(value) == "number" and value > 0 then
            scale = 1 / value
        end
    end
    local level = 1
    if type(canvas.GetFrameLevel) == "function" then
        local ok, value = pcall(canvas.GetFrameLevel, canvas)
        if ok and type(value) == "number" then
            level = value + 10
        end
    end

    if pinCanvas ~= canvas then
        for index = 1, #pins do
            pcall(pins[index].SetParent, pins[index], canvas)
        end
        pinCanvas = canvas
    end

    local entries = buildEntries(mapID)
    for index = 1, #entries do
        local entry = entries[index]
        local pin = pins[index]
        if not pin then
            pin = createPin(canvas)
            pins[index] = pin
        end
        pin.entry = entry
        pin:SetFrameLevel(level)
        pin:SetScale(scale)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", (entry.x / 1000) * width, -(entry.y / 1000) * height)
        pin:Show()
    end
    for index = #entries + 1, #pins do
        pins[index]:Hide()
        pins[index].entry = nil
    end
    return true
end

local function mapVisible()
    local wmf = _G.WorldMapFrame
    if not wmf or type(wmf.IsShown) ~= "function" then
        return false
    end
    local ok, shown = pcall(wmf.IsShown, wmf)
    return ok and shown == true
end

local function optionEnabled()
    local settings = ns.db and ns.db.settings
    local pools = settings and settings.pools
    return not (pools and pools.showOnMap == false)
end

local function currentMap()
    local wmf = _G.WorldMapFrame
    if not wmf or type(wmf.GetMapID) ~= "function" then
        return nil
    end
    local ok, mapID = pcall(wmf.GetMapID, wmf)
    if ok and type(mapID) == "number" and not isSecret(mapID) then
        return mapID
    end
    return nil
end

local function refreshNow()
    if not mapVisible() then
        hideAll()
        lastMapID = nil
        return
    end
    if not optionEnabled() then
        hideAll()
        lastMapID = nil
        return
    end
    local mapID = currentMap()
    if not mapID then
        hideAll()
        return
    end
    lastMapID = redraw(mapID) and mapID or nil
end

local function tick()
    if not mapVisible() then
        hideAll()
        lastMapID = nil
        return
    end
    if not optionEnabled() then
        hideAll()
        lastMapID = nil
        return
    end
    local mapID = currentMap()
    if not mapID then
        hideAll()
        return
    end
    if mapID ~= lastMapID then
        lastMapID = redraw(mapID) and mapID or nil
    end
end

local function onUpdate(_, delta)
    elapsed = elapsed + delta
    if elapsed < REFRESH_INTERVAL then
        return
    end
    elapsed = elapsed - REFRESH_INTERVAL
    if status ~= "ok" then
        return
    end
    pcall(tick)
end

local function init()
    local wmf = _G.WorldMapFrame
    if not wmf then
        return fail("WorldMapFrame")
    end
    if type(wmf.GetMapID) ~= "function" then
        return fail("WorldMapFrame.GetMapID")
    end
    if type(wmf.IsShown) ~= "function" then
        return fail("WorldMapFrame.IsShown")
    end
    if not wmf.ScrollContainer then
        return fail("WorldMapFrame.ScrollContainer")
    end
    if not getCanvas() then
        return fail("WorldMapFrame.ScrollContainer.Child")
    end

    if not helper then
        local ok, frame = pcall(CreateFrame, "Frame")
        if not ok or frame == nil then
            return fail("CreateFrame")
        end
        helper = frame
        helper:SetScript("OnUpdate", onUpdate)
    end

    if not hooked and type(wmf.HookScript) == "function" then
        hooked = pcall(wmf.HookScript, wmf, "OnShow", function()
            pcall(PoolsMap.Refresh, PoolsMap)
        end)
    end
    status = "ok"
    return true
end

-- The world map frame can load after this file, so look for it again a few
-- times before giving up.
local MAX_ATTEMPTS = 5
local RETRY_DELAY = 3

local function attempt(count)
    if status == "ok" then
        return
    end
    local ok = pcall(init)
    if not ok then
        status = "init"
    end
    if status ~= "ok" and count < MAX_ATTEMPTS
        and type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(RETRY_DELAY, function()
            attempt(count + 1)
        end)
        return
    end
    pcall(function()
        local db = ns.db
        if not db or ns.readOnlyData then
            return
        end
        if type(db.debug) == "table" and db.debug.enabled and type(db.debugLog) == "table" then
            db.debugLog[#db.debugLog + 1] = "PoolsMap status: " .. status
        end
    end)
end

function PoolsMap:Status()
    return status
end

function PoolsMap:Refresh()
    if status ~= "ok" then
        return
    end
    pcall(refreshNow)
end

ns:RegisterEvent("PLAYER_LOGIN", function()
    attempt(0)
end)
