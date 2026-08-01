---@param citizenid string
---@return string
local function getCharacterName(citizenid)
    local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    if online then
        return ('%s %s'):format(
            online.PlayerData.charinfo.firstname,
            online.PlayerData.charinfo.lastname
        )
    end

    local row = MySQL.single.await('SELECT charinfo FROM players WHERE citizenid = ?', { citizenid })
    if row and row.charinfo then
        local info = type(row.charinfo) == 'string' and json.decode(row.charinfo) or row.charinfo
        if info then
            return ('%s %s'):format(info.firstname or 'Unknown', info.lastname or '')
        end
    end

    return citizenid
end

---@param gangName string
---@return table[]
function GetGangMemberList(gangName)
    local members = exports.qbx_core:GetGroupMembers(gangName, 'gang') or {}
    local ranks = GetGangRanks(gangName)
    local list = {}

    for citizenid, grade in pairs(members) do
        local gradeNum = tonumber(grade) or 0
        local rankName = ranks[gradeNum] and ranks[gradeNum].name or ('Grade ' .. gradeNum)
        list[#list + 1] = {
            citizenid = citizenid,
            name = getCharacterName(citizenid),
            grade = gradeNum,
            rankName = rankName,
            online = exports.qbx_core:GetPlayerByCitizenId(citizenid) ~= nil,
        }
    end

    table.sort(list, function(a, b)
        if a.grade == b.grade then
            return a.name < b.name
        end
        return a.grade > b.grade
    end)

    return list
end

lib.callback.register('dj_gang:server:recruit', function(source, targetSource, grade)
    local player, gangName = EnsureGangAccess(source, true)
    if not player then return false end

    targetSource = tonumber(targetSource)
    grade = math.floor(tonumber(grade) or 0)

    local ranks = GetGangRanks(gangName)
    if not ranks[grade] then
        Notify(source, Locale('rank_missing'), 'error')
        return false
    end

    local target = GetPlayer(targetSource)
    if not target then
        Notify(source, Locale('not_near'), 'error')
        return false
    end

    local ped = GetPlayerPed(source)
    local targetPed = GetPlayerPed(targetSource)
    if ped == 0 or targetPed == 0 then return false end
    if #(GetEntityCoords(ped) - GetEntityCoords(targetPed)) > Config.RecruitDistance + 1.0 then
        Notify(source, Locale('not_near'), 'error')
        return false
    end

    local success = exports.qbx_core:SetGang(targetSource, gangName, grade)
    if not success then
        Notify(source, Locale('money_fail'), 'error')
        return false
    end

    local targetName = ('%s %s'):format(
        target.PlayerData.charinfo.firstname,
        target.PlayerData.charinfo.lastname
    )
    local rankName = ranks[grade].name

    Notify(source, Locale('recruited', targetName, rankName), 'success')
    Notify(targetSource, Locale('recruited_target', player.PlayerData.gang.label or gangName, rankName), 'success')
    return true
end)

lib.callback.register('dj_gang:server:kick', function(source, citizenid)
    local player, gangName = EnsureGangAccess(source, true)
    if not player then return false end
    if type(citizenid) ~= 'string' or citizenid == '' then return false end

    if citizenid == player.PlayerData.citizenid then
        Notify(source, Locale('not_boss'), 'error')
        return false
    end

    local members = exports.qbx_core:GetGroupMembers(gangName, 'gang') or {}
    if members[citizenid] == nil then
        Notify(source, Locale('money_fail'), 'error')
        return false
    end

    local targetGrade = tonumber(members[citizenid]) or 0
    local actorGrade = player.PlayerData.gang.grade.level
    if not IsAdmin(source) and targetGrade >= actorGrade then
        Notify(source, Locale('not_boss'), 'error')
        return false
    end

    local name = getCharacterName(citizenid)
    local success = exports.qbx_core:RemovePlayerFromGang(citizenid, gangName)
    if not success then
        -- Fallback: set to none if they are online
        local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
        if online then
            success = exports.qbx_core:SetGang(online.PlayerData.source, 'none', 0)
        end
    end

    if not success then
        Notify(source, Locale('money_fail'), 'error')
        return false
    end

    Notify(source, Locale('kicked', name), 'success')
    local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    if online then
        Notify(online.PlayerData.source, Locale('kicked_target'), 'error')
    end

    return true
end)

lib.callback.register('dj_gang:server:setRank', function(source, citizenid, grade)
    local player, gangName = EnsureGangAccess(source, true)
    if not player then return false end

    grade = math.floor(tonumber(grade) or 0)
    local ranks = GetGangRanks(gangName)
    if not ranks[grade] then
        Notify(source, Locale('rank_missing'), 'error')
        return false
    end

    local members = exports.qbx_core:GetGroupMembers(gangName, 'gang') or {}
    if members[citizenid] == nil then
        Notify(source, Locale('money_fail'), 'error')
        return false
    end

    local targetGrade = tonumber(members[citizenid]) or 0
    local actorGrade = player.PlayerData.gang.grade.level
    if not IsAdmin(source) and (targetGrade >= actorGrade or grade >= actorGrade) then
        Notify(source, Locale('not_boss'), 'error')
        return false
    end

    local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    local success
    if online then
        success = exports.qbx_core:SetGang(online.PlayerData.source, gangName, grade)
    else
        success = exports.qbx_core:AddPlayerToGang(citizenid, gangName, grade)
        if success then
            exports.qbx_core:SetPlayerPrimaryGang(citizenid, gangName)
        end
    end

    if not success then
        Notify(source, Locale('money_fail'), 'error')
        return false
    end

    Notify(source, Locale('rank_set', getCharacterName(citizenid), ranks[grade].name), 'success')
    return true
end)