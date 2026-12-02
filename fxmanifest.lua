fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-diving'
author 'Vanta Core (based on qb-diving by Kakarot)'
description 'Diving for Vanta Core: rotating dive sites, coral, diving gear and air, and the coral buyer, all decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-diving'

-- Resources and configs that refer to qb-diving keep working.
provide 'qb-diving'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua',
    'config.lua',
}

-- No PolyZone needed: lib/zones.lua does the box checks and the coral buyer is in the page.
client_scripts {
    'lib/client.lua',
    'lib/zones.lua',
    'client/main.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/counter.css',
    'html/app.js',
}

dependency 'vanta-core'
