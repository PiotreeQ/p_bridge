fx_version 'cerulean'
game 'gta5'
author 'pScripts [tebex.pscripts.store]'
lua54 'yes'
description 'pScripts - Official Bridge'
version '1.5.1'

client_scripts {
    'client/main.lua',
    'client/utils.lua',
    'client/cache.lua',
    'client/marker.lua',
    'client/setup.lua',
    'client/appearance/*.lua',
    'client/carkeys/*.lua',
    'client/framework/*.lua',
    'client/inventory/*.lua',
    'client/notify/*.lua',
    'client/progress/*.lua',
    'client/target/*.lua',
    'client/bossmenu/*.lua',
    'client/fuel/*.lua',
    'client/dispatch/*.lua',
    'client/textui/*.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/debug.lua',
    'server/logs.lua',
    'server/diag.lua', -- /pdiag
    'server/framework/*.lua',
    'server/vehicles/*.lua',
    'server/inventory_utils.lua', -- shared helpers for the inventory adapters
    'server/inventory/*.lua',
    'server/dispatch/*.lua',
    'server/notify/*.lua',
    'server/society/*.lua',
    'server/guard.lua', -- wraps the adapters' removeMoney / removeItem
    'server/fallbacks.lua' -- last: what an adapter lacks, built from what every adapter has
}

shared_scripts {
    'config.lua',
    '@ox_lib/init.lua',
}

files {
    'imports.lua'
}