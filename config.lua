Config = {}

--- Locale key used for notify/menu text (see locales/)
Config.Locale = 'en'

--- Distance used when recruiting nearby players
Config.RecruitDistance = 5.0

--- Who can place / remove stash hubs
--- 'admin' = ace permission only | 'boss' = gang boss grades | 'both'
Config.PlacePermission = 'both'

--- Primary ace permission for admin placement
Config.AdminAce = 'gangmanagement.admin'

--- Extra aces that also count as admin (QBX often uses admin/god)
Config.AdminAces = {
    'admin',
    'god',
}

--- Money account type taken from / given to the player on deposit / withdraw
--- 'cash' or 'bank'
Config.PlayerMoneyType = 'cash'

--- Minimum grade that can deposit into the gang fund (0 = everyone in the gang)
Config.MoneyDepositGrade = 0

--- If true, only grades with bankAuth / isboss can withdraw
Config.MoneyWithdrawRequiresBankAuth = true

--- Default ranks created when a new gang definition is first seen by this resource
--- Grade 0 should almost always exist
Config.DefaultRanks = {
    [0] = { name = 'Recruit', isboss = false, bankAuth = false },
    [1] = { name = 'Member', isboss = false, bankAuth = false },
    [2] = { name = 'Lieutenant', isboss = false, bankAuth = true },
    [3] = { name = 'Boss', isboss = true, bankAuth = true },
}

--- Inventory defaults (overridable per gang in Config.Gangs)
Config.StashDefaults = {
    shared = {
        slots = 50,
        weight = 100000, -- grams
        label = 'Shared Stash',
    },
    boss = {
        slots = 40,
        weight = 75000,
        label = 'Boss Stash',
        --- Minimum grade required; nil = isboss / bankAuth grades only
        minGrade = nil,
        requireBoss = true,
    },
    personal = {
        slots = 30,
        weight = 50000,
        label = 'Personal Stash',
    },
}

--- ox_target interaction defaults
Config.Target = {
    distance = 2.0,
    icon = 'fa-solid fa-box-archive',
    debug = false,
    size = vec3(1.2, 1.2, 2.0),
}

--- Optional static hub locations. Prefer in-game placement (saved to DB).
--- Each location is one hub that exposes shared + boss + personal + menu.
--[[
Config.Gangs = {
    ballas = {
        label = 'Ballas',
        stashes = {
            shared = { slots = 60, weight = 150000 },
            boss = { slots = 45, weight = 100000, requireBoss = true },
            personal = { slots = 25, weight = 40000 },
        },
        locations = {
            {
                coords = vec3(0.0, 0.0, 0.0),
                size = vec3(1.5, 1.5, 2.0),
                rotation = 0.0,
                label = 'Gang Stash Hub',
            },
        },
    },
}
]]
Config.Gangs = {}

--- Commands
Config.Commands = {
    placeStash = 'placestash',   -- /placestash (places one hub with all 3 stashes)
    removeStash = 'removestash', -- /removestash (nearest)
    openMenu = 'gangmenu',       -- optional fallback without target
}

--- Marker drawn while placing a stash
Config.Placement = {
    markerType = 2,
    markerScale = vec3(0.3, 0.3, 0.3),
    markerColor = { r = 50, g = 200, b = 50, a = 180 },
}