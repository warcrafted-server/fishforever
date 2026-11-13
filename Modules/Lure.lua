local ADDON, ns = ...

local Lure = ns:NewModule("Lure")

local LURE_DURATION = 600
local BAG_COUNT = 4

-- Only 6529 (Shiny Bauble) is verified in this client; the rest are classic-era IDs.
local LURES = {
    [6529] = 25,
    [6530] = 50,
    [6811] = 50,
    [6532] = 75,
    [7307] = 75,
    [6533] = 100,
}

local cachedBest
local cachedList = {}
local lastEffective
local scanned = false
local lastHasLure = false
local ticker
local pollFrame
local pollElapsed = 0

local function isSecret(value)
    if type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
end

local function notifyChanged()
    if type(ns.LureChanged) == "function" then
        pcall(ns.LureChanged)
    end
end

local function notifyExpired()
    if type(ns.LureExpired) == "function" then
        pcall(ns.LureExpired)
    end
end

local function isUsable(itemID)
    if not (C_Item and type(C_Item.IsUsableItem) == "function") then
        return true
    end
    local ok, usable = pcall(C_Item.IsUsableItem, itemID)
    if not ok or isSecret(usable) then
        return true
    end
    return usable and true or false
end

local function scanBags()
    if not (C_Container and type(C_Container.GetContainerNumSlots) == "function"
        and type(C_Container.GetContainerItemInfo) == "function") then
        return nil, {}
    end

    local counts = {}
    local usability = {}
    for bag = 0, BAG_COUNT do
        local okSlots, slots = pcall(C_Container.GetContainerNumSlots, bag)
        if okSlots and type(slots) == "number" and not isSecret(slots) then
            for slot = 1, slots do
                local okInfo, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
                if okInfo and type(info) == "table" and not isSecret(info.itemID) then
                    local itemID = info.itemID
                    if LURES[itemID] then
                        if usability[itemID] == nil then
                            usability[itemID] = isUsable(itemID)
                        end
                        if usability[itemID] then
                            local stacks = info.stackCount
                            if isSecret(stacks) or type(stacks) ~= "number" or stacks < 1 then
                                stacks = 1
                            end
                            counts[itemID] = (counts[itemID] or 0) + stacks
                        end
                    end
                end
            end
        end
    end

    local list = {}
    for itemID, bonus in pairs(LURES) do
        local count = counts[itemID]
        if count and count > 0 then
            list[#list + 1] = { itemID = itemID, bonus = bonus, count = count }
        end
    end
    table.sort(list, function(a, b)
        if a.bonus ~= b.bonus then
            return a.bonus > b.bonus
        end
        return a.itemID < b.itemID
    end)
    return list[1], list
end

local function sameResult(a, b)
    if a == nil or b == nil then
        return a == b
    end
    return a.itemID == b.itemID
        and a.bonus == b.bonus
        and a.count == b.count
end

local function effectiveResult(best, list)
    local selected = Lure:Selected()
    if selected then
        for index = 1, #list do
            local entry = list[index]
            if entry.itemID == selected then
                return entry
            end
        end
    end
    return best
end

local function resultChanged(effective)
    return not sameResult(effective, lastEffective)
end

local function rescan()
    local best, list = scanBags()
    cachedBest = best
    cachedList = list or {}
    local effective = effectiveResult(cachedBest, cachedList)
    local changed = resultChanged(effective)
    lastEffective = effective
    scanned = true
    if changed then
        notifyChanged()
    end
end

-- A lure only "runs out" when it disappears with its last seconds on the
-- clock; swapping weapons in and out of fishing mode also makes the main-hand
-- enchant vanish and must not warn.
local EXPIRY_MARGIN = 3
local lastRemaining = 0

local function onPoll()
    local hasLure, remaining = Lure:GetActive()
    local was, wasRemaining = lastHasLure, lastRemaining
    lastHasLure, lastRemaining = hasLure, remaining

    if was and not hasLure and wasRemaining <= EXPIRY_MARGIN then
        local fishing = ns.modules.FishingMode
        if type(fishing) == "table" and type(fishing.IsActive) == "function" and fishing:IsActive() then
            notifyExpired()
        end
    end

    if hasLure or hasLure ~= was then
        notifyChanged()
    end
end

local function startPolling()
    if ticker or pollFrame then
        return
    end
    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        local ok, created = pcall(C_Timer.NewTicker, 1, function()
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
        if pollElapsed >= 1 then
            pollElapsed = pollElapsed - 1
            pcall(onPoll)
        end
    end)
end

function Lure:FindBest()
    if not scanned then
        rescan()
    end
    local effective = effectiveResult(cachedBest, cachedList)
    if not effective then
        return nil
    end
    return effective.itemID, effective.bonus, effective.count
end

function Lure:List()
    if not scanned then
        rescan()
    end
    return cachedList or {}
end

function Lure:Selected()
    local charDB = ns.charDB
    local lure = charDB and charDB.lure
    local selected = lure and lure.selected
    if type(selected) == "number" and selected > 0 then
        return selected
    end
    return nil
end

function Lure:Cycle()
    if not scanned then
        rescan()
    end
    local list = cachedList or {}
    if #list == 0 then
        return nil
    end

    local selected = self:Selected()
    local index = 1
    for position = 1, #list do
        if list[position].itemID == selected then
            index = position
            break
        end
    end
    local itemID = list[index % #list + 1].itemID

    local charDB = ns.charDB
    if charDB and not ns.readOnlyData then
        if type(charDB.lure) ~= "table" then
            charDB.lure = {}
        end
        charDB.lure.selected = itemID
    end

    lastEffective = effectiveResult(cachedBest, cachedList)
    notifyChanged()
    return itemID
end

function Lure:GetActive()
    local hasLure, remaining = false, 0
    if type(GetWeaponEnchantInfo) ~= "function" then
        return hasLure, remaining
    end

    local ok, mainHand, expiration = pcall(GetWeaponEnchantInfo)
    if not ok or isSecret(mainHand) or not mainHand then
        return hasLure, remaining
    end

    hasLure = true
    if not isSecret(expiration) and type(expiration) == "number" then
        remaining = math.max(0, expiration / 1000)
    end
    return hasLure, remaining
end

function Lure:GetEnchantID()
    if type(GetWeaponEnchantInfo) ~= "function" then
        return 0
    end
    local ok, mainHand, _, _, enchantID = pcall(GetWeaponEnchantInfo)
    if not ok or isSecret(mainHand) or not mainHand then
        return 0
    end
    if isSecret(enchantID) or type(enchantID) ~= "number" then
        return 0
    end
    return enchantID
end

function Lure:Duration()
    return LURE_DURATION
end

ns:RegisterEvent("PLAYER_LOGIN", function()
    lastHasLure = Lure:GetActive()
    startPolling()
    rescan()
end)

ns:RegisterEvent("BAG_UPDATE_DELAYED", rescan)
