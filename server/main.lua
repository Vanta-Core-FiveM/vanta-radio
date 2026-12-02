-- vanta-radio server. The radio channel is decided here: joining goes through the server, which checks the
-- radio item, the channel and who may use it, then puts the player on it with pma-voice. Restricted channels
-- also get pma-voice channel checks (a client can call pma-voice's own join event directly), and everyone on a
-- channel is checked again every few seconds, so dropping the radio, going off duty or going down takes you off.

Core = exports['vanta-core']:GetCoreObject()
AddEventHandler('Vanta:Server:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

Radio = {}

local function now() return GetGameTimer() end

local function notify(src, key, kind, subs)
    TriggerClientEvent('Vanta:Notify', src, Lang:t(key, subs), kind or 'error')
end

local function inventory()
    local name = Core.Config and Core.Config.Integrations and Core.Config.Integrations.Inventory or 'vanta-inventory'
    return exports[name]
end

--- A channel rounded to 0.01 the way the page does it, or nil when out of range.
local function normalize(channel)
    channel = tonumber(channel)
    if not channel or channel ~= channel then return nil end -- NaN
    local hundredths = math.floor(channel * 100 + 0.5)
    if hundredths < 1 or hundredths > Config.MaxFrequency * 100 then return nil end
    return hundredths / 100
end
Radio.Normalize = normalize

--- The restriction that covers a channel: its own, or its whole number's (1.5 is covered by [1]).
local function restrictionFor(channel)
    return Config.RestrictedChannels[channel] or Config.RestrictedChannels[math.floor(channel)]
end

local function listHas(list, a, b)
    for _, v in ipairs(list or {}) do if v == a or (b and v == b) then return true end end
    return false
end

local function hasRadio(src)
    local ok, res = pcall(function() return inventory():HasItem(src, Config.RadioItem, 1) end)
    return ok and res == true
end
Radio.HasRadio = hasRadio

--- Whether a player may be on a channel right now (nil, reason when not).
local function canUse(src, channel)
    local P = Core.Functions.GetPlayer(src)
    if not P then return false, 'error.invalid_radio' end
    local meta = P.PlayerData.metadata or {}
    if meta.isdead or meta.inlaststand then return false, 'error.cant_use' end
    if not hasRadio(src) then return false, 'error.no_radio' end
    local rule = restrictionFor(channel)
    if rule then
        local job, gang = P.PlayerData.job or {}, P.PlayerData.gang or {}
        local jobOk = job.onduty and listHas(rule.jobs, job.name, job.type)
        local gangOk = listHas(rule.gangs, gang.name)
        if not jobOk and not gangOk then return false, 'error.restricted_channel' end
    end
    return true
end
Radio.CanUse = canUse

local onChannel = {} -- [src] = channel (what we put them on)

local function setChannel(src, channel)
    onChannel[src] = channel ~= 0 and channel or nil
    exports['pma-voice']:setPlayerRadio(src, channel)
end

local function kick(src, key)
    setChannel(src, 0)
    TriggerClientEvent('vanta-radio:client:Left', src)
    if key then notify(src, key) end
end
Radio.Kick = kick

local lastJoin = {}

Core.Functions.CreateCallback('vanta-radio:server:Join', function(source, cb, channel)
    local src = source
    if lastJoin[src] and now() - lastJoin[src] < 500 then return cb({ error = Lang:t('error.slow_down') }) end
    lastJoin[src] = now()
    channel = normalize(channel)
    if not channel then return cb({ error = Lang:t('error.invalid_radio') }) end
    local ok, err = canUse(src, channel)
    if not ok then return cb({ error = Lang:t(err) }) end
    setChannel(src, channel)
    cb({ channel = channel })
end)

RegisterNetEvent('vanta-radio:server:Leave', function()
    local src = source
    if onChannel[src] or (Player(src).state.radioChannel or 0) ~= 0 then setChannel(src, 0) end
end)

Core.Functions.CreateUseableItem(Config.RadioItem, function(source)
    TriggerClientEvent('qb-radio:use', source)
end)

-- pma-voice checks restricted channels itself, so its own join event can't skip them. Every 0.01 step of a
-- restricted whole number gets the same check.
local function registerChecks()
    if GetResourceState('pma-voice') ~= 'started' then return end
    for channel in pairs(Config.RestrictedChannels) do
        local steps = (channel == math.floor(channel)) and 99 or 0
        for i = 0, steps do
            local c = (math.floor(channel) * 100 + i) / 100
            if steps == 0 then c = channel end
            exports['pma-voice']:addChannelCheck(c, function(source)
                return (canUse(source, c))
            end)
        end
    end
end
Radio.RegisterChecks = registerChecks

AddEventHandler('onResourceStart', function(resource)
    if resource == GetCurrentResourceName() or resource == 'pma-voice' then registerChecks() end
end)

-- Everyone on a radio channel, however they got there (pma-voice's own event included), is checked again:
-- no radio item, down, off duty for a restricted channel, or a channel off the 0.01 grid takes them off.
function Radio.Sweep()
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local channel = tonumber(Player(src).state.radioChannel) or 0
        if channel ~= 0 then
            local fixed = normalize(channel)
            local ok, err = false, 'error.invalid_radio'
            if fixed == channel then ok, err = canUse(src, channel) end
            if not ok then kick(src, err) end
        end
    end
end

CreateThread(function()
    while true do
        Wait(Config.CheckInterval)
        Radio.Sweep()
    end
end)

AddEventHandler('playerDropped', function()
    onChannel[source], lastJoin[source] = nil, nil
end)
