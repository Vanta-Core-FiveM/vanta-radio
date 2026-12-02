-- vanta-radio client: the handheld radio. Joining asks the server (which checks the item, the channel and who
-- may use it, and moves you with pma-voice); volume is local.

local Core = exports['vanta-core']:GetCoreObject()
RegisterNetEvent('Vanta:Client:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local isOpen = false
local channel = 0
local volume = 50
local radioProp = 0

local function notify(text, kind) Core.Functions.Notify(text, kind) end

local function label(ch) return ('%.2f MHz'):format(ch) end

local function toggleAnimation(on)
    local ped = PlayerPedId()
    if on then
        RequestAnimDict('cellphone@')
        local timeout = GetGameTimer() + 3000
        while not HasAnimDictLoaded('cellphone@') and GetGameTimer() < timeout do Wait(10) end
        TaskPlayAnim(ped, 'cellphone@', 'cellphone_text_read_base', 2.0, 3.0, -1, 49, 0, false, false, false)
        local model = `prop_cs_hand_radio`
        RequestModel(model)
        while not HasModelLoaded(model) and GetGameTimer() < timeout do Wait(10) end
        radioProp = CreateObject(model, 1.0, 1.0, 1.0, true, true, false)
        AttachEntityToEntity(radioProp, ped, GetPedBoneIndex(ped, 57005), 0.14, 0.01, -0.02, 110.0, 120.0, -15.0, true, false, false, false, 2, true)
        SetModelAsNoLongerNeeded(model)
    else
        StopAnimTask(ped, 'cellphone@', 'cellphone_text_read_base', 1.0)
        if radioProp ~= 0 then
            DeleteObject(radioProp)
            radioProp = 0
        end
    end
end

local function state()
    return { channel = channel, volume = volume, max = Config.MaxFrequency }
end

local function setOpen(open)
    if open == isOpen then return end
    isOpen = open
    SetNuiFocus(open, open)
    toggleAnimation(open)
    SendNUIMessage({ action = open and 'open' or 'close', state = state() })
end

local function join(ch)
    local res = Core.Functions.TriggerCallback('vanta-radio:server:Join', ch)
    if not res or res.error then
        notify(res and res.error or Lang:t('error.invalid_radio'), 'error')
        return false
    end
    channel = res.channel
    exports['pma-voice']:setVoiceProperty('radioEnabled', true)
    notify(Lang:t('success.joined_radio', { channel = label(channel) }), 'success')
    return true
end

local function leave(quiet)
    if channel == 0 then
        if not quiet then notify(Lang:t('error.not_on_radio'), 'error') end
        return
    end
    channel = 0
    TriggerServerEvent('vanta-radio:server:Leave')
    exports['pma-voice']:setVoiceProperty('radioEnabled', false)
    TriggerEvent('InteractSound_CL:PlayOnOne', 'click', 0.6)
    if not quiet then notify(Lang:t('info.you_leave'), 'primary') end
end

RegisterNetEvent('qb-radio:use', function() setOpen(not isOpen) end)
RegisterNetEvent('qb-radio:onRadioDrop', function() leave(true) end)

-- The server took us off (no radio, down, off duty)
RegisterNetEvent('vanta-radio:client:Left', function()
    channel = 0
    exports['pma-voice']:setVoiceProperty('radioEnabled', false)
    if isOpen then SendNUIMessage({ action = 'state', state = state() }) end
end)

RegisterNetEvent('Vanta:Client:OnPlayerUnload', function()
    leave(true)
    setOpen(false)
end)

if Config.OpenKey ~= '' then
    RegisterCommand('radio', function()
        if isOpen then return setOpen(false) end
        if Core.Functions.HasItem(Config.RadioItem, 1) then setOpen(true) end
    end, false)
    RegisterKeyMapping('radio', Lang:t('info.command'), 'keyboard', Config.OpenKey)
end

exports('IsRadioOn', function() return channel ~= 0 end)

-- ── Page ───────────────────────────────────────────────────────────────────

RegisterNUICallback('join', function(data, cb)
    local ch = tonumber(type(data) == 'table' and data.channel)
    if ch and math.floor(ch * 100 + 0.5) / 100 == channel then
        notify(Lang:t('error.you_on_radio'), 'error')
    elseif ch then
        join(ch)
    end
    cb(state())
end)

RegisterNUICallback('step', function(data, cb)
    local dir = type(data) == 'table' and tonumber(data.dir) or 0
    if channel ~= 0 and (dir == 1 or dir == -1) then join(math.floor(channel) + dir) end
    cb(state())
end)

RegisterNUICallback('leave', function(_, cb)
    leave(false)
    cb(state())
end)

RegisterNUICallback('volume', function(data, cb)
    local dir = type(data) == 'table' and tonumber(data.dir) or 0
    local nextVolume = math.max(5, math.min(100, volume + (dir > 0 and 5 or -5)))
    if nextVolume ~= volume then
        volume = nextVolume
        exports['pma-voice']:setRadioVolume(volume)
    end
    cb(state())
end)

RegisterNUICallback('close', function(_, cb)
    setOpen(false)
    cb('ok')
end)

RegisterNUICallback('vantaAccent', function(_, cb) cb({ accent = exports['vanta-core']:GetUIAccent() }) end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if isOpen then SetNuiFocus(false, false) toggleAnimation(false) end
end)
