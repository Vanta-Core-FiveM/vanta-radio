-- Tests for vanta-radio's server, run with stock Lua 5.4 against fake natives, a fake Vanta Core and a fake
-- pma-voice (which behaves like pma-voice 6.6: channel checks keyed by the exact channel number).
-- Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local now = 0
function GetGameTimer() return now end
function Wait() end
function CreateThread() end
function GetConvar(_, d) return d end
function GetCurrentResourceName() return 'vanta-radio' end
function GetResourceState(name) return name == 'pma-voice' and 'started' or 'missing' end
local online = {}
function GetPlayers() local l = {} for id in pairs(online) do l[#l + 1] = tostring(id) end return l end
local pstate = {}
function Player(src) pstate[src] = pstate[src] or {} return { state = pstate[src] } end

local sent = {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
local net, handlers = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = handlers[name] or {} table.insert(handlers[name], fn) end

-- ── fake pma-voice ──
local checks = {}
local voice = {}
function voice.addChannelCheck(_, channel, cb) assert(type(channel) == 'number') checks[channel] = cb end
function voice.setPlayerRadio(_, src, channel)
    channel = tonumber(channel)
    if channel ~= 0 and checks[channel] and not checks[channel](src) then pstate[src].radioChannel = 0 return end
    pstate[src].radioChannel = channel
end
-- what a cheater does: pma-voice's own net event
local function pmaJoin(src, channel) voice.setPlayerRadio(nil, src, channel) end

-- ── fake core and inventory ──
local players, callbacks, usable, items = {}, {}, {}, {}
local Core = { Functions = {}, Config = { Integrations = { Inventory = 'vanta-inventory' } } }
function Core.Functions.GetPlayer(id) return players[tonumber(id)] end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
function Core.Functions.CreateUseableItem(name, fn) usable[name] = fn end
exports = setmetatable({}, {
    __call = function(_, name, fn) _G['export_' .. name] = fn end,
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return { HasItem = function(_, src, item) return (items[src] or {})[item] == true end } end
        if name == 'pma-voice' then return voice end
    end,
})

local function join(id, job, gang)
    online[id] = true
    players[id] = { PlayerData = { source = id, metadata = {}, job = job or { name = 'unemployed', onduty = false }, gang = gang or { name = 'none' } } }
    items[id] = { radio = true }
    pstate[id] = { radioChannel = 0 }
end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')
for _, fn in ipairs(handlers.onResourceStart) do fn('vanta-radio') end

local function ask(src, channel)
    local r
    callbacks['vanta-radio:server:Join'](src, function(v) r = v end, channel)
    now = now + 1000
    return r
end
local function chan(src) return pstate[src].radioChannel end

join(1)
join(2, { name = 'police', type = 'leo', onduty = true })
join(3, { name = 'sheriff', type = 'leo', onduty = true })
join(4, { name = 'ambulance', type = 'ems', onduty = false })
join(5, nil, { name = 'ballas' })

-- ── restricted channels on the server, through pma-voice ──
check('pma-voice has a check on every restricted channel', checks[1] and checks[10] and checks[1.5] and checks[10.99] and not checks[11])
pmaJoin(1, 1)
check('a civilian calling pma-voice\'s join event directly can\'t get on police channel 1 (qb only checked whole channels)', chan(1) == 0)
pmaJoin(1, tonumber('1.5'))
check('nor on its sub-channel 1.5 (qb left every decimal channel open)', chan(1) == 0)
local r = ask(1, 3)
check('joining through the radio is refused too', r.error and chan(1) == 0)
r = ask(2, 1)
check('on-duty police join channel 1', r.channel == 1 and chan(2) == 1)
r = ask(3, '2.35')
check('leo-type jobs count (sheriff)', r.channel == 2.35 and chan(3) == 2.35)
r = ask(4, 1)
check('off-duty EMS can\'t', r.error and chan(4) == 0)
r = ask(1, 42.123)
check('anyone joins a public channel, rounded to 0.01', r.channel == 42.12 and chan(1) == 42.12)

-- ── the radio item ──
items[5].radio = nil
r = ask(5, 50)
check('no radio item, no radio', r.error and chan(5) == 0)
items[5].radio = true
ask(5, 50)
items[5].radio = nil
Radio.Sweep()
check('dropping the radio takes you off the channel', chan(5) == 0)
pmaJoin(5, 77)
Radio.Sweep()
check('joining with pma-voice\'s own event without a radio gets you kicked within seconds', chan(5) == 0)
items[5].radio = true

-- ── losing access ──
players[2].PlayerData.job.onduty = false
Radio.Sweep()
check('going off duty takes you off a restricted channel', chan(2) == 0)
players[2].PlayerData.job.onduty = true
players[3].PlayerData.metadata.isdead = true
Radio.Sweep()
check('being down takes you off the radio', chan(3) == 0)
players[3].PlayerData.metadata.isdead = false
pmaJoin(1, 42.12345)
Radio.Sweep()
check('channels off the 0.01 grid are kicked (they could dodge per-channel checks)', chan(1) == 0)

-- ── bad input ──
for _, bad in ipairs({ 0, -5, 501, 'abc', 0 / 0, math.huge, {} }) do
    r = ask(1, bad)
    check('refuses channel ' .. tostring(bad), r.error ~= nil)
end
callbacks['vanta-radio:server:Join'](1, function(v) r = v end, 30)
callbacks['vanta-radio:server:Join'](1, function(v) r = v end, 31)
check('joins are rate limited', r.error ~= nil)
now = now + 1000

-- ── gangs ──
Config.RestrictedChannels[300] = { gangs = { 'ballas' } }
check('gang channels: the gang gets in', ask(5, 300.4).channel == 300.4)
check('others don\'t', ask(1, 300).error ~= nil)

-- ── leaving and the item ──
_G.source = 5 net['vanta-radio:server:Leave']() _G.source = nil
check('leaving', chan(5) == 0)
sent = {}
usable.radio(1)
check('using the radio item opens the radio', sent[1] and sent[1].name == 'qb-radio:use' and sent[1].target == 1)

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
    for key in src:gmatch("'(error%.[%w_]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
