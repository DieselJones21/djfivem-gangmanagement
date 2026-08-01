---@param source number
---@return boolean
function IsAdmin(source)
    if not source then return false end

    if IsPlayerAceAllowed(source, Config.AdminAce) then
        return true
    end

    if IsPlayerAceAllowed(tostring(source), Config.AdminAce) then
        return true
    end

    -- Common QBX / server admin aces
    local extras = Config.AdminAces or { 'admin', 'god', 'command' }
    for i = 1, #extras do
        local ace = extras[i]
        if ace and ace ~= '' and (IsPlayerAceAllowed(source, ace) or IsPlayerAceAllowed(tostring(source), ace)) then
            return true
        end
    end

    return false
end

---@param gangName string
---@param grade number
---@return boolean
function IsBossGrade(gangName, grade)
    if not gangName then return false end

    local ok, result = pcall(function()
        return exports.qbx_core:IsGradeBoss(gangName, grade)
    end)
    if ok and result then
        return true
    end

    local gang = exports.qbx_core:GetGang(gangName)
    local gradeData = gang and gang.grades and (gang.grades[grade] or gang.grades[tostring(grade)])
    return gradeData and gradeData.isboss == true or false
end

---@param player table
---@return boolean
function PlayerIsBoss(player)
    if not player or not player.PlayerData then return false end

    local gang = player.PlayerData.gang
    if not gang or not gang.name or gang.name == 'none' then
        return false
    end

    if gang.isboss == true then
        return true
    end

    local grade = gang.grade and gang.grade.level or 0
    return IsBossGrade(gang.name, grade)
end

---@param source number
---@return boolean, string|nil  # allowed, reasonKey
function CanPlaceStashes(source)
    if IsAdmin(source) then
        return true
    end

    if Config.PlacePermission == 'admin' then
        return false, 'not_boss'
    end

    local player = GetPlayer(source)
    if not player then
        return false, 'not_boss'
    end

    local gangName = GetPlayerGang(player)
    if not gangName then
        return false, 'no_gang'
    end

    if PlayerIsBoss(player) then
        return true
    end

    return false, 'not_boss'
end

---@return table[]
function GetPlaceableGangs()
    local gangs = exports.qbx_core:GetGangs() or {}
    local list = {}

    for name, data in pairs(gangs) do
        if name ~= 'none' then
            list[#list + 1] = {
                name = name,
                label = data.label or name,
            }
        end
    end

    table.sort(list, function(a, b)
        return a.label < b.label
    end)

    return list
end

lib.callback.register('dj_gang:server:canPlace', function(source)
    local allowed = CanPlaceStashes(source)
    local player = GetPlayer(source)
    local gangName = player and GetPlayerGang(player) or nil
    local admin = IsAdmin(source)

    return {
        allowed = allowed,
        isAdmin = admin,
        gang = gangName,
        -- Admins always get a gang picker so ACE works even when not in a gang
        gangs = (allowed and admin) and GetPlaceableGangs() or nil,
    }
end)

lib.callback.register('dj_gang:server:getPlaceGangs', function(source)
    if not IsAdmin(source) then return {} end
    return GetPlaceableGangs()
end)