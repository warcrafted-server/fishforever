local ADDON, ns = ...

-- Turns what the player caught into a link for our web page, and keeps track
-- of what was already handed over. Nothing leaves the client from here: the
-- player copies the link and the page shows the data before sending it.
-- Only numbers travel: never the character, the realm or any date.

local Share = ns:NewModule("Share")

local NEAR = 10          -- map units (0-1000): closer casts are the same spot
local MAX_SPOTS = 400
local BATCH_LINES = 1000 -- lines per link; the rest goes in the next one
local BOBBER = 35591     -- loot source of every catch: this client does not name the pool
local POOL = 1           -- a pool, told apart by the fish and not by the game
local POOL_RUN = 3       -- the same pool fish this many times in a row
-- Oily Blackmouth, Firefin Snapper, Raw Sagefish, Raw Greater Sagefish, Deviate Fish, Stonescale Eel.
local POOL_FISH = { [6358] = true, [6359] = true, [21071] = true, [21153] = true, [6522] = true, [13422] = true }

local function isSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) or false
end

local function finds()
    local db = ns.db
    if ns.readOnlyData or type(db) ~= "table" or type(db.finds) ~= "table" then
        return nil
    end
    return db.finds
end

local function state()
    return ns.db.share
end

-- Object the loot came from: 0 for the bobber, the pool's id if the game gives one, or nil if unknown.
function Share.LootObject()
    if type(GetLootSourceInfo) ~= "function" then
        return nil
    end
    local ok, guid = pcall(GetLootSourceInfo, 1)
    if not ok or isSecret(guid) or type(guid) ~= "string" then
        return nil
    end
    local id = tonumber(guid:match("^GameObject%-.-%-(%d+)%-%x+$"))
    return id == BOBBER and 0 or id
end

local function findSpot(list, mapID, x, y, object)
    for index = 1, #list do
        local spot = list[index]
        if spot.mapID == mapID and spot.object == object
            and (spot.x - x) ^ 2 + (spot.y - y) ^ 2 <= NEAR ^ 2 then
            return spot
        end
    end
    if #list < MAX_SPOTS then
        local spot = { mapID = mapID, x = x, y = y, object = object, items = {} }
        list[#list + 1] = spot
        return spot
    end
end

local function put(list, mapID, x, y, object, itemID, quantity)
    local spot = findSpot(list, mapID, x, y, object)
    if spot then
        spot.items[itemID] = (spot.items[itemID] or 0) + quantity
    end
    return spot
end

-- Takes back a catch noted as open water, unless its link was already copied.
local function takeBack(list, spot, itemID, quantity)
    local left = (spot.items[itemID] or 0) - quantity
    if left < 0 then
        return false
    end
    spot.items[itemID] = left > 0 and left or nil
    if not spot.catches and next(spot.items) == nil then
        for index = #list, 1, -1 do
            if list[index] == spot then
                table.remove(list, index)
            end
        end
    end
    return true
end

-- Catches of the same pool fish in a row, from the same place. A pool gives nothing
-- but its fish, so a run of them is a pool; so is a single one if its name was read
-- under the pointer. Another fish ends the run: the bobber missed or the pool is gone.
local run

local function fromPool(list, mapID, x, y, itemID)
    local pools = ns.modules.Pools
    if not POOL_FISH[itemID] then
        if run and run.pool and pools then
            pools:Forget()
        end
        run = nil
        return false
    end
    if not run or run.item ~= itemID or run.mapID ~= mapID
        or (run.x - x) ^ 2 + (run.y - y) ^ 2 > NEAR ^ 2 then
        run = { item = itemID, mapID = mapID, x = x, y = y, count = 0, open = {} }
    end
    run.count = run.count + 1
    if not run.pool and (run.count >= POOL_RUN or pools and pools:Seen(itemID)) then
        run.pool = true
        for _, catch in ipairs(run.open) do
            if takeBack(list, catch.spot, itemID, catch.quantity) then
                put(list, mapID, catch.spot.x, catch.spot.y, POOL, itemID, catch.quantity)
            end
        end
    end
    return run.pool
end

-- Without a spot the catch still counts: Build sends it with its zone only.
function Share:Add(mapID, x, y, object, itemID, quantity)
    local data = finds()
    if not data or type(data.places) ~= "table" or not (x and y) then
        return
    end
    x, y = math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5)
    local known = object and object ~= 0
    if not known and fromPool(data.places, mapID, x, y, itemID) then
        object = POOL
    end
    local spot = put(data.places, mapID, x, y, object, itemID, quantity)
    if spot and not known and run and not run.pool then
        run.open[#run.open + 1] = { spot = spot, quantity = quantity }
    end
end

-- Versions before 0.14.0 kept where the player fished but not what came out there.
-- None of it ever reached the web page, whatever an unreleased version marked as shared.
local function adoptOldSpots(data)
    data.places = {}
    for _, items in pairs(data.catches) do
        for _, entry in pairs(items) do
            entry.shared = 0
        end
    end
    local old = {}
    for _, spot in pairs(data.spots or {}) do
        if type(spot) == "table" and type(spot.catches) == "number" then
            old[#old + 1] = spot
        end
    end
    table.sort(old, function(a, b)
        if a.catches ~= b.catches then
            return a.catches > b.catches
        end
        return a.mapID * 1e6 + a.x * 1e3 + a.y < b.mapID * 1e6 + b.x * 1e3 + b.y
    end)
    for index = 1, #old do
        local spot = findSpot(data.places, old[index].mapID, old[index].x, old[index].y, nil)
        if spot then
            spot.catches = (spot.catches or 0) + old[index].catches
        end
    end
end

function Share:Count()
    local recorder = ns.modules.Recorder
    return finds() and recorder and recorder:PendingCount() or 0
end

local function sortedKeys(tbl)
    local keys = {}
    for key in pairs(tbl) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

-- Compressed and safe for a web address, or as is if this client cannot compress.
local function pack(text)
    local util, method = C_EncodingUtil, Enum and Enum.CompressionMethod
    if util and util.CompressString and util.EncodeBase64 and method then
        local ok, packed = pcall(function()
            return util.EncodeBase64(util.CompressString(text, method.Deflate))
        end)
        if ok and type(packed) == "string" then
            return "fishforever.1z." .. packed:gsub("[+/=]", { ["+"] = "-", ["/"] = "_", ["="] = "" })
        end
    end
    return "fishforever.1." .. text
end

local function version()
    local read = C_AddOns and C_AddOns.GetAddOnMetadata
    local text = (read and read(ADDON, "Version") or "0"):gsub("[^%w.-]", ""):sub(1, 20)
    return text ~= "" and text or "0"
end

-- "version~build~install~batch~line~line...". Lines:
--   c.map.x.y.object.item.count      caught there; 0.0 when the spot is unknown.
--                                    object: 0 open water, 1 a pool, empty if unknown
--   s.map.x.y.catches                fished there, catch unknown (older versions)
--   z.map.skill.lure.casts.catches.escapes
-- "install" is a random number so the same player is not counted twice.
-- Returns the text, the fish in it and what to settle once it is copied.
function Share:Build()
    local data = finds()
    if not data then
        return nil, 0
    end
    local lines, batch, fish = {}, {}, 0
    local function add(line, settle)
        if #lines < BATCH_LINES then
            lines[#lines + 1] = line
            batch[#batch + 1] = settle
            return true
        end
    end

    local placed = {}
    for _, spot in ipairs(data.places) do
        if spot.catches then
            add(table.concat({ "s", spot.mapID, spot.x, spot.y, spot.catches }, "."), { spot = spot, old = spot.catches })
        end
        local zone = placed[spot.mapID] or {}
        placed[spot.mapID] = zone
        for _, itemID in ipairs(sortedKeys(spot.items)) do
            local count = spot.items[itemID]
            zone[itemID] = (zone[itemID] or 0) + count
            if add(table.concat({ "c", spot.mapID, spot.x, spot.y, spot.object or "", itemID, count }, "."),
                { entry = data.catches[spot.mapID][itemID], spot = spot, item = itemID, count = count }) then
                fish = fish + count
            end
        end
    end
    for _, mapID in ipairs(sortedKeys(data.catches)) do
        for _, itemID in ipairs(sortedKeys(data.catches[mapID])) do
            local entry = data.catches[mapID][itemID]
            local count = entry.total - entry.shared - (placed[mapID] and placed[mapID][itemID] or 0)
            if count > 0 and add(table.concat({ "c", mapID, 0, 0, "", itemID, count }, "."), { entry = entry, count = count }) then
                fish = fish + count
            end
        end
    end
    for _, mapID in ipairs(sortedKeys(data.zones)) do
        for _, key in ipairs(sortedKeys(data.zones[mapID])) do
            local bucket = data.zones[mapID][key]
            local sent = bucket.sent or {}
            local casts = bucket.casts - (sent.casts or 0)
            local catches = bucket.catches - (sent.catches or 0)
            local escapes = bucket.escapes - (sent.escapes or 0)
            if casts > 0 or catches > 0 or escapes > 0 then
                add(table.concat({ "z", mapID, (key:gsub(":", ".")), casts, catches, escapes }, "."),
                    { bucket = bucket, casts = bucket.casts, catches = bucket.catches, escapes = bucket.escapes })
            end
        end
    end
    if #lines == 0 then
        return nil, 0
    end

    local share = state()
    if share.id == "" then
        local digits = {}
        for index = 1, 8 do
            digits[index] = string.format("%x", math.random(0, 15))
        end
        share.id = table.concat(digits)
    end
    local head = { version(), (select(2, GetBuildInfo())), share.id, share.batch }
    return pack(table.concat(head, "~") .. "~" .. table.concat(lines, "~")), fish, batch
end

-- The player copied that link: it is not offered again. The text is kept in
-- case it never reached the browser. What was fished meanwhile stays pending.
function Share:Taken(code, batch)
    local data = finds()
    if not data then
        return
    end
    for _, done in ipairs(batch) do
        if done.entry then
            done.entry.shared = done.entry.shared + done.count
        end
        if done.item then
            local left = (done.spot.items[done.item] or 0) - done.count
            done.spot.items[done.item] = left > 0 and left or nil
        end
        if done.old then
            done.spot.catches = nil
        end
        if done.bucket then
            done.bucket.sent = { casts = done.casts, catches = done.catches, escapes = done.escapes }
        end
    end
    for index = #data.places, 1, -1 do
        local spot = data.places[index]
        if not spot.catches and next(spot.items) == nil then
            table.remove(data.places, index)
        end
    end
    local share = state()
    share.batch, share.last = share.batch + 1, code
end

ns:RegisterEvent("PLAYER_LOGIN", function()
    local data = finds()
    if data and type(data.places) ~= "table" then
        adoptOldSpots(data)
    end
end)
