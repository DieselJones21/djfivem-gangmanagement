fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'djfivem-gangmanagement'
author 'DieselJones21'
description 'QBX gang stashes, money, ranks, and member management with ox_inventory, ox_lib, and ox_target'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'locales/en.lua',
}

client_scripts {
    'client/main.lua',
    'client/menus.lua',
    'client/targets.lua',
    'client/placement.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/permissions.lua',
    'server/stashes.lua',
    'server/money.lua',
    'server/members.lua',
    'server/ranks.lua',
}

dependencies {
    'ox_lib',
    'ox_inventory',
    'ox_target',
    'oxmysql',
    'qbx_core',
}