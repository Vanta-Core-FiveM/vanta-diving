-- Tests for vanta-diving's server, run with stock Lua 5.4 against fake natives, a fake Vanta Core and a
-- fake vanta-inventory. Usage (from the repo root): lua tools/test_server.lua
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
local V = {}
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function vector4(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, V) end
function joaat(s) return #s end
local now = 0
function GetGameTimer() return now end
function CreateThread() end
function SetTimeout(_, fn) fn() end
function GetConvar(_, d) return d end
function GetResourceState(name) return name == 'vanta-inventory' and 'started' or 'missing' end
local rolls = {}
math.random = function(a, b)
    local r = table.remove(rolls, 1)
    if r then return r end
    if a and b then return a end -- ranges: the minimum unless told otherwise
    return 0.0
end

local pos = {}
function GetPlayerPed(src) return pos[src] and src or 0 end
function GetEntityCoords(ped) return pos[ped] end

local sent = {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
function TriggerEvent() end
local net, handlers = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end
local function lastSent(name, target)
    for i = #sent, 1, -1 do if sent[i].name == name and sent[i].target == target then return sent[i] end end
end

-- ── fake inventory: slots, like vanta-inventory (RemoveItem works on one slot) ──
local bags = {}
local full = {}
local inventory = {}
function inventory:HasItem(src, item, amount)
    for _, s in pairs(bags[src] or {}) do if s.name == item and s.amount >= (amount or 1) then return true end end
    return false
end
function inventory:GetItemCount(src, item)
    local n = 0
    for _, s in pairs(bags[src] or {}) do if s.name == item then n = n + s.amount end end
    return n
end
function inventory:GetItemsByName(src, item)
    local l = {}
    for slot, s in pairs(bags[src] or {}) do if s.name == item then l[#l + 1] = { name = item, amount = s.amount, slot = slot } end end
    table.sort(l, function(a, b) return a.slot < b.slot end)
    return l
end
function inventory:AddItem(src, item, amount)
    if full[src] then return false end
    local bag = bags[src]
    bag[#bag + 1] = { name = item, amount = amount }
    return true
end
function inventory:RemoveItem(src, item, amount, slot)
    local s = bags[src][slot]
    if not s or s.name ~= item or s.amount < amount then return false end
    s.amount = s.amount - amount
    return true
end
local function give(src, item, amount, slot) bags[src][slot or (#bags[src] + 1)] = { name = item, amount = amount } end
local function count(src, item) return inventory:GetItemCount(src, item) end

-- ── fake core ──
local players, callbacks, notes = {}, {}, {}
local Core = { Functions = {}, Shared = { Items = setmetatable({}, { __index = function(_, k) return { name = k, label = k:upper(), image = k .. '.png' } end }) } }
function Core.Functions.GetPlayer(src) return players[src] end
function Core.Functions.Notify(src, text, kind) notes[#notes + 1] = { src = src, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
exports = setmetatable({}, { __index = function(_, name)
    if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
    if name == 'vanta-inventory' then return inventory end
end })


local useable, alerts = {}, {}
function Core.Functions.CreateUseableItem(name, fn) useable[name] = fn end
function TriggerEvent(name, ...) if name == 'vanta-policejob:server:Alert' then alerts[#alerts + 1] = { ... } end end

local function join(src, at)
    pos[src] = at
    bags[src] = {}
    local p = { PlayerData = { citizenid = 'C' .. src, money = { cash = 0 } }, Functions = {} }
    function p.Functions.AddMoney(kind, n) p.PlayerData.money[kind] = p.PlayerData.money[kind] + n return true end
    players[src] = p
    return p
end
local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function call(src, name, ...)
    local r, r2 = 'no answer', nil
    callbacks[name](src, function(v, v2) r, r2 = v, v2 end, ...)
    return r, r2
end
local function lastNote(src) for i = #notes, 1, -1 do if notes[i].src == src then return notes[i].text end end end
local function at(v, dx) return vector3(v.x + (dx or 0), v.y, v.z) end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
rolls = { 70, 50 } -- prices rolled at start: dendrogyra 70, antipatharia 50 (the site roll comes first)
table.insert(rolls, 1, 2) -- the first dive site: #2
loadFile('config.lua')
loadFile('server/main.lua')
local DV = Diving
rolls = {}

local A = join(1, vector3(0, 0, 0))
local B = join(2, at(Config.SellLocations[1].coords))
join(3, vector3(0, 0, 0))

-- ── the old holes ──
check('the old "give me coral" event is gone (qb gave coral to any client, anywhere, as often as it asked)', net['qb-diving:server:TakeCoral'] == nil)
check('the old "call the cops" event is gone (any client could send fake alerts with any coords)', net['qb-diving:server:CallCops'] == nil)
check('the old "remove my tube" event is gone (the client filled the tank before the server took the tube)', net['qb-diving:server:removeItemAfterFill'] == nil)

-- ── the dive site ──
local site, gone = call(1, 'vanta-diving:server:GetArea')
check('the server picks the dive site', site == 2 and next(gone) == nil)
local S = Config.CoralLocations[2]

-- ── collecting coral ──
give(1, 'diving_gear', 1)
pos[1] = at(Config.CoralLocations[1].coral[1])
check('coral from another site can\'t be collected', call(1, 'vanta-diving:server:Start', 1) == nil)
pos[1] = vector3(0, 0, 0)
check('nor from far away', call(1, 'vanta-diving:server:Start', 1) == nil)
pos[1] = at(S.coral[1], 1)
check('nor a coral that doesn\'t exist', call(1, 'vanta-diving:server:Start', 99) == nil and call(1, 'vanta-diving:server:Start', 'x') == nil)
bags[1] = {}
check('no diving gear, no coral', call(1, 'vanta-diving:server:Start', 1) == nil and lastNote(1) == Lang:t('error.not_wearing'))
give(1, 'diving_gear', 1)
rolls = { 2000, 0.99 } -- time, no police
local d = call(1, 'vanta-diving:server:Start', 1)
check('the server picks how long it takes', d == 2000)
check('no alert on a bad roll', #alerts == 0)
pos[3] = at(S.coral[1])
give(3, 'diving_gear', 1)
check('two divers can\'t collect the same coral at once', call(3, 'vanta-diving:server:Start', 1) == nil)
now = now + 500
check('collecting finished early gives nothing', call(1, 'vanta-diving:server:Finish') == false and count(1, 'dendrogyra_coral') == 0)
rolls = { 2000, 0.99 }
d = call(1, 'vanta-diving:server:Start', 1)
now = now + d
pos[1] = at(S.coral[1], 20)
check('nor finished away from the coral', call(1, 'vanta-diving:server:Finish') == false)
pos[1] = at(S.coral[1])
rolls = { 2000, 0.99 }
d = call(1, 'vanta-diving:server:Start', 1)
now = now + d
rolls = { 1, 3 } -- dendrogyra x3
check('collected after the time', call(1, 'vanta-diving:server:Finish') == true)
check('the type and amount are rolled on the server', count(1, 'dendrogyra_coral') == 3)
check('everyone is told it\'s gone', lastSent('vanta-diving:client:Coral', -1).args[1] == 1)
check('a collected coral can\'t be collected again', call(1, 'vanta-diving:server:Start', 1) == nil and call(3, 'vanta-diving:server:Start', 1) == nil)
check('and a second finish gives nothing', call(1, 'vanta-diving:server:Finish') == false and count(1, 'dendrogyra_coral') == 3)

-- police
pos[1] = at(S.coral[2])
now = now + 1000
rolls = { 2000, 0.01 }
call(1, 'vanta-diving:server:Start', 2)
check('the server alerts the police (vanta-policejob event, with the site\'s coords)', #alerts == 1 and alerts[1][1] == 1
    and alerts[1][2] == Lang:t('info.cop_msg') and alerts[1][3] == S.area)
from(1, 'vanta-diving:server:Cancel')
rolls = { 2000, 0.01 }
call(1, 'vanta-diving:server:Start', 2)
check('at most once a minute per diver', #alerts == 1)
from(1, 'vanta-diving:server:Cancel')
check('cancelling frees the coral for others', (function()
    pos[3] = at(S.coral[2])
    rolls = { 2000, 0.99 }
    local ok = call(3, 'vanta-diving:server:Start', 2) ~= nil
    from(3, 'vanta-diving:server:Cancel')
    return ok
end)())

-- full pockets keep the coral there
full[1] = true
rolls = { 2000, 0.99 }
d = call(1, 'vanta-diving:server:Start', 2)
now = now + d
rolls = { 2, 1 }
check('full pockets: nothing given, the coral stays', call(1, 'vanta-diving:server:Finish') == false and lastNote(1) == Lang:t('error.pockets_full'))
full[1] = nil

-- the site moves once it's empty
local function collect(src, k, roll)
    pos[src] = at(Config.CoralLocations[DV.Area()].coral[k])
    rolls = { 2000, 0.99 }
    now = now + (call(src, 'vanta-diving:server:Start', k) or 0)
    rolls = roll or { 2, 1 }
    local ok = call(src, 'vanta-diving:server:Finish')
    rolls = {}
    return ok
end
collect(1, 2)
rolls = {}
check('the site stays while coral is left', DV.Area() == 2)
collect(1, 3, { 2, 1, 5 }) -- last coral, then the next site roll: 5
check('when it\'s empty the server moves the site (never to the same one)', DV.Area() == 5)
local moved = lastSent('vanta-diving:client:Area', -1)
check('and tells everyone', moved and moved.args[1] == 5 and next(moved.args[2]) == nil)
check('antipatharia from the rolls', count(1, 'antipatharia_coral') == 2)

-- hourly limit (3 so far)
local limit = Config.MaxCoralPerHour
Config.MaxCoralPerHour = 3
pos[1] = at(Config.CoralLocations[5].coral[1])
check('the hourly limit stops collecting', call(1, 'vanta-diving:server:Start', 1) == nil and lastNote(1) == Lang:t('error.hourly_limit'))
now = now + 3600000
rolls = { 2000, 0.99 }
check('and lifts after an hour', call(1, 'vanta-diving:server:Start', 1) ~= nil)
from(1, 'vanta-diving:server:Cancel')
Config.MaxCoralPerHour = limit

-- ── air ──
_G.source = 1
check('a new tank is empty', DV.Air(1) == 0)
useable.diving_gear(1)
check('putting the gear on gets the server\'s air', lastSent('vanta-diving:client:UseGear', 1).args[1] == 0)
useable.diving_fill(1)
check('no tube, no air', DV.Air(1) == 0 and lastNote(1) == Lang:t('error.need_otube'))
give(1, 'diving_fill', 1)
useable.diving_fill(1)
check('a tube fills the tank, and the server takes it', DV.Air(1) == Config.OxygenLevel and count(1, 'diving_fill') == 0)
check('the client is told how much', lastSent('vanta-diving:client:Air', 1).args[1] == Config.OxygenLevel)
give(1, 'diving_fill', 1)
useable.diving_fill(1)
check('a tank that isn\'t empty can\'t be filled (the tube is kept)', count(1, 'diving_fill') == 1 and DV.Air(1) == Config.OxygenLevel)
from(1, 'vanta-diving:server:Breathe', 150)
check('the client reports the air it used', DV.Air(1) == 150)
from(1, 'vanta-diving:server:Breathe', 9999)
check('but can\'t raise it', DV.Air(1) == 150)
from(1, 'vanta-diving:server:Breathe', -50)
from(1, 'vanta-diving:server:Breathe', 0 / 0)
check('nor send nonsense', DV.Air(1) == 0)
useable.diving_fill(1)
check('an empty tank can be filled again', DV.Air(1) == Config.OxygenLevel and count(1, 'diving_fill') == 0)
_G.source = nil

-- ── selling ──
give(2, 'dendrogyra_coral', 3, 1)
give(2, 'dendrogyra_coral', 4, 2)
give(2, 'antipatharia_coral', 2, 3)
pos[2] = at(Config.SellLocations[1].coords, 40)
now = now + 1000
check('no selling away from the buyer (qb sold from anywhere)', call(2, 'vanta-diving:server:Sell', 'dendrogyra_coral', 1) == false and B.PlayerData.money.cash == 0)
now = now + 1000
_G.source = 2 net['qb-diving:server:SellCorals']() _G.source = nil
check('not with the old sell event either', count(2, 'dendrogyra_coral') == 7 and B.PlayerData.money.cash == 0)
pos[2] = at(Config.SellLocations[1].coords)
local list = call(2, 'vanta-diving:server:PriceList')
check('the buyer lists your coral at the server\'s prices', #list == 2 and list[1].count == 7 and list[1].price == 70 and list[2].price == 50)
for _, bad in ipairs({ -1, 0, 1.5, 'x', 0 / 0 }) do
    now = now + 1000
    call(2, 'vanta-diving:server:Sell', 'dendrogyra_coral', bad)
end
check('bad amounts sell nothing', B.PlayerData.money.cash == 0 and count(2, 'dendrogyra_coral') == 7)
now = now + 1000
call(2, 'vanta-diving:server:Sell', 'diving_gear', 1)
check('only coral can be sold', B.PlayerData.money.cash == 0)
now = now + 1000
call(2, 'vanta-diving:server:Sell', 'dendrogyra_coral', 2)
check('2 coral: no bonus, server price', B.PlayerData.money.cash == 140 and count(2, 'dendrogyra_coral') == 5)
now = now + 1000
rolls = { 10 }
call(2, 'vanta-diving:server:Sell', 'dendrogyra_coral', 5)
check('5 coral across slots: the server\'s bonus (10%)', count(2, 'dendrogyra_coral') == 0 and B.PlayerData.money.cash == 140 + 385)
call(2, 'vanta-diving:server:Sell', 'antipatharia_coral', 1)
check('selling is rate limited', count(2, 'antipatharia_coral') == 2)
now = now + 1000
_G.source = 2 net['qb-diving:server:SellCorals']() _G.source = nil
check('the old sell-all event at the buyer sells it all', count(2, 'antipatharia_coral') == 0 and B.PlayerData.money.cash == 140 + 385 + 100)
check('the bonus tiers', DV.Price('antipatharia_coral', 1) == 50 and (function() rolls = { 20 } return DV.Price('antipatharia_coral', 20) == 1200 end)())

-- ── cleanup ──
_G.source = 1 handlers.playerDropped() _G.source = nil
check('dropping out is handled', true)
check('A is used', A ~= nil)

-- ── every client file compiles (FiveM Lua: backtick hashes and compound operators rewritten) ──
for _, file in ipairs({ 'client/main.lua', 'lib/client.lua', 'lib/zones.lua', 'config.lua', 'fxmanifest.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    local fn, err = load(src, '@' .. file, 't', {})
    check('compiles: ' .. file, fn ~= nil, err)
end

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua', 'lib/client.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do
        check('English has ' .. key, Lang:t(key) ~= key)
    end
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
