local ADDON, ns = ...

local ZoneStats = ns:NewModule("ZoneStats")

local function isSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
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
