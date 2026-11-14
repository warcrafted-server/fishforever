local ADDON, ns = ...

local Pools = ns:NewModule("Pools")

local POLL_INTERVAL = 0.25
local MERGE_DISTANCE = 20

-- The bobber lands roughly 15-20 yards ahead; 18 is an estimate until data refines it.
local BOBBER_DISTANCE = 18

-- The English pattern is unverified: only Spanish pool names were observed.
local POOL_PATTERNS = {
    enUS = { "^School of " },
    esES = { "^Banco de " },
}
local FALLBACK_PATTERNS = { "^School of ", "^Banco de " }

local ticker
local pollFrame
local pollElapsed = 0
local fishing = false
local castSerial = 0
local countedIn = setmetatable({}, { __mode = "k" })
local cleanedLegacyPools = false

local function isSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
end

local function patternsForLocale()
    local locale = type(GetLocale) == "function" and GetLocale() or nil
    local patterns = locale and POOL_PATTERNS[locale]
    return patterns or FALLBACK_PATTERNS
end

local function isPoolName(text)
    local patterns = patternsForLocale()
    for index = 1, #patterns do
        if text:find(patterns[index]) then
            return true
        end
    end
    return false
end

local function currentMapID()
    if not (C_Map and type(C_Map.GetBestMapForUnit) == "function") then
        return nil
    end
    local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if ok and type(mapID) == "number" and not isSecret(mapID) then
        return mapID
    end
    return nil
end

local function playerPosition()
    local mapID = currentMapID()
    if not mapID then
        return nil
    end
    if type(C_Map.GetPlayerMapPosition) ~= "function" then
        return nil
    end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not ok or type(pos) ~= "table" or type(pos.GetXY) ~= "function" then
        return nil
    end
    local okXY, x, y = pcall(pos.GetXY, pos)
    if not okXY or type(x) ~= "number" or type(y) ~= "number" or isSecret(x) or isSecret(y) then
        return nil
    end
    return mapID, x, y
end

local function bobberPosition()
    local mapID, px, py = playerPosition()
    if not mapID then
        return nil
    end
    if type(GetPlayerFacing) ~= "function" then
        return nil
    end
    local okFacing, facing = pcall(GetPlayerFacing)
    if not okFacing or type(facing) ~= "number" or isSecret(facing) then
        return nil
    end
    if not (C_Map and type(C_Map.GetMapWorldSize) == "function") then
        return nil
    end
    local okSize, width, height = pcall(C_Map.GetMapWorldSize, mapID)
    if not okSize or type(width) ~= "number" or type(height) ~= "number"
        or isSecret(width) or isSecret(height) or width <= 0 or height <= 0 then
        return nil
    end

    local x = px + (-math.sin(facing) * BOBBER_DISTANCE) / width
    local y = py + (-math.cos(facing) * BOBBER_DISTANCE) / height
    x = math.max(0, math.min(1, x))
    y = math.max(0, math.min(1, y))
    return mapID, x, y
end

local function tooltipPoolName()
    local tooltip = _G.GameTooltip
    if not tooltip or type(tooltip.IsShown) ~= "function" then
        return nil
    end
    local okShown, shown = pcall(tooltip.IsShown, tooltip)
    if not okShown or not shown then
        return nil
    end
    if type(UnitExists) == "function" then
        local okExists, exists = pcall(UnitExists, "mouseover")
        if okExists and exists then
            return nil
        end
    end
    local line = _G.GameTooltipTextLeft1
    if not line or type(line.GetText) ~= "function" then
        return nil
    end
    local okText, text = pcall(line.GetText, line)
    if not okText or type(text) ~= "string" or text == "" or isSecret(text) then
        return nil
    end
    return text
end

local function recordPool(pools, mapID, name, normalizedX, normalizedY)
    local x = math.floor(normalizedX * 1000 + 0.5)
    local y = math.floor(normalizedY * 1000 + 0.5)
    local now = time()

    for _, entry in pairs(pools) do
        if type(entry) == "table" and entry.mapID == mapID and entry.name == name
            and entry.cast == true
            and type(entry.x) == "number" and type(entry.y) == "number" then
            local dx, dy = entry.x - x, entry.y - y
            if dx * dx + dy * dy <= MERGE_DISTANCE * MERGE_DISTANCE then
                -- One sighting per cast, however long the pointer stays on the pool.
                if countedIn[entry] == castSerial then
                    return
                end
                countedIn[entry] = castSerial
                local seen = entry.seen or 0
                if seen > 0 then
                    entry.x = math.floor((entry.x * seen + x) / (seen + 1) + 0.5)
                    entry.y = math.floor((entry.y * seen + y) / (seen + 1) + 0.5)
                else
                    entry.x, entry.y = x, y
                end
                entry.seen = seen + 1
                entry.lastSeen = now
                return
            end
        end
    end

    local key = mapID .. ":" .. x .. ":" .. y
    local suffix = 1
    while pools[key] and (type(pools[key]) ~= "table" or pools[key].name ~= name or pools[key].cast ~= true) do
        key = mapID .. ":" .. x .. ":" .. y .. ":" .. suffix
        suffix = suffix + 1
    end
    local entry = {
        mapID = mapID,
        name = name,
        x = x,
        y = y,
        seen = 1,
        firstSeen = now,
        lastSeen = now,
        shared = false,
        cast = true,
    }
    pools[key] = entry
    countedIn[entry] = castSerial
end

local function onPoll()
    if not fishing then
        return
    end

    local name = tooltipPoolName()
    if not name or not isPoolName(name) then
        return
    end

    local settings = ns.db and ns.db.settings
    local poolsSettings = settings and settings.pools
    if poolsSettings and poolsSettings.track == false then
        return
    end
    if ns.readOnlyData then
        return
    end

    local db = ns.db
    local finds = db and db.finds
    if type(finds) ~= "table" or type(finds.pools) ~= "table" then
        return
    end

    local mapID, x, y = bobberPosition()
    if not mapID or not x or not y then
        return
    end
    recordPool(finds.pools, mapID, name, x, y)
end

local function startPolling()
    if ticker or pollFrame then
        return
    end
    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        local ok, created = pcall(C_Timer.NewTicker, POLL_INTERVAL, function()
            pcall(onPoll)
        end)
        if ok and created then
            ticker = created
            return
        end
    end

    local ok, frame = pcall(CreateFrame, "Frame")
    if not ok or frame == nil then
        return
    end
    pollFrame = frame
    frame:SetScript("OnUpdate", function(_, delta)
        pollElapsed = pollElapsed + delta
        if pollElapsed >= POLL_INTERVAL then
            pollElapsed = pollElapsed - POLL_INTERVAL
            pcall(onPoll)
        end
    end)
end

function Pools:All()
    local list = {}
    local db = ns.db
    local pools = db and db.finds and db.finds.pools
    if type(pools) ~= "table" then
        return list
    end
    for _, entry in pairs(pools) do
        if type(entry) == "table" then
            list[#list + 1] = entry
        end
    end
    return list
end

function Pools:InMap(mapID)
    local list = {}
    if type(mapID) ~= "number" then
        return list
    end
    local all = self:All()
    for index = 1, #all do
        if all[index].mapID == mapID then
            list[#list + 1] = all[index]
        end
    end
    table.sort(list, function(a, b)
        local seenA, seenB = a.seen or 0, b.seen or 0
        if seenA ~= seenB then
            return seenA > seenB
        end
        local xA, xB = a.x or 0, b.x or 0
        if xA ~= xB then
            return xA < xB
        end
        return (a.y or 0) < (b.y or 0)
    end)
    return list
end

-- Pools that ship with the addon for a map, sorted by name and position.
function Pools:Known(mapID)
    local list = {}
    local byMap = ns.PoolsDB and ns.PoolsDB[mapID]
    if type(byMap) ~= "table" then
        return list
    end
    for index = 1, #byMap do
        list[#list + 1] = byMap[index]
    end
    return list
end

function Pools:Count()
    return #self:All()
end

local function isFishingSpell(spellID)
    if type(ns.IsFishingSpell) ~= "function" then
        return false
    end
    local ok, result = pcall(ns.IsFishingSpell, spellID)
    return ok and result == true
end

local function cleanupLegacyPools()
    if cleanedLegacyPools then
        return
    end
    if ns.readOnlyData then
        cleanedLegacyPools = true
        return
    end
    local db = ns.db
    local pools = db and db.finds and db.finds.pools
    if type(pools) ~= "table" then
        return
    end
    cleanedLegacyPools = true

    local removed = 0
    for key, entry in pairs(pools) do
        if type(entry) ~= "table" or entry.cast ~= true then
            pools[key] = nil
            removed = removed + 1
        end
    end
    if removed > 0 then
        ns:Print(ns.L.POOLS_CLEANED:format(removed))
    end
end

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, _, unit, _, spellID)
    if unit == "player" then
        fishing = isFishingSpell(spellID)
        if fishing then
            castSerial = castSerial + 1
        end
    end
end)

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, _, unit)
    if unit == "player" then
        fishing = false
    end
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
    cleanupLegacyPools()
    startPolling()
end)

ns:RegisterSlashCommand("pools", function()
    local total = Pools:Count()
    local mapID = currentMapID()
    local known = mapID and Pools:Known(mapID) or {}

    if total == 0 and #known == 0 then
        ns:Print(ns.L.POOLS_NONE)
        return
    end
    if total > 0 then
        ns:Print(ns.L.POOLS_TOTAL:format(total))
        local list = mapID and Pools:InMap(mapID) or {}
        for index = 1, math.min(#list, 8) do
            local entry = list[index]
            ns:Print(ns.L.POOLS_ENTRY:format(
                entry.name or "?",
                (entry.x or 0) / 10,
                (entry.y or 0) / 10,
                entry.seen or 0
            ))
        end
    end
    if #known > 0 then
        ns:Print(ns.L.POOLS_KNOWN:format(#known))
        for index = 1, math.min(#known, 8) do
            local entry = known[index]
            ns:Print(ns.L.POOLS_ENTRY_KNOWN:format(entry.name or "?", (entry.x or 0) / 10, (entry.y or 0) / 10))
        end
    end
end, "SLASH_HELP_POOLS")
