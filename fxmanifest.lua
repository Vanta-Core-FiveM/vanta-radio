fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-radio'
author 'Vanta Core (based on qb-radio)'
description 'Handheld radio for Vanta Core on pma-voice: the item, channels and restricted channels are checked by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-radio'

-- Resources that use qb-radio's events and IsRadioOn export keep working.
provide 'qb-radio'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua',
    'config.lua',
}
client_script 'client/main.lua'
server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/radio.css',
    'html/app.js',
}

dependencies {
    'vanta-core',
    'pma-voice',
}
