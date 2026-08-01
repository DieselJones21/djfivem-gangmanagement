---@param gangName string
---@return table<number, { name: string, isboss: boolean, bankAuth: boolean }>
function GetGangRanks(gangName)
    local gang = exports.qbx_core:GetGang(gangName)
    local ranks = {}

    if gang and gang.grades then
        for grade, data in pairs(gang.grades) do
            local g = tonumber(grade)
            if g then
                ranks[g] = {
                    name = data.name or ('Grade ' .. g),
                    isboss = data.isboss == true,
                    bankAuth = data.bankAuth == true,
                }
            end
        end
    end

    local rows = MySQL.query.await('SELECT * FROM dj_gang_ranks WHERE gang = ?', { gangName }) or {}
    for _, row in ipairs(rows) do
        ranks[tonumber(row.grade)] = {
            name = row.name,
            isboss = row.isboss == true or row.isboss == 1,
            bankAuth = row.bankAuth == true or row.bankAuth == 1,
        }
    end

    return ranks
end

---@param gangName string
---@param grade number
---@param data { name: string, isboss?: boolean, bankAuth?: boolean }
---@param persist boolean
local function applyRank(gangName, grade, data, persist)
    exports.qbx_core:UpsertGangGrade(gangName, grade, {
        name = data.name,
        isboss = data.isboss == true,
        bankAuth = data.bankAuth == true,
    })

    if persist then
        MySQL.query.await([[
            INSERT INTO dj_gang_ranks (gang, grade, name, isboss, bankAuth)
            VALUES (?, ?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE name = VALUES(name), isboss = VALUES(isboss), bankAuth = VALUES(bankAuth)
        ]], {
            gangName,
            grade,
            data.name,
            data.isboss and 1 or 0,
            data.bankAuth and 1 or 0,
        })
    end
end

function LoadPersistedRanks()
    local rows = MySQL.query.await('SELECT * FROM dj_gang_ranks') or {}
    local byGang = {}

    for _, row in ipairs(rows) do
        byGang[row.gang] = byGang[row.gang] or {}
        byGang[row.gang][tonumber(row.grade)] = {
            name = row.name,
            isboss = row.isboss == true or row.isboss == 1,
            bankAuth = row.bankAuth == true or row.bankAuth == 1,
        }
    end

    for gangName, grades in pairs(byGang) do
        local existing = exports.qbx_core:GetGang(gangName)
        if not existing then
            local payload = {
                [gangName] = {
                    label = gangName:gsub('^%l', string.upper),
                    grades = {},
                },
            }
            for grade, data in pairs(grades) do
                payload[gangName].grades[grade] = {
                    name = data.name,
                    isboss = data.isboss,
                    bankAuth = data.bankAuth,
                }
            end
            exports.qbx_core:CreateGangs(payload)
        else
            for grade, data in pairs(grades) do
                applyRank(gangName, grade, data, false)
            end
        end
    end
end

lib.callback.register('dj_gang:server:createRank', function(source, grade, name, isboss, bankAuth)
    local player, gangName = EnsureGangAccess(source, true)
    if not player then return false end

    grade = math.floor(tonumber(grade) or -1)
    if grade < 0 or type(name) ~= 'string' or name == '' then
        Notify(source, Locale('rank_missing'), 'error')
        return false
    end

    name = name:sub(1, 64)
    local ranks = GetGangRanks(gangName)
    if ranks[grade] then
        Notify(source, Locale('rank_exists'), 'error')
        return false
    end

    applyRank(gangName, grade, {
        name = name,
        isboss = isboss == true,
        bankAuth = bankAuth == true,
    }, true)

    Notify(source, Locale('rank_created', name, grade), 'success')
    return true
end)

lib.callback.register('dj_gang:server:editRank', function(source, grade, name, isboss, bankAuth)
    local player, gangName = EnsureGangAccess(source, true)
    if not player then return false end

    grade = math.floor(tonumber(grade) or -1)
    local ranks = GetGangRanks(gangName)
    if not ranks[grade] then
        Notify(source, Locale('rank_missing'), 'error')
        return false
    end

    if type(name) ~= 'string' or name == '' then
        name = ranks[grade].name
    end

    applyRank(gangName, grade, {
        name = name:sub(1, 64),
        isboss = isboss == true,
        bankAuth = bankAuth == true,
    }, true)

    Notify(source, Locale('rank_updated', name), 'success')
    return true
end)

lib.callback.register('dj_gang:server:deleteRank', function(source, grade)
    local player, gangName = EnsureGangAccess(source, true)
    if not player then return false end

    grade = math.floor(tonumber(grade) or -1)
    local ranks = GetGangRanks(gangName)
    if not ranks[grade] then
        Notify(source, Locale('rank_missing'), 'error')
        return false
    end

    if grade == 0 then
        Notify(source, Locale('not_boss'), 'error')
        return false
    end

    local members = exports.qbx_core:GetGroupMembers(gangName, 'gang') or {}
    for _, memberGrade in pairs(members) do
        if tonumber(memberGrade) == grade then
            Notify(source, Locale('rank_in_use'), 'error')
            return false
        end
    end

    exports.qbx_core:RemoveGangGrade(gangName, grade)
    MySQL.query.await('DELETE FROM dj_gang_ranks WHERE gang = ? AND grade = ?', { gangName, grade })
    Notify(source, Locale('rank_deleted', grade), 'success')
    return true
end)