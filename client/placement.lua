local placing = false

---@param targetGang? string
local function confirmPlacement(placeCoords, heading, targetGang)
    TriggerServerEvent(
        'dj_gang:server:placeStash',
        placeCoords,
        heading,
        Config.Target.size,
        targetGang
    )
end

---@param targetGang? string
function StartStashPlacement(targetGang)
    if placing then return end

    local placeInfo = lib.callback.await('dj_gang:server:canPlace', false)
    if not placeInfo or not placeInfo.allowed then
        Notify(Locale('not_boss'), 'error')
        return
    end

    if placeInfo.isAdmin then
        local gangs = placeInfo.gangs or lib.callback.await('dj_gang:server:getPlaceGangs', false) or {}
        if #gangs == 0 then
            Notify(Locale('no_gangs_available'), 'error')
            return
        end

        local options = {}
        for _, gang in ipairs(gangs) do
            options[#options + 1] = {
                value = gang.name,
                label = ('%s (%s)'):format(gang.label, gang.name),
            }
        end

        local input = lib.inputDialog(Locale('select_gang'), {
            {
                type = 'select',
                label = Locale('select_gang'),
                options = options,
                default = placeInfo.gang,
                required = true,
            },
        })
        if not input or not input[1] then return end
        targetGang = input[1]
    else
        targetGang = placeInfo.gang
        if not targetGang then
            Notify(Locale('no_gang'), 'error')
            return
        end
    end

    placing = true
    Notify(Locale('placement_hint'), 'inform')

    CreateThread(function()
        while placing do
            Wait(0)
            local ped = cache.ped
            local coords = GetEntityCoords(ped)
            local forward = GetEntityForwardVector(ped)
            local placeCoords = coords + forward * 1.2
            local heading = GetEntityHeading(ped)

            DrawMarker(
                Config.Placement.markerType,
                placeCoords.x, placeCoords.y, placeCoords.z,
                0.0, 0.0, 0.0,
                0.0, 0.0, 0.0,
                Config.Placement.markerScale.x,
                Config.Placement.markerScale.y,
                Config.Placement.markerScale.z,
                Config.Placement.markerColor.r,
                Config.Placement.markerColor.g,
                Config.Placement.markerColor.b,
                Config.Placement.markerColor.a,
                false, false, 2, false, nil, nil, false
            )

            if IsControlJustReleased(0, 38) then -- E
                placing = false
                confirmPlacement(placeCoords, heading, targetGang)
            elseif IsControlJustReleased(0, 73) then -- X
                placing = false
                Notify(Locale('placement_cancelled'), 'error')
            end
        end
    end)
end

function RemoveNearestStash()
    local placeInfo = lib.callback.await('dj_gang:server:canPlace', false)
    if not placeInfo or not placeInfo.allowed then
        Notify(Locale('not_boss'), 'error')
        return
    end

    local locs = GetClientLocations()
    if not locs or #locs == 0 then
        Notify(Locale('stash_none'), 'error')
        return
    end

    local pedCoords = GetEntityCoords(cache.ped)
    local nearest, nearestDist

    for _, loc in ipairs(locs) do
        if loc.source ~= 'config' then
            local sameGang = HasGang() and PlayerGang.name == loc.gang
            if placeInfo.isAdmin or sameGang then
                local c = loc.coords
                local dist = #(pedCoords - vec3(c.x, c.y, c.z))
                if dist <= 3.0 and (not nearestDist or dist < nearestDist) then
                    nearest = loc
                    nearestDist = dist
                end
            end
        end
    end

    if not nearest then
        Notify(Locale('stash_none'), 'error')
        return
    end

    TriggerServerEvent('dj_gang:server:removeStash', nearest.id)
end

RegisterNetEvent('dj_gang:client:startPlacement', function()
    StartStashPlacement()
end)

RegisterNetEvent('dj_gang:client:removeNearest', function()
    RemoveNearestStash()
end)