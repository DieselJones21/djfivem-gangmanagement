local placing = false

---@param stashType string
function StartStashPlacement(stashType)
    if placing then return end
    placing = true

    Notify(Locale('placement_hint'), 'inform')

    CreateThread(function()
        local ped = cache.ped
        while placing do
            Wait(0)
            ped = cache.ped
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
                TriggerServerEvent(
                    'dj_gang:server:placeStash',
                    stashType,
                    placeCoords,
                    heading,
                    Config.Target.size
                )
            elseif IsControlJustReleased(0, 73) then -- X
                placing = false
                Notify(Locale('placement_cancelled'), 'error')
            end
        end
    end)
end

function RemoveNearestStash()
    local locations = GetClientLocations()
    if not locations or #locations == 0 then
        Notify(Locale('stash_none'), 'error')
        return
    end

    local pedCoords = GetEntityCoords(cache.ped)
    local nearest, nearestDist

    for _, loc in ipairs(locations) do
        if loc.source ~= 'config' and HasGang() and PlayerGang.name == loc.gang then
            local c = loc.coords
            local dist = #(pedCoords - vec3(c.x, c.y, c.z))
            if dist <= 3.0 and (not nearestDist or dist < nearestDist) then
                nearest = loc
                nearestDist = dist
            end
        end
    end

    if not nearest then
        Notify(Locale('stash_none'), 'error')
        return
    end

    TriggerServerEvent('dj_gang:server:removeStash', nearest.id)
end

RegisterNetEvent('dj_gang:client:startPlacement', function(stashType)
    StartStashPlacement(stashType or 'menu')
end)

RegisterNetEvent('dj_gang:client:removeNearest', function()
    RemoveNearestStash()
end)