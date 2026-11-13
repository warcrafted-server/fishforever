local ADDON, ns = ...

local PoolsMap = ns:NewModule("PoolsMap")

local TEMPLATE = "FishForeverPoolPinTemplate"
local ICON = 136245
local BORDER_ATLAS = "UI-HUD-ActionBar-IconFrame"
local MERGE_DISTANCE = 20
local BOUNDS_SLACK = 0.05
-- Pin scale at the farthest and nearest map zoom: small enough not to cover a
-- whole zone zoomed out, big and sharp when zoomed in.
local PIN_SCALE_FAR = 0.55
local PIN_SCALE_NEAR = 1.25
local MAX_ATTEMPTS = 5
local RETRY_DELAY = 3

local L = ns.L

local status = "pending"
local provider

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

local function optionEnabled()
    local settings = ns.db and ns.db.settings
    local pools = settings and settings.pools
    return not (pools and pools.showOnMap == false)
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

local function createPinMixin()
    if _G.FishForeverPoolPinMixin then
        return true
    end
    local ok, mixin = pcall(CreateFromMixins, MapCanvasPinMixin)
    if not ok or not mixin then
        return false
    end
    _G.FishForeverPoolPinMixin = mixin

    function mixin:OnLoad()
        pcall(function()
            self.icon = self:CreateTexture(nil, "ARTWORK")
            self.icon:SetAllPoints(self)
            self.icon:SetTexture(ICON)

            self.border = self:CreateTexture(nil, "OVERLAY")
            self.border:SetAllPoints(self)
            if type(self.border.SetAtlas) == "function" then
                local okAtlas = pcall(self.border.SetAtlas, self.border, BORDER_ATLAS)
                if not okAtlas then
                    self.border:Hide()
                end
            else
                self.border:Hide()
            end

            if type(self.SetScalingLimits) == "function" then
                pcall(self.SetScalingLimits, self, 1, PIN_SCALE_FAR, PIN_SCALE_NEAR)
            end
        end)
    end

    function mixin:OnAcquired(entry, x, y)
        pcall(function()
            self.entry = entry
            if type(self.UseFrameLevelType) == "function" then
                pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI")
            end
            if type(self.SetPosition) == "function" then
                pcall(self.SetPosition, self, x, y)
            end
        end)
    end

    function mixin:OnReleased()
        self.entry = nil
    end

    function mixin:OnMouseEnter()
        pcall(showTooltip, self)
    end

    function mixin:OnMouseLeave()
        if GameTooltip then
            pcall(GameTooltip.Hide, GameTooltip)
        end
    end

    return true
end

local function collectMapIDs()
    local seen, list = {}, {}
    local poolsDB = ns.PoolsDB
    if type(poolsDB) == "table" then
        for mapID in pairs(poolsDB) do
            local id = tonumber(mapID)
            if id and not seen[id] then
                seen[id] = true
                list[#list + 1] = id
            end
        end
    end
    local db = ns.db
    local pools = db and db.finds and db.finds.pools
    if type(pools) == "table" then
        for _, entry in pairs(pools) do
            local id = type(entry) == "table" and tonumber(entry.mapID) or nil
            if id and not seen[id] then
                seen[id] = true
                list[#list + 1] = id
            end
        end
    end
    return list
end

local function isLargerMap(mapID)
    if not (C_Map and type(C_Map.GetMapInfo) == "function") then
        return false
    end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    if not ok or type(info) ~= "table" then
        return false
    end
    local continent = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2
    local world = (Enum and Enum.UIMapType and Enum.UIMapType.World) or 1
    return info.mapType == continent or info.mapType == world
end

local function project(poolMapID, x, y, targetMapID)
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(C_Map.GetMapPosFromWorldPos) == "function") then
        return nil
    end

    local mapPosition
    if type(CreateVector2D) == "function" then
        local okVector, vector = pcall(CreateVector2D, x / 1000, y / 1000)
        if okVector then
            mapPosition = vector
        end
    end
    if not mapPosition then
        mapPosition = { x = x / 1000, y = y / 1000 }
    end

    local okWorld, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, poolMapID, mapPosition)
    if not okWorld or not continentID or not worldPos then
        return nil
    end

    local okMap, first, second = pcall(C_Map.GetMapPosFromWorldPos, continentID, worldPos, targetMapID)
    if not okMap then
        return nil
    end

    local mx, my
    if type(first) == "number" and type(second) == "number" then
        mx, my = first, second
    else
        local projected
        if type(second) == "table" then
            projected = second
        elseif type(first) == "table" then
            projected = first
        end
        if projected then
            mx, my = projected.x, projected.y
            if (not mx or not my) and type(projected.GetXY) == "function" then
                local okXY, px, py = pcall(projected.GetXY, projected)
                if okXY then
                    mx, my = px, py
                end
            end
        end
    end
    if type(mx) ~= "number" or type(my) ~= "number" then
        return nil
    end
    if mx < -BOUNDS_SLACK or mx > 1 + BOUNDS_SLACK or my < -BOUNDS_SLACK or my > 1 + BOUNDS_SLACK then
        return nil
    end
    return mx, my
end

local function refreshProvider(self)
    local map = self:GetMap()
    if not map then
        return
    end
    pcall(map.RemoveAllPinsByTemplate, map, TEMPLATE)
    if not optionEnabled() then
        return
    end

    local currentMapID = map:GetMapID()
    if type(currentMapID) ~= "number" or isSecret(currentMapID) then
        return
    end

    local direct = buildEntries(currentMapID)
    for index = 1, #direct do
        local entry = direct[index]
        pcall(map.AcquirePin, map, TEMPLATE, entry, entry.x / 1000, entry.y / 1000)
    end

    if not isLargerMap(currentMapID) then
        return
    end

    local mapIDs = collectMapIDs()
    for index = 1, #mapIDs do
        local poolMapID = mapIDs[index]
        if poolMapID ~= currentMapID then
            local entries = buildEntries(poolMapID)
            for entryIndex = 1, #entries do
                local entry = entries[entryIndex]
                local px, py = project(poolMapID, entry.x, entry.y, currentMapID)
                if px and py then
                    pcall(map.AcquirePin, map, TEMPLATE, entry, px, py)
                end
            end
        end
    end
end

local function createProvider()
    local ok, dp = pcall(CreateFromMixins, MapCanvasDataProviderMixin)
    if not ok or not dp then
        return nil
    end

    dp.RemoveAllData = function(self)
        pcall(function()
            local map = self:GetMap()
            if map then
                pcall(map.RemoveAllPinsByTemplate, map, TEMPLATE)
            end
        end)
    end

    dp.RefreshAllData = function(self)
        pcall(refreshProvider, self)
    end

    dp.OnMapChanged = function(self)
        pcall(self.RefreshAllData, self)
    end

    return dp
end

local function registerProvider()
    local wmf = _G.WorldMapFrame
    if not wmf then
        return fail("WorldMapFrame")
    end
    if type(wmf.AddDataProvider) ~= "function" then
        return fail("WorldMapFrame.AddDataProvider")
    end
    if type(CreateFromMixins) ~= "function" then
        return fail("CreateFromMixins")
    end
    if type(MapCanvasPinMixin) ~= "table" then
        return fail("MapCanvasPinMixin")
    end
    if type(MapCanvasDataProviderMixin) ~= "table" then
        return fail("MapCanvasDataProviderMixin")
    end
    if not createPinMixin() then
        return fail("MapCanvasPinMixin")
    end

    local dp = createProvider()
    if not dp then
        return fail("MapCanvasDataProviderMixin")
    end

    local ok, result = pcall(wmf.AddDataProvider, wmf, dp)
    if not ok or result == false then
        return fail("WorldMapFrame.AddDataProvider")
    end

    provider = dp
    status = "ok"
    return true
end

local function logStatus()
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

local function attempt(count)
    if status == "ok" then
        return
    end
    local ok = pcall(registerProvider)
    if not ok and status == "pending" then
        status = "init"
    end
    if status ~= "ok" and count < MAX_ATTEMPTS
        and type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(RETRY_DELAY, function()
            attempt(count + 1)
        end)
        return
    end
    logStatus()
end

function PoolsMap:Status()
    return status
end

function PoolsMap:Refresh()
    if status ~= "ok" or not provider then
        return
    end
    pcall(function()
        local wmf = _G.WorldMapFrame
        if not wmf or type(wmf.IsShown) ~= "function" then
            return
        end
        local ok, shown = pcall(wmf.IsShown, wmf)
        if ok and shown then
            provider:RefreshAllData()
        end
    end)
end

ns:RegisterEvent("PLAYER_LOGIN", function()
    attempt(0)
end)
