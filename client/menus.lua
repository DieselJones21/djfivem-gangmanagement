---@param amount number
---@return string
local function formatMoney(amount)
    amount = math.floor(tonumber(amount) or 0)
    if lib and lib.math and lib.math.groupdigits then
        return lib.math.groupdigits(amount)
    end
    local formatted = tostring(amount)
    while true do
        local k
        formatted, k = formatted:gsub('^(-?%d+)(%d%d%d)', '%1,%2')
        if k == 0 then break end
    end
    return formatted
end

local function moneyDialog(action)
    local input = lib.inputDialog(Locale(action == 'deposit' and 'menu_deposit' or 'menu_withdraw'), {
        { type = 'number', label = Locale('input_amount'), required = true, min = 1 },
    })
    if not input or not input[1] then return end

    local ok = lib.callback.await('dj_gang:server:moneyAction', false, action, input[1])
    if ok then
        OpenMoneyMenu()
    end
end

function OpenMoneyMenu()
    local data = FetchMenuData()
    if not data then return end

    local options = {
        {
            title = Locale('menu_balance', formatMoney(data.balance)),
            icon = 'fa-solid fa-wallet',
            readOnly = true,
        },
    }

    if data.canDeposit then
        options[#options + 1] = {
            title = Locale('menu_deposit'),
            icon = 'fa-solid fa-arrow-down',
            onSelect = function()
                moneyDialog('deposit')
            end,
        }
    end

    if data.canWithdraw then
        options[#options + 1] = {
            title = Locale('menu_withdraw'),
            icon = 'fa-solid fa-arrow-up',
            onSelect = function()
                moneyDialog('withdraw')
            end,
        }
    end

    lib.registerContext({
        id = 'dj_gang_money',
        title = Locale('menu_money'),
        menu = 'dj_gang_main',
        options = options,
    })
    lib.showContext('dj_gang_money')
end

function OpenStashMenu()
    local data = FetchMenuData()
    if not data then return end

    local options = {
        {
            title = Locale('menu_shared_stash'),
            description = ('%s slots / %sg'):format(data.stashSettings.shared.slots, data.stashSettings.shared.weight),
            icon = 'fa-solid fa-boxes-stacked',
            onSelect = function()
                TriggerServerEvent('dj_gang:server:openStash', 'shared')
            end,
        },
        {
            title = Locale('menu_personal_stash'),
            description = ('%s slots / %sg'):format(data.stashSettings.personal.slots, data.stashSettings.personal.weight),
            icon = 'fa-solid fa-box',
            onSelect = function()
                TriggerServerEvent('dj_gang:server:openStash', 'personal')
            end,
        },
    }

    if data.canBossStash or data.isBoss then
        options[#options + 1] = {
            title = Locale('menu_boss_stash'),
            description = ('%s slots / %sg'):format(data.stashSettings.boss.slots, data.stashSettings.boss.weight),
            icon = 'fa-solid fa-vault',
            onSelect = function()
                TriggerServerEvent('dj_gang:server:openStash', 'boss')
            end,
        }
    end

    lib.registerContext({
        id = 'dj_gang_stashes',
        title = Locale('menu_stashes'),
        menu = 'dj_gang_main',
        options = options,
    })
    lib.showContext('dj_gang_stashes')
end

local function sortedRanks(ranks)
    local list = {}
    for grade, data in pairs(ranks or {}) do
        list[#list + 1] = {
            grade = grade,
            name = data.name,
            isboss = data.isboss,
            bankAuth = data.bankAuth,
        }
    end
    table.sort(list, function(a, b) return a.grade < b.grade end)
    return list
end

function OpenMembersMenu()
    local data = FetchMenuData()
    if not data or not data.isBoss then
        Notify(Locale('not_boss'), 'error')
        return
    end

    local options = {
        {
            title = Locale('menu_recruit'),
            icon = 'fa-solid fa-user-plus',
            onSelect = function()
                local nearby = lib.callback.await('dj_gang:server:getNearbyPlayers', false) or {}
                if #nearby == 0 then
                    Notify(Locale('not_near'), 'error')
                    return
                end

                local playerOptions = {}
                for _, p in ipairs(nearby) do
                    playerOptions[#playerOptions + 1] = {
                        title = p.name,
                        description = ('ID: %s'):format(p.source),
                        onSelect = function()
                            local ranks = sortedRanks(data.ranks)
                            local rankOptions = {}
                            for _, rank in ipairs(ranks) do
                                rankOptions[#rankOptions + 1] = {
                                    title = ('[%s] %s'):format(rank.grade, rank.name),
                                    onSelect = function()
                                        lib.callback.await('dj_gang:server:recruit', false, p.source, rank.grade)
                                        OpenMembersMenu()
                                    end,
                                }
                            end
                            lib.registerContext({
                                id = 'dj_gang_recruit_rank',
                                title = Locale('select_rank'),
                                menu = 'dj_gang_members',
                                options = rankOptions,
                            })
                            lib.showContext('dj_gang_recruit_rank')
                        end,
                    }
                end

                lib.registerContext({
                    id = 'dj_gang_recruit',
                    title = Locale('select_player'),
                    menu = 'dj_gang_members',
                    options = playerOptions,
                })
                lib.showContext('dj_gang_recruit')
            end,
        },
    }

    for _, member in ipairs(data.members or {}) do
        options[#options + 1] = {
            title = member.name,
            description = ('%s%s'):format(member.rankName, member.online and ' • Online' or ' • Offline'),
            icon = member.online and 'fa-solid fa-user-check' or 'fa-solid fa-user',
            arrow = true,
            onSelect = function()
                lib.registerContext({
                    id = 'dj_gang_member_actions',
                    title = member.name,
                    menu = 'dj_gang_members',
                    options = {
                        {
                            title = Locale('menu_set_rank'),
                            icon = 'fa-solid fa-ranking-star',
                            onSelect = function()
                                local rankOptions = {}
                                for _, rank in ipairs(sortedRanks(data.ranks)) do
                                    rankOptions[#rankOptions + 1] = {
                                        title = ('[%s] %s'):format(rank.grade, rank.name),
                                        onSelect = function()
                                            lib.callback.await('dj_gang:server:setRank', false, member.citizenid, rank.grade)
                                            OpenMembersMenu()
                                        end,
                                    }
                                end
                                lib.registerContext({
                                    id = 'dj_gang_set_rank',
                                    title = Locale('select_rank'),
                                    menu = 'dj_gang_member_actions',
                                    options = rankOptions,
                                })
                                lib.showContext('dj_gang_set_rank')
                            end,
                        },
                        {
                            title = Locale('menu_kick'),
                            icon = 'fa-solid fa-user-minus',
                            onSelect = function()
                                local confirm = lib.alertDialog({
                                    header = Locale('menu_kick'),
                                    content = Locale('confirm_kick', member.name),
                                    centered = true,
                                    cancel = true,
                                    labels = { confirm = Locale('yes'), cancel = Locale('no') },
                                })
                                if confirm == 'confirm' then
                                    lib.callback.await('dj_gang:server:kick', false, member.citizenid)
                                    OpenMembersMenu()
                                end
                            end,
                        },
                    },
                })
                lib.showContext('dj_gang_member_actions')
            end,
        }
    end

    lib.registerContext({
        id = 'dj_gang_members',
        title = Locale('menu_members'),
        menu = 'dj_gang_main',
        options = options,
    })
    lib.showContext('dj_gang_members')
end

function OpenRanksMenu()
    local data = FetchMenuData()
    if not data or not data.isBoss then
        Notify(Locale('not_boss'), 'error')
        return
    end

    local options = {
        {
            title = Locale('menu_create_rank'),
            icon = 'fa-solid fa-plus',
            onSelect = function()
                local input = lib.inputDialog(Locale('menu_create_rank'), {
                    { type = 'number', label = Locale('input_grade'), required = true, min = 0, max = 100 },
                    { type = 'input', label = Locale('input_rank_name'), required = true, max = 64 },
                    { type = 'checkbox', label = Locale('input_isboss') },
                    { type = 'checkbox', label = Locale('input_bankauth') },
                })
                if not input then return end
                lib.callback.await('dj_gang:server:createRank', false, input[1], input[2], input[3], input[4])
                OpenRanksMenu()
            end,
        },
    }

    for _, rank in ipairs(sortedRanks(data.ranks)) do
        options[#options + 1] = {
            title = ('[%s] %s'):format(rank.grade, rank.name),
            description = ('Boss: %s | Bank: %s'):format(
                rank.isboss and Locale('yes') or Locale('no'),
                rank.bankAuth and Locale('yes') or Locale('no')
            ),
            icon = 'fa-solid fa-id-badge',
            arrow = true,
            onSelect = function()
                lib.registerContext({
                    id = 'dj_gang_rank_actions',
                    title = rank.name,
                    menu = 'dj_gang_ranks',
                    options = {
                        {
                            title = Locale('menu_edit_rank'),
                            icon = 'fa-solid fa-pen',
                            onSelect = function()
                                local input = lib.inputDialog(Locale('menu_edit_rank'), {
                                    { type = 'input', label = Locale('input_rank_name'), default = rank.name, required = true, max = 64 },
                                    { type = 'checkbox', label = Locale('input_isboss'), checked = rank.isboss },
                                    { type = 'checkbox', label = Locale('input_bankauth'), checked = rank.bankAuth },
                                })
                                if not input then return end
                                lib.callback.await('dj_gang:server:editRank', false, rank.grade, input[1], input[2], input[3])
                                OpenRanksMenu()
                            end,
                        },
                        {
                            title = Locale('menu_delete_rank'),
                            icon = 'fa-solid fa-trash',
                            disabled = rank.grade == 0,
                            onSelect = function()
                                local confirm = lib.alertDialog({
                                    header = Locale('menu_delete_rank'),
                                    content = Locale('confirm_delete_rank', rank.name),
                                    centered = true,
                                    cancel = true,
                                    labels = { confirm = Locale('yes'), cancel = Locale('no') },
                                })
                                if confirm == 'confirm' then
                                    lib.callback.await('dj_gang:server:deleteRank', false, rank.grade)
                                    OpenRanksMenu()
                                end
                            end,
                        },
                    },
                })
                lib.showContext('dj_gang_rank_actions')
            end,
        }
    end

    lib.registerContext({
        id = 'dj_gang_ranks',
        title = Locale('menu_ranks'),
        menu = 'dj_gang_main',
        options = options,
    })
    lib.showContext('dj_gang_ranks')
end

function OpenGangMenu()
    local data = FetchMenuData()
    if not data then return end

    local options = {
        {
            title = Locale('menu_stashes'),
            description = data.label,
            icon = 'fa-solid fa-box-archive',
            arrow = true,
            onSelect = OpenStashMenu,
        },
        {
            title = Locale('menu_money'),
            description = Locale('menu_balance', formatMoney(data.balance)),
            icon = 'fa-solid fa-sack-dollar',
            arrow = true,
            onSelect = OpenMoneyMenu,
        },
    }

    if data.isBoss then
        options[#options + 1] = {
            title = Locale('menu_members'),
            icon = 'fa-solid fa-users',
            arrow = true,
            onSelect = OpenMembersMenu,
        }
        options[#options + 1] = {
            title = Locale('menu_ranks'),
            icon = 'fa-solid fa-ranking-star',
            arrow = true,
            onSelect = OpenRanksMenu,
        }
    end

    if data.canPlace then
        options[#options + 1] = {
            title = Locale('menu_place_stash'),
            icon = 'fa-solid fa-map-pin',
            onSelect = function()
                local input = lib.inputDialog(Locale('select_stash_type'), {
                    {
                        type = 'select',
                        label = Locale('select_stash_type'),
                        options = {
                            { value = 'menu', label = Locale('menu_title') },
                            { value = 'shared', label = Locale('menu_shared_stash') },
                            { value = 'boss', label = Locale('menu_boss_stash') },
                            { value = 'personal', label = Locale('menu_personal_stash') },
                        },
                        required = true,
                    },
                })
                if input and input[1] then
                    StartStashPlacement(input[1])
                end
            end,
        }
        options[#options + 1] = {
            title = Locale('menu_remove_stash'),
            icon = 'fa-solid fa-trash',
            onSelect = function()
                RemoveNearestStash()
            end,
        }
    end

    lib.registerContext({
        id = 'dj_gang_main',
        title = ('%s — %s'):format(Locale('menu_title'), data.label),
        options = options,
    })
    lib.showContext('dj_gang_main')
end