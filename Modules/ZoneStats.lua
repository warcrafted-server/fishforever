local ADDON, ns = ...

local ZoneStats = ns:NewModule("ZoneStats")

local function isSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
end

local function zoneName(mapID)
    if not (C_Map and type(C_Map.GetMapInfo) == "function") then
        return nil
    end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
        return info.name
    end
    return nil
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

function ZoneStats:Add(kind)
    if kind ~= "casts" and kind ~= "catches" and kind ~= "escapes" then
        return
    end
    if ns.readOnlyData then
        return
    end
    local db = ns.db
    if type(db) ~= "table" then
        return
    end

    local advisor = ns.modules.Advisor
    if not advisor or type(advisor.GetSkill) ~= "function" then
        return
    end
    local skill = advisor:GetSkill()
    if type(skill) ~= "number" then
        return
    end

    local mapID = currentMapID()
    if not mapID then
        return
    end

    local enchantID = 0
    local lure = ns.modules.Lure
    if lure and type(lure.GetEnchantID) == "function" then
        local ok, value = pcall(lure.GetEnchantID, lure)
        if ok and type(value) == "number" and not isSecret(value) then
            enchantID = value
        end
    end

    local finds = db.finds
    if type(finds) ~= "table" then
        finds = {}
        db.finds = finds
    end
    if type(finds.zones) ~= "table" then
        finds.zones = {}
    end
    local byMap = finds.zones[mapID]
    if type(byMap) ~= "table" then
        byMap = {}
        finds.zones[mapID] = byMap
    end
    local key = tostring(skill) .. ":" .. tostring(enchantID)
    local bucket = byMap[key]
    if type(bucket) ~= "table" then
        bucket = { casts = 0, catches = 0, escapes = 0 }
        byMap[key] = bucket
    end
    bucket[kind] = (bucket[kind] or 0) + 1
end

function ZoneStats:Summary()
    local result = { zones = {}, spots = 0, pools = 0 }
    local db = ns.db
    if type(db) ~= "table" then
        return result
    end
    local finds = db.finds
    if type(finds) ~= "table" then
        return result
    end

    local zones = type(finds.zones) == "table" and finds.zones or {}
    local catches = type(finds.catches) == "table" and finds.catches or {}
    local spots = type(finds.spots) == "table" and finds.spots or {}
    local pools = type(finds.pools) == "table" and finds.pools or {}

    for _ in pairs(spots) do
        result.spots = result.spots + 1
    end
    for _ in pairs(pools) do
        result.pools = result.pools + 1
    end

    local list = {}
    local seenMaps = {}
    for mapID, buckets in pairs(zones) do
        if type(mapID) == "number" and type(buckets) == "table" then
            local casts, catchesCount, escapes = 0, 0, 0
            local minSkill, maxSkill
            for key, bucket in pairs(buckets) do
                if type(bucket) == "table" then
                    if type(bucket.casts) == "number" then
                        casts = casts + bucket.casts
                    end
                    if type(bucket.catches) == "number" then
                        catchesCount = catchesCount + bucket.catches
                    end
                    if type(bucket.escapes) == "number" then
                        escapes = escapes + bucket.escapes
                    end
                    local skill = tonumber(string.match(tostring(key), "^(%-?%d+):"))
                    if skill then
                        if not minSkill or skill < minSkill then
                            minSkill = skill
                        end
                        if not maxSkill or skill > maxSkill then
                            maxSkill = skill
                        end
                    end
                end
            end
            list[#list + 1] = {
                mapID = mapID,
                casts = casts,
                catches = catchesCount,
                escapes = escapes,
                minSkill = minSkill or 0,
                maxSkill = maxSkill or 0,
            }
            seenMaps[mapID] = true
        end
    end

    for mapID, byItem in pairs(catches) do
        if type(mapID) == "number" and not seenMaps[mapID] and type(byItem) == "table" then
            local total = 0
            for _, entry in pairs(byItem) do
                if type(entry) == "table" and type(entry.total) == "number" then
                    total = total + entry.total
                end
            end
            list[#list + 1] = {
                mapID = mapID,
                casts = 0,
                catches = total,
                escapes = 0,
                minSkill = 0,
                maxSkill = 0,
            }
        end
    end

    for index = 1, #list do
        local entry = list[index]
        entry.name = zoneName(entry.mapID) or "?"
        local itemCount, itemTotal = 0, 0
        local byItem = catches[entry.mapID]
        if type(byItem) == "table" then
            for _, item in pairs(byItem) do
                if type(item) == "table" then
                    itemCount = itemCount + 1
                    if type(item.total) == "number" then
                        itemTotal = itemTotal + item.total
                    end
                end
            end
        end
        entry.items = itemCount
        entry.itemTotal = itemTotal
    end

    table.sort(list, function(a, b)
        if a.catches ~= b.catches then
            return a.catches > b.catches
        end
        return a.mapID < b.mapID
    end)
    result.zones = list
    return result
end

ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, _, unit, _, spellID)
    if unit ~= "player" or type(ns.IsFishingSpell) ~= "function" then
        return
    end
    if ns.IsFishingSpell(spellID) then
        ZoneStats:Add("casts")
    end
end)

ns:RegisterEvent("UI_INFO_MESSAGE", function(_, _, _, message)
    if type(ERR_FISH_ESCAPED) ~= "string" or isSecret(message) then
        return
    end
    if message == ERR_FISH_ESCAPED then
        ZoneStats:Add("escapes")
    end
end)

ns:RegisterSlashCommand("data", function()
    local summary = ZoneStats:Summary()
    local totalCatches = 0
    for index = 1, #summary.zones do
        totalCatches = totalCatches + summary.zones[index].catches
    end
    ns:Print(ns.L.DATA_TOTAL:format(#summary.zones, totalCatches, summary.spots, summary.pools))

    if #summary.zones == 0 then
        ns:Print(ns.L.DATA_NONE)
        return
    end
    for index = 1, math.min(#summary.zones, 10) do
        local zone = summary.zones[index]
        ns:Print(ns.L.DATA_ZONE:format(
            zone.name or "?",
            zone.casts,
            zone.catches,
            zone.escapes,
            zone.minSkill,
            zone.maxSkill,
            zone.items
        ))
    end
end, "SLASH_HELP_DATA")
