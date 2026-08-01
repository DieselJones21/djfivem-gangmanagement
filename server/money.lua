---@param gangName string
---@return number
function GetGangBalance(gangName)
    local row = MySQL.single.await('SELECT balance FROM dj_gang_money WHERE gang = ?', { gangName })
    return row and tonumber(row.balance) or 0
end

---@param gangName string
---@param amount number
local function ensureAccount(gangName, amount)
    MySQL.query.await([[
        INSERT INTO dj_gang_money (gang, balance) VALUES (?, ?)
        ON DUPLICATE KEY UPDATE gang = gang
    ]], { gangName, amount or 0 })
end

---@param gangName string
---@param citizenid string
---@param action string
---@param amount number
---@param balanceAfter number
local function logMoney(gangName, citizenid, action, amount, balanceAfter)
    MySQL.insert.await([[
        INSERT INTO dj_gang_money_logs (gang, citizenid, action, amount, balance_after)
        VALUES (?, ?, ?, ?, ?)
    ]], { gangName, citizenid, action, amount, balanceAfter })
end

---@param source number
---@param amount number
---@param action 'deposit'|'withdraw'
local function handleMoney(source, amount, action)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then
        Notify(source, Locale('invalid_amount'), 'error')
        return false
    end

    local player, gangName, grade = EnsureGangAccess(source, false)
    if not player then return false end

    if action == 'deposit' and grade < (Config.MoneyDepositGrade or 0) and not IsAdmin(source) then
        Notify(source, Locale('not_boss'), 'error')
        return false
    end

    if action == 'withdraw' then
        local allowed = (not Config.MoneyWithdrawRequiresBankAuth) or HasBankAuth(gangName, grade) or IsAdmin(source)
        if not allowed then
            Notify(source, Locale('not_boss'), 'error')
            return false
        end
    end

    ensureAccount(gangName, 0)
    local moneyType = Config.PlayerMoneyType or 'cash'

    if action == 'deposit' then
        local playerMoney = player.Functions.GetMoney(moneyType) or 0
        if playerMoney < amount then
            Notify(source, Locale('money_fail'), 'error')
            return false
        end

        if not player.Functions.RemoveMoney(moneyType, amount, 'gang-deposit') then
            Notify(source, Locale('money_fail'), 'error')
            return false
        end

        MySQL.update.await('UPDATE dj_gang_money SET balance = balance + ? WHERE gang = ?', { amount, gangName })
        local balance = GetGangBalance(gangName)
        logMoney(gangName, player.PlayerData.citizenid, 'deposit', amount, balance)
        Notify(source, Locale('deposit_ok', amount), 'success')
        return true, balance
    end

    local balance = GetGangBalance(gangName)
    if balance < amount then
        Notify(source, Locale('money_fail'), 'error')
        return false
    end

    local updated = MySQL.update.await(
        'UPDATE dj_gang_money SET balance = balance - ? WHERE gang = ? AND balance >= ?',
        { amount, gangName, amount }
    )

    if not updated or updated < 1 then
        Notify(source, Locale('money_fail'), 'error')
        return false
    end

    if not player.Functions.AddMoney(moneyType, amount, 'gang-withdraw') then
        MySQL.update.await('UPDATE dj_gang_money SET balance = balance + ? WHERE gang = ?', { amount, gangName })
        Notify(source, Locale('money_fail'), 'error')
        return false
    end

    balance = GetGangBalance(gangName)
    logMoney(gangName, player.PlayerData.citizenid, 'withdraw', amount, balance)
    Notify(source, Locale('withdraw_ok', amount), 'success')
    return true, balance
end

lib.callback.register('dj_gang:server:moneyAction', function(source, action, amount)
    if action ~= 'deposit' and action ~= 'withdraw' then
        return false, nil
    end
    local ok, balance = handleMoney(source, amount, action)
    return ok == true, balance
end)

exports('GetGangBalance', GetGangBalance)
exports('AddGangMoney', function(gangName, amount)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 or not gangName then return false end
    ensureAccount(gangName, 0)
    MySQL.update.await('UPDATE dj_gang_money SET balance = balance + ? WHERE gang = ?', { amount, gangName })
    return true, GetGangBalance(gangName)
end)
exports('RemoveGangMoney', function(gangName, amount)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 or not gangName then return false end
    local updated = MySQL.update.await(
        'UPDATE dj_gang_money SET balance = balance - ? WHERE gang = ? AND balance >= ?',
        { amount, gangName, amount }
    )
    if not updated or updated < 1 then return false end
    return true, GetGangBalance(gangName)
end)