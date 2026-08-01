PlayerGang = nil
MenuData = nil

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

---@param message string
---@param nType? string
function Notify(message, nType)
    lib.notify({
        title = Locale('menu_title'),
        description = message,
        type = nType or 'inform',
    })
end

local function refreshGang()
    local data = exports.qbx_core:GetPlayerData()
    PlayerGang = data and data.gang or nil
end

CreateThread(function()
    refreshGang()
end)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', refreshGang)
RegisterNetEvent('qbx_core:client:playerLoaded', refreshGang)
RegisterNetEvent('QBCore:Client:OnGangUpdate', function(gang)
    PlayerGang = gang
end)

---@return boolean
function HasGang()
    return PlayerGang and PlayerGang.name and PlayerGang.name ~= 'none'
end

---@return table|nil
function FetchMenuData()
    MenuData = lib.callback.await('dj_gang:server:getMenuData', false)
    return MenuData
end

RegisterNetEvent('dj_gang:client:openMenu', function()
    if not HasGang() then
        Notify(Locale('no_gang'), 'error')
        return
    end
    OpenGangMenu()
end)