local resourceName = GetCurrentResourceName()

---@param key string
---@param ... any
---@return string
function Locale(key, ...)
    local locale = Locales[Config.Locale] or Locales.en
    local text = locale[key] or key
    if select('#', ...) > 0 then
        return text:format(...)
    end
    return text
end

---@param source number
---@return table|nil
function GetPlayer(source)
    return exports.qbx_core:GetPlayer(source)
end

---@param player table
---@return string|nil, number|nil, table|nil
function GetPlayerGang(player)
    local gang = player and player.PlayerData and player.PlayerData.gang
    if not gang or not gang.name or gang.name == 'none' then
        return nil, nil, nil
    end
    return gang.name, gang.grade and gang.grade.level or 0, gang
end

---@param source number
---@return boolean
function IsAdmin(source)
    return IsPlayerAceAllowed(tostring(source), Config.AdminAce)
end

---@param gangName string
---@param grade number
---@return boolean
function IsBossGrade(gangName, grade)
    if exports.qbx_core:IsGradeBoss(gangName, grade) then
        return true
    end

    local gang = exports.qbx_core:GetGang(gangName)
    local gradeData = gang and gang.grades and gang.grades[grade]
    return gradeData and gradeData.isboss == true or false
end

---@param gangName string
---@param grade number
---@return boolean
function HasBankAuth(gangName, grade)
    local gang = exports.qbx_core:GetGang(gangName)
    local gradeData = gang and gang.grades and gang.grades[grade]
    if not gradeData then return false end
    return gradeData.bankAuth == true or gradeData.isboss == true
end

---@param source number
---@param requireBoss boolean
---@return table|nil, string|nil, number|nil, table|nil
function EnsureGangAccess(source, requireBoss)
    local player = GetPlayer(source)
    if not player then return nil end

    local gangName, grade, gang = GetPlayerGang(player)
    if not gangName then
        TriggerClientEvent('ox_lib:notify', source, {
            title = Locale('menu_title'),
            description = Locale('no_gang'),
            type = 'error',
        })
        return nil
    end

    if requireBoss and not IsAdmin(source) and not IsBossGrade(gangName, grade) then
        TriggerClientEvent('ox_lib:notify', source, {
            title = Locale('menu_title'),
            description = Locale('not_boss'),
            type = 'error',
        })
        return nil
    end

    return player, gangName, grade, gang
end

---@param gangName string
---@return table
function GetGangStashSettings(gangName)
    local gangCfg = Config.Gangs[gangName] or {}
    local overrides = gangCfg.stashes or {}
    local settings = {}

    for stashType, defaults in pairs(Config.StashDefaults) do
        local override = overrides[stashType] or {}
        settings[stashType] = {
            slots = override.slots or defaults.slots,
            weight = override.weight or defaults.weight,
            label = override.label or defaults.label,
            minGrade = override.minGrade ~= nil and override.minGrade or defaults.minGrade,
            requireBoss = override.requireBoss ~= nil and override.requireBoss or defaults.requireBoss,
        }
    end

    return settings
end

---@param source number
---@param message string
---@param nType string
function Notify(source, message, nType)
    TriggerClientEvent('ox_lib:notify', source, {
        title = Locale('menu_title'),
        description = message,
        type = nType or 'inform',
    })
end

MySQL.ready(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `dj_gang_stashes` (
            `id` INT NOT NULL AUTO_INCREMENT,
            `gang` VARCHAR(64) NOT NULL,
            `stash_type` VARCHAR(32) NOT NULL,
            `label` VARCHAR(100) DEFAULT NULL,
            `coords` LONGTEXT NOT NULL,
            `size` LONGTEXT DEFAULT NULL,
            `rotation` FLOAT NOT NULL DEFAULT 0,
            `slots` INT DEFAULT NULL,
            `weight` INT DEFAULT NULL,
            `created_by` VARCHAR(64) DEFAULT NULL,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            KEY `idx_gang` (`gang`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `dj_gang_money` (
            `gang` VARCHAR(64) NOT NULL,
            `balance` BIGINT NOT NULL DEFAULT 0,
            `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`gang`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `dj_gang_money_logs` (
            `id` INT NOT NULL AUTO_INCREMENT,
            `gang` VARCHAR(64) NOT NULL,
            `citizenid` VARCHAR(64) NOT NULL,
            `action` VARCHAR(32) NOT NULL,
            `amount` BIGINT NOT NULL,
            `balance_after` BIGINT NOT NULL,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            KEY `idx_gang_logs` (`gang`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `dj_gang_ranks` (
            `gang` VARCHAR(64) NOT NULL,
            `grade` INT NOT NULL,
            `name` VARCHAR(64) NOT NULL,
            `isboss` TINYINT(1) NOT NULL DEFAULT 0,
            `bankAuth` TINYINT(1) NOT NULL DEFAULT 0,
            PRIMARY KEY (`gang`, `grade`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])

    LoadPersistedRanks()
    RegisterAllStashes()
    LoadStashLocations()
end)

lib.callback.register('dj_gang:server:getMenuData', function(source)
    local player, gangName, grade, gang = EnsureGangAccess(source, false)
    if not player then return nil end

    local isBoss = IsBossGrade(gangName, grade) or IsAdmin(source)
    local bankAuth = HasBankAuth(gangName, grade) or IsAdmin(source)
    local balance = GetGangBalance(gangName)
    local ranks = GetGangRanks(gangName)
    local members = GetGangMemberList(gangName)
    local canPlace = IsAdmin(source)
        or (Config.PlacePermission ~= 'admin' and isBoss)
    local bossSettings = GetGangStashSettings(gangName).boss
    local canBossStash = isBoss
        or (bossSettings and not bossSettings.requireBoss and bankAuth)
        or (bossSettings and bossSettings.minGrade and grade >= bossSettings.minGrade)

    return {
        gang = gangName,
        label = gang.label or gangName,
        grade = grade,
        gradeName = gang.grade and gang.grade.name or tostring(grade),
        isBoss = isBoss,
        bankAuth = bankAuth,
        canBossStash = canBossStash or IsAdmin(source),
        canDeposit = grade >= (Config.MoneyDepositGrade or 0),
        canWithdraw = (not Config.MoneyWithdrawRequiresBankAuth) or bankAuth,
        canPlace = canPlace,
        balance = balance,
        ranks = ranks,
        members = members,
        stashSettings = GetGangStashSettings(gangName),
    }
end)

lib.callback.register('dj_gang:server:getNearbyPlayers', function(source)
    local player, gangName = EnsureGangAccess(source, true)
    if not player then return {} end

    local ped = GetPlayerPed(source)
    if ped == 0 then return {} end

    local coords = GetEntityCoords(ped)
    local nearby = {}

    for _, id in ipairs(GetPlayers()) do
        local targetId = tonumber(id)
        if targetId and targetId ~= source then
            local targetPed = GetPlayerPed(targetId)
            if targetPed ~= 0 then
                local dist = #(coords - GetEntityCoords(targetPed))
                if dist <= Config.RecruitDistance then
                    local target = GetPlayer(targetId)
                    if target then
                        local tGang = target.PlayerData.gang
                        if not tGang or tGang.name == 'none' or tGang.name ~= gangName then
                            nearby[#nearby + 1] = {
                                source = targetId,
                                citizenid = target.PlayerData.citizenid,
                                name = ('%s %s'):format(
                                    target.PlayerData.charinfo.firstname,
                                    target.PlayerData.charinfo.lastname
                                ),
                            }
                        end
                    end
                end
            end
        end
    end

    return nearby
end)

RegisterNetEvent('dj_gang:server:openMenuFallback', function()
    local src = source
    local player = EnsureGangAccess(src, false)
    if not player then return end
    TriggerClientEvent('dj_gang:client:openMenu', src)
end)

print(('[^2%s^7] Gang management loaded'):format(resourceName))