local ADDON, ns = ...

-- Bump SCHEMA_VERSION only together with a new entry in ns.migrations (Core/SavedVars.lua).
ns.SCHEMA_VERSION = 1

-- Account-wide data. Never store character names or per-character history here:
-- finds are meant to be shared and must stay non-personal.
ns.defaults = {
    schemaVersion = ns.SCHEMA_VERSION,
    log = {},
    debug = { enabled = false },
    debugLog = {},
    -- What Modules/Share.lua hands over. id is random and anonymous; batch numbers each link
    -- so nothing is counted twice; asked is the time() of the last reminder; last is the last link copied.
    share = { id = "", batch = 1, asked = 0, last = "" },

    finds = {
        -- pools["<mapID>:<x>:<y>"] = { mapID, name, x, y, seen = count, firstSeen = time(), lastSeen = time(), shared = bool }
        -- x and y are rounded map coordinates (0-1000) from the player's own position.
        -- The key is kept from the first sighting; later sightings within 20 units update it.
        pools = {},
        -- catches[mapID][itemID] = { total = n, shared = n }; pending = total - shared
        catches = {},
        -- spots["<mapID>:<x>:<y>"] = { mapID, x, y, catches, firstSeen, lastSeen, shared }
        -- where the player caught something; pool detection comes later.
        spots = {},
        -- zones[mapID]["<skill>:<enchantID>"] = { casts = n, catches = n, escapes = n }
        -- enchantID 0 means no lure; skill is the Fishing skill when the event happened.
        -- sent = the part already shared.
        zones = {},
        -- places = { { mapID, x, y, object, items = { [itemID] = n } }, ... }, created by Modules/Share.lua:
        -- catches with their spot still to be shared. object 0 is open water, otherwise the pool's id.
    },

    settings = {
        autoLoot = true,     -- take fishing loot straight to the bags
        button = {
            shown = false,
            locked = false,
            point = "CENTER",
            x = 0,
            y = -150,
            scale = 1,
            statusText = true,
            hotkey = true,
            style = "ring",
            showInFishingMode = false,
        },
        alert = {
            sound = true,
            flash = true,
            bite = true,
            background = true,
            mute = true,
            dim = 30,
            boostSFX = true,
            restoreDelay = 10,
        },
        share = {
            notice = true, -- remind the player to share, at most every five days
        },
        bags = {
            warn = true,
            threshold = 5,
        },
        lure = {
            warn = true,
            sound = true,
            button = true,
            hideWhenNone = true,
        },
        minimap = {
            hide = false,
            angle = 200,
        },
        stats = {
            point = "CENTER",
            x = 0,
            y = 0,
        },
        session = {
            resetOnLogin = true,
        },
        advisor = {
            warn = true,
        },
    },
}

ns.charDefaults = {
    schemaVersion = ns.SCHEMA_VERSION,
    -- Items equipped before entering fishing mode, restored on exit.
    savedGear = {},
    fishingMode = false,
    session = {
        startedAt = 0,
        lastActivity = 0,
        activeTime = 0,
        casts = 0,
        catches = 0,
        escapes = 0,
        items = {},
    },
    lure = {
        selected = 0, -- itemID chosen on the lure button; 0 means automatic
    },
}
