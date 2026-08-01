local stashLocations = {} ---@type table[]
local registeredPrefixes = {}

---@param gangName string
---@param stashType string
---@return string
local function stashId(gangName, stashType)
    return ('djgang_%s_%s'):format(gangName, stashType)
end

---@param gangName string
---@param stashType string
---@param settings table
local function registerStash(gangName, stashType, settings)
    local id = stashId(gangName, stashType)
    local owner = stashType == 'personal' and true or false
    local groups = nil

    if stashType == 'shared' then
        groups = { [gangName] = 0 }
    elseif stashType == 'boss' then
        local minGrade = settings.minGrade
        if minGrade ~= nil then
            groups = { [gangName] = minGrade }
        else
            -- Restrict by our own open checks; still tag the gang at grade 0 for ox groups
            groups = { [gangName] = 0 }
        end
    elseif stashType == 'personal' then
        groups = { [gangName] = 0 }
    end

    exports.ox_inventory:RegisterStash(
        id,
        ('%s - %s'):format(gangName, settings.label),
        settings.slots,
        settings.weight,
        owner,
        groups
    )

    registeredPrefixes[id] = true
end

function RegisterAllStashes()
    local gangs = exports.qbx_core:GetGangs() or {}

    for gangName in pairs(gangs) do
        if gangName ~= 'none' then
            local settings = GetGangStashSettings(gangName)
            for stashType, stashSettings in pairs(settings) do
                registerStash(gangName, stashType, stashSettings)
            end
        end
    end

    for gangName in pairs(Config.Gangs) do
        local settings = GetGangStashSettings(gangName)
        for stashType, stashSettings in pairs(settings) do
            if not registeredPrefixes[stashId(gangName, stashType)] then
                registerStash(gangName, stashType, stashSettings)
            end
        end
    end
end

AddEventHandler('onServerResourceStart', function(res)
    if res == 'ox_inventory' or res == GetCurrentResourceName() then
        RegisterAllStashes()
    end
end)

---@param row table
---@return table
local function decodeLocation(row)
    local coords = type(row.coords) == 'string' and json.decode(row.coords) or row.coords
    local size = row.size and (type(row.size) == 'string' and json.decode(row.size) or row.size) or nil
    local defaultSize = Config.Target.size

    return {
        id = row.id,
        gang = row.gang,
        stashType = row.stash_type,
        label = row.label,
        coords = { x = coords.x + 0.0, y = coords.y + 0.0, z = coords.z + 0.0 },
        size = size and { x = size.x + 0.0, y = size.y + 0.0, z = size.z + 0.0 }
            or { x = defaultSize.x, y = defaultSize.y, z = defaultSize.z },
        rotation = row.rotation or 0.0,
        slots = row.slots,
        weight = row.weight,
        source = 'database',
    }
end

---@return table[]
local function buildStaticLocations()
    local list = {}
    for gangName, gangCfg in pairs(Config.Gangs) do
        if gangCfg.locations then
            for i, loc in ipairs(gangCfg.locations) do
                local c = loc.coords
                local s = loc.size or Config.Target.size
                list[#list + 1] = {
                    id = ('cfg_%s_%s'):format(gangName, i),
                    gang = gangName,
                    stashType = loc.stashType or 'hub',
                    label = loc.label or Locale('menu_hub_label'),
                    coords = { x = c.x, y = c.y, z = c.z },
                    size = { x = s.x, y = s.y, z = s.z },
                    rotation = loc.rotation or 0.0,
                    source = 'config',
                }
            end
        end
    end
    return list
end

function LoadStashLocations()
    local rows = MySQL.query.await('SELECT * FROM dj_gang_stashes') or {}
    stashLocations = {}

    for _, row in ipairs(rows) do
        stashLocations[#stashLocations + 1] = decodeLocation(row)
    end

    for _, loc in ipairs(buildStaticLocations()) do
        stashLocations[#stashLocations + 1] = loc
    end

    TriggerClientEvent('dj_gang:client:syncLocations', -1, stashLocations)
end

---@return table[]
function GetStashLocations()
    return stashLocations
end

lib.callback.register('dj_gang:server:getLocations', function()
    return stashLocations
end)

---@param source number
---@param gangName string
---@param grade number
---@param stashType string
---@return boolean, string|nil
local function canOpenStash(source, gangName, grade, stashType)
    if IsAdmin(source) then return true end

    local settings = GetGangStashSettings(gangName)[stashType]
    if not settings then return false, 'stash_open_fail' end

    if stashType == 'boss' then
        local player = GetPlayer(source)
        if settings.requireBoss and not IsAdmin(source) and not PlayerIsBoss(player) then
            return false, 'not_boss'
        end
        if settings.minGrade and grade < settings.minGrade then
            return false, 'not_boss'
        end
    end

    return true
end

local HUB_TYPES = {
    hub = true,
    menu = true,
    shared = true,
    boss = true,
    personal = true,
}

RegisterNetEvent('dj_gang:server:openStash', function(stashType, locationId)
    local src = source
    local player, gangName, grade = EnsureGangAccess(src, false)
    if not player then return end

    if stashType ~= 'shared' and stashType ~= 'boss' and stashType ~= 'personal' then
        return
    end

    if locationId then
        local found
        for _, loc in ipairs(stashLocations) do
            if tostring(loc.id) == tostring(locationId) then
                found = loc
                break
            end
        end
        if not found or found.gang ~= gangName then
            Notify(src, Locale('stash_open_fail'), 'error')
            return
        end
        -- Hub points expose all three stash types from one location
        if not HUB_TYPES[found.stashType] then
            Notify(src, Locale('stash_open_fail'), 'error')
            return
        end
    end

    local ok, err = canOpenStash(src, gangName, grade, stashType)
    if not ok then
        Notify(src, Locale(err or 'stash_open_fail'), 'error')
        return
    end

    local settings = GetGangStashSettings(gangName)[stashType]
    registerStash(gangName, stashType, settings)

    local id = stashId(gangName, stashType)
    if stashType == 'personal' then
        exports.ox_inventory:forceOpenInventory(src, 'stash', {
            id = id,
            owner = player.PlayerData.citizenid,
        })
    else
        exports.ox_inventory:forceOpenInventory(src, 'stash', id)
    end
end)

RegisterNetEvent('dj_gang:server:placeStash', function(coords, rotation, size, targetGang)
    local src = source
    local player = GetPlayer(src)
    if not player then return end

    local allowed = CanPlaceStashes(src)
    if not allowed then
        Notify(src, Locale('not_boss'), 'error')
        return
    end

    local gangName = GetPlayerGang(player)
    if IsAdmin(src) and type(targetGang) == 'string' and targetGang ~= '' then
        local gangDef = exports.qbx_core:GetGang(targetGang)
        if gangDef then
            gangName = targetGang
        end
    end

    if not gangName then
        Notify(src, Locale('select_gang_required'), 'error')
        return
    end

    if type(coords) ~= 'vector3' and type(coords) ~= 'table' then return end

    local x = coords.x or coords[1]
    local y = coords.y or coords[2]
    local z = coords.z or coords[3]
    if not x or not y or not z then return end

    -- One hub point unlocks shared + boss + personal stashes
    local stashType = 'hub'
    local label = Locale('menu_hub_label')
    local sizeData = size or Config.Target.size

    local insertId = MySQL.insert.await([[
        INSERT INTO dj_gang_stashes (gang, stash_type, label, coords, size, rotation, slots, weight, created_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]], {
        gangName,
        stashType,
        label,
        json.encode({ x = x, y = y, z = z }),
        json.encode({ x = sizeData.x or sizeData[1], y = sizeData.y or sizeData[2], z = sizeData.z or sizeData[3] }),
        rotation or 0.0,
        nil,
        nil,
        player.PlayerData.citizenid,
    })

    local settings = GetGangStashSettings(gangName)
    for typeName, stashSettings in pairs(settings) do
        registerStash(gangName, typeName, stashSettings)
    end

    local location = {
        id = insertId,
        gang = gangName,
        stashType = stashType,
        label = label,
        coords = { x = x + 0.0, y = y + 0.0, z = z + 0.0 },
        size = {
            x = (sizeData.x or sizeData[1]) + 0.0,
            y = (sizeData.y or sizeData[2]) + 0.0,
            z = (sizeData.z or sizeData[3]) + 0.0,
        },
        rotation = rotation or 0.0,
        source = 'database',
    }

    stashLocations[#stashLocations + 1] = location
    TriggerClientEvent('dj_gang:client:addLocation', -1, location)
    Notify(src, Locale('stash_placed'), 'success')
end)

RegisterNetEvent('dj_gang:server:removeStash', function(locationId)
    local src = source
    local player = GetPlayer(src)
    if not player then return end

    if not CanPlaceStashes(src) then
        Notify(src, Locale('not_boss'), 'error')
        return
    end

    local gangName = GetPlayerGang(player)
    local admin = IsAdmin(src)

    local index, location
    for i, loc in ipairs(stashLocations) do
        if tostring(loc.id) == tostring(locationId) then
            index = i
            location = loc
            break
        end
    end

    if not location or location.source == 'config' then
        Notify(src, Locale('stash_none'), 'error')
        return
    end

    if not admin and location.gang ~= gangName then
        Notify(src, Locale('not_boss'), 'error')
        return
    end

    MySQL.query.await('DELETE FROM dj_gang_stashes WHERE id = ?', { location.id })
    table.remove(stashLocations, index)
    TriggerClientEvent('dj_gang:client:removeLocation', -1, location.id)
    Notify(src, Locale('stash_removed'), 'success')
end)

lib.addCommand(Config.Commands.placeStash, {
    help = 'Place a gang stash hub (shared, boss, and personal at one point)',
}, function(source)
    TriggerClientEvent('dj_gang:client:startPlacement', source)
end)

lib.addCommand(Config.Commands.removeStash, {
    help = 'Remove the nearest placed gang stash',
}, function(source)
    TriggerClientEvent('dj_gang:client:removeNearest', source)
end)

lib.addCommand(Config.Commands.openMenu, {
    help = 'Open gang management menu',
}, function(source)
    local player = EnsureGangAccess(source, false)
    if not player then return end
    TriggerClientEvent('dj_gang:client:openMenu', source)
end)