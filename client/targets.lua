local zones = {} ---@type table<string|number, number>
local locations = {} ---@type table[]

local function clearZones()
    for _, zoneId in pairs(zones) do
        exports.ox_target:removeZone(zoneId)
    end
    zones = {}
end

local function gangCanUse(loc)
    if not HasGang() then return false end
    return PlayerGang.name == loc.gang
end

local function canUseBossStash()
    if not HasGang() then return false end
    if PlayerGang.isboss or PlayerGang.bankAuth then
        return true
    end
    return false
end

---@param loc table
local function addZone(loc)
    local zoneKey = tostring(loc.id)
    if zones[zoneKey] then
        exports.ox_target:removeZone(zones[zoneKey])
        zones[zoneKey] = nil
    end

    local options = {
        {
            name = ('dj_gang_shared_%s'):format(zoneKey),
            icon = 'fa-solid fa-boxes-stacked',
            label = Locale('target_open_shared'),
            distance = Config.Target.distance,
            canInteract = function()
                return gangCanUse(loc)
            end,
            onSelect = function()
                TriggerServerEvent('dj_gang:server:openStash', 'shared', loc.id)
            end,
        },
        {
            name = ('dj_gang_personal_%s'):format(zoneKey),
            icon = 'fa-solid fa-box',
            label = Locale('target_open_personal'),
            distance = Config.Target.distance,
            canInteract = function()
                return gangCanUse(loc)
            end,
            onSelect = function()
                TriggerServerEvent('dj_gang:server:openStash', 'personal', loc.id)
            end,
        },
        {
            name = ('dj_gang_boss_%s'):format(zoneKey),
            icon = 'fa-solid fa-vault',
            label = Locale('target_open_boss'),
            distance = Config.Target.distance,
            canInteract = function()
                return gangCanUse(loc) and canUseBossStash()
            end,
            onSelect = function()
                TriggerServerEvent('dj_gang:server:openStash', 'boss', loc.id)
            end,
        },
        {
            name = ('dj_gang_menu_%s'):format(zoneKey),
            icon = 'fa-solid fa-users-gear',
            label = Locale('target_open_menu'),
            distance = Config.Target.distance,
            canInteract = function()
                return gangCanUse(loc)
            end,
            onSelect = function()
                OpenGangMenu()
            end,
        },
    }

    local c = loc.coords
    local s = loc.size or Config.Target.size
    local zoneId = exports.ox_target:addBoxZone({
        name = ('dj_gang_zone_%s'):format(zoneKey),
        coords = vec3(c.x, c.y, c.z),
        size = vec3(s.x, s.y, s.z),
        rotation = loc.rotation or 0.0,
        debug = Config.Target.debug,
        options = options,
    })

    zones[zoneKey] = zoneId
end

---@param list table[]
local function syncAll(list)
    locations = list or {}
    clearZones()
    for _, loc in ipairs(locations) do
        addZone(loc)
    end
end

RegisterNetEvent('dj_gang:client:syncLocations', function(list)
    syncAll(list)
end)

RegisterNetEvent('dj_gang:client:addLocation', function(loc)
    locations[#locations + 1] = loc
    addZone(loc)
end)

RegisterNetEvent('dj_gang:client:removeLocation', function(locationId)
    local key = tostring(locationId)
    if zones[key] then
        exports.ox_target:removeZone(zones[key])
        zones[key] = nil
    end

    for i = #locations, 1, -1 do
        if tostring(locations[i].id) == key then
            table.remove(locations, i)
            break
        end
    end
end)

CreateThread(function()
    Wait(1000)
    local list = lib.callback.await('dj_gang:server:getLocations', false)
    if list then
        syncAll(list)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clearZones()
end)

---@return table[]
function GetClientLocations()
    return locations
end