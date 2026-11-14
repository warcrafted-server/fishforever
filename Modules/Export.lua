local ADDON, ns = ...

local Export = ns:NewModule("Export")

local FORMAT_VERSION = "FF1"
local HASH_BASE = 131
-- Largest 32-bit prime; intermediate products stay exact in a Lua double.
local HASH_MOD = 4294967291

local function isSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
end

local function cleanText(value)
    if type(value) ~= "string" or value == "" or isSecret(value) then
        return nil
    end
    return (value:gsub("[|\r\n]", " "))
end

local function numberText(value)
    if isSecret(value) then
        return nil
    end
    local number = tonumber(value)
    if not number or number ~= number or number == math.huge or number == -math.huge then
        return nil
    end
    return tostring(number)
end

local function gameBuild()
    if type(GetBuildInfo) ~= "function" then
        return "0"
    end
    local ok, version, build, _, interface = pcall(GetBuildInfo)
    if not ok then
        return "0"
    end
    local value = interface or build or version
    if value == nil or isSecret(value) then
        return "0"
    end
    return numberText(value) or cleanText(tostring(value)) or "0"
end

local function addonVersion()
    if not (C_AddOns and type(C_AddOns.GetAddOnMetadata) == "function") then
        return "dev"
    end
    local ok, version = pcall(C_AddOns.GetAddOnMetadata, ADDON, "Version")
    if not ok or version == nil or isSecret(version) then
        return "dev"
    end
    return cleanText(tostring(version)) or "dev"
end

local function localeName()
    if type(GetLocale) ~= "function" then
        return "unknown"
    end
    local ok, locale = pcall(GetLocale)
    if not ok or locale == nil or isSecret(locale) then
        return "unknown"
    end
    return cleanText(tostring(locale)) or "unknown"
end

local function installIdText()
    local db = ns.db
    local value = db and db.installId
    if type(value) == "string" and value ~= "" and not isSecret(value) then
        return cleanText(value) or "0"
    end
    return "0"
end

local function checksum(lines, count)
    count = count or #lines
    local hash = 0
    for index = 1, count do
        if index > 1 then
            hash = (hash * HASH_BASE + 10) % HASH_MOD
        end
        local line = lines[index]
        for position = 1, #line do
            hash = (hash * HASH_BASE + line:byte(position)) % HASH_MOD
        end
    end
    return hash
end

function Export:Build()
    local lines = {}
    local counts = { pools = 0, zones = 0, items = 0 }

    lines[1] = FORMAT_VERSION .. "|" .. gameBuild() .. "|" .. addonVersion() .. "|" .. localeName()
        .. "|" .. installIdText()

    local db = ns.db
    local finds = db and db.finds
    local pools = finds and finds.pools
    local poolLines = {}
    if type(pools) == "table" then
        for _, entry in pairs(pools) do
            if type(entry) == "table" and not isSecret(entry.cast) and entry.cast == true then
                local mapID = numberText(entry.mapID)
                local name = cleanText(entry.name)
                local x = numberText(entry.x)
                local y = numberText(entry.y)
                local seen = numberText(entry.seen or 0)
                if mapID and name and x and y and seen then
                    poolLines[#poolLines + 1] = "P|" .. mapID .. "|" .. name .. "|" .. x .. "|" .. y .. "|" .. seen
                end
            end
        end
    end
    table.sort(poolLines)
    for index = 1, #poolLines do
        lines[#lines + 1] = poolLines[index]
    end
    counts.pools = #poolLines

    local zones = finds and finds.zones
    local zoneLines = {}
    local zoneMaps = {}
    if type(zones) == "table" then
        for mapID, buckets in pairs(zones) do
            local mapText = numberText(mapID)
            if mapText and type(buckets) == "table" then
                for key, bucket in pairs(buckets) do
                    if type(bucket) == "table" and type(key) == "string" and not isSecret(key) then
                        local skillText, enchantText = key:match("^(%-?%d+):(%-?%d+)$")
                        local skill = skillText and numberText(skillText)
                        local enchant = enchantText and numberText(enchantText)
                        local casts = numberText(bucket.casts or 0)
                        local catches = numberText(bucket.catches or 0)
                        local escapes = numberText(bucket.escapes or 0)
                        if skill and enchant and casts and catches and escapes then
                            zoneLines[#zoneLines + 1] = "Z|" .. mapText .. "|" .. skill .. "|" .. enchant
                                .. "|" .. casts .. "|" .. catches .. "|" .. escapes
                            zoneMaps[mapText] = true
                        end
                    end
                end
            end
        end
    end
    table.sort(zoneLines)
    for index = 1, #zoneLines do
        lines[#lines + 1] = zoneLines[index]
    end
    counts.zones = 0
    for _ in pairs(zoneMaps) do
        counts.zones = counts.zones + 1
    end

    local catches = finds and finds.catches
    local catchLines = {}
    local itemIDs = {}
    if type(catches) == "table" then
        for mapID, items in pairs(catches) do
            local mapText = numberText(mapID)
            if mapText and type(items) == "table" then
                for itemID, entry in pairs(items) do
                    if type(entry) == "table" then
                        local itemText = numberText(itemID)
                        local total = numberText(entry.total or 0)
                        if itemText and total then
                            catchLines[#catchLines + 1] = "C|" .. mapText .. "|" .. itemText .. "|" .. total
                            itemIDs[itemText] = true
                        end
                    end
                end
            end
        end
    end
    table.sort(catchLines)
    for index = 1, #catchLines do
        lines[#lines + 1] = catchLines[index]
    end
    counts.items = 0
    for _ in pairs(itemIDs) do
        counts.items = counts.items + 1
    end

    lines[#lines + 1] = "E|" .. #lines .. "|" .. string.format("%.0f", checksum(lines))
    return table.concat(lines, "\n"), counts
end

function Export:Verify(text)
    if type(text) ~= "string" or isSecret(text) then
        return false
    end

    text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
    local lines = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do
        lines[#lines + 1] = line
    end
    if #lines < 2 then
        return false
    end

    local countText, checksumText = lines[#lines]:match("^E|(%d+)|(%d+)$")
    if not countText or not checksumText then
        return false
    end
    local count = tonumber(countText)
    local expected = tonumber(checksumText)
    if not count or not expected or count ~= #lines - 1 then
        return false
    end
    if not lines[1]:match("^FF1|") then
        return false
    end
    return checksum(lines, #lines - 1) == expected
end
