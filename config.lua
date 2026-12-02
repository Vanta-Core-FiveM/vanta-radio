Config = {}

Config.RadioItem = 'radio'  -- Needed to use the radio and to stay on a channel (checked on the server)
Config.MaxFrequency = 500   -- Channels go from 0.01 to this, in steps of 0.01
Config.OpenKey = ''         -- Optional key to open the radio (e.g. 'F9'); empty: use the item

--[[
    Restricted channels, enforced on the server (pma-voice's addChannelCheck, plus a check every few seconds).
    A whole number covers its sub-channels too: [1] also restricts 1.01 to 1.99.

    [channel] = {
        jobs = { 'police', 'leo' },   -- job names or job types, on duty
        gangs = { 'ballas' },         -- gang names
    }
]]
Config.RestrictedChannels = {}
for channel = 1, 10 do
    Config.RestrictedChannels[channel] = { jobs = { 'police', 'leo', 'ambulance', 'ems' } }
end

Config.CheckInterval = 3000 -- How often (ms) the server re-checks everyone on a channel (item, duty, down)
