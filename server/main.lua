-- vanta-diving server. It decides everything that gives items or money: clients only ask. The server picks
-- the active dive site and keeps which coral is gone, times collecting each one at its spot, rolls what you
-- get, alerts the police, keeps the air in your tank, and buys coral at its own prices.

Core = exports['vanta-core']:GetCoreObject()

local INV = 'vanta-inventory'
local area = math.random(1, #Config.CoralLocations) -- the active dive site
local picked = {}   -- [coral index] = true: gone from the active site
local claimed = {}  -- [coral index] = src: being collected right now
local pending = {}  -- [src] = { coral, startedAt, duration }
local hourly = {}   -- [citizenid] = { ms, ... }
local tanks = {}    -- [citizenid] = seconds of air
local alertAt = {}  -- [src] = ms
local lastSell = {} -- [src] = ms

-- Prices are rolled once when the server starts (like qb-diving), then fixed
local prices = {}
for _, t in ipairs(Config.CoralTypes) do prices[t.item] = math.random(t.price[1], t.price[2]) end

local DV = {}
Diving = DV -- for the tests

local function now() return GetGameTimer() end

local function notify(src, key, kind, subs)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

local function near(src, coords, reach)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - vector3(coords.x, coords.y, coords.z)) <= reach
end

local function citizenid(src)
    local Player = Core.Functions.GetPlayer(src)
    return Player and Player.PlayerData.citizenid, Player
end

-- ── Inventory ──────────────────────────────────────────────────────────────

local function inv()
    if GetResourceState(INV) ~= 'started' then return nil end
    return exports[INV]
end

local function itemBox(src, item, kind, amount)
    TriggerClientEvent('vanta-inventory:client:ItemBox', src, Core.Shared.Items[item], kind, amount)
end

function DV.Count(src, item)
    local i = inv()
    if not i or not i:HasItem(src, item, 1) then return 0 end
    return tonumber(i:GetItemCount(src, item)) or 0
end

function DV.Give(src, item, amount)
    local i = inv()
    if not i or amount < 1 then return false end
    if not i:AddItem(src, item, amount, false, false, 'vanta-diving') then return false end
    itemBox(src, item, 'add', amount)
    return true
end

--- Takes up to `amount`, slot by slot (vanta-inventory's RemoveItem works on one slot). Returns how many.
function DV.Take(src, item, amount)
    local i = inv()
    if not i or not i:HasItem(src, item, 1) then return 0 end
    local taken = 0
    for _, slot in ipairs(i:GetItemsByName(src, item) or {}) do
        if taken >= amount then break end
        local n = math.min(amount - taken, slot.amount or 0)
        if n > 0 and i:RemoveItem(src, item, n, slot.slot, 'vanta-diving') then taken = taken + n end
    end
    if taken > 0 then itemBox(src, item, 'remove', taken) end
    return taken
end

-- ── The dive site ──────────────────────────────────────────────────────────

function DV.Area() return area, picked end

--- Moves to another site (never the same one) once all coral is gone.
function DV.Rotate()
    local count = #Config.CoralLocations
    local nextArea = math.random(1, count)
    if count > 1 and nextArea == area then nextArea = nextArea % count + 1 end
    area, picked, claimed, pending = nextArea, {}, {}, {}
    TriggerClientEvent('vanta-diving:client:Area', -1, area, picked)
end

local function siteDone()
    for i = 1, #Config.CoralLocations[area].coral do
        if not picked[i] then return false end
    end
    return true
end

Core.Functions.CreateCallback('vanta-diving:server:GetArea', function(_, cb)
    cb(area, picked)
end)

-- ── Police ─────────────────────────────────────────────────────────────────

local function maybeAlert(src)
    local t = now()
    if alertAt[src] and t - alertAt[src] < Config.AlertCooldown * 1000 then return end
    if math.random() > Config.CopsChance then return end
    alertAt[src] = t
    TriggerEvent(Config.PoliceAlertEvent, src, Lang:t('info.cop_msg'), Config.CoralLocations[area].area)
end

-- ── Collecting coral: start, then finish after the server's time ───────────

local function coralsThisHour(cid)
    local kept, t = {}, now()
    for _, at in ipairs(hourly[cid] or {}) do
        if t - at < 3600000 then kept[#kept + 1] = at end
    end
    hourly[cid] = kept
    return #kept
end

--- Starts collecting coral number `coral` of the active site. Returns the duration in ms, or nil.
function DV.Start(src, coral)
    local cid = citizenid(src)
    if not cid then return nil end
    local spot = type(coral) == 'number' and Config.CoralLocations[area].coral[coral]
    if not spot or picked[coral] then return nil end
    if claimed[coral] and claimed[coral] ~= src then return nil end
    local p = pending[src]
    if p and now() - p.startedAt < p.duration + 15000 then return nil end
    if not near(src, spot, Config.Reach.coral) then return nil end
    if Config.RequireGear and DV.Count(src, 'diving_gear') < 1 then
        notify(src, 'error.not_wearing', 'error')
        return nil
    end
    if coralsThisHour(cid) >= Config.MaxCoralPerHour then
        notify(src, 'error.hourly_limit', 'error')
        return nil
    end
    local duration = math.random(Config.PickTime[1], Config.PickTime[2])
    claimed[coral] = src
    pending[src] = { coral = coral, area = area, startedAt = now(), duration = duration }
    maybeAlert(src)
    return duration
end

--- Finishes it: same coral, same site, after the time, still at the spot.
function DV.Finish(src)
    local p = pending[src]
    pending[src] = nil
    if not p then return false end
    if claimed[p.coral] == src then claimed[p.coral] = nil end
    if p.area ~= area or picked[p.coral] then return false end
    if now() - p.startedAt < p.duration - 300 then return false end -- too soon: the client skipped the wait
    if not near(src, Config.CoralLocations[area].coral[p.coral], Config.Reach.coral) then return false end
    local kind = Config.CoralTypes[math.random(1, #Config.CoralTypes)]
    if not DV.Give(src, kind.item, math.random(kind.amount[1], kind.amount[2])) then
        notify(src, 'error.pockets_full', 'error')
        return false
    end
    local cid = citizenid(src)
    hourly[cid] = hourly[cid] or {}
    hourly[cid][#hourly[cid] + 1] = now()
    picked[p.coral] = true
    TriggerClientEvent('vanta-diving:client:Coral', -1, p.coral)
    if siteDone() then DV.Rotate() end
    return true
end

function DV.Cancel(src)
    local p = pending[src]
    pending[src] = nil
    if p and claimed[p.coral] == src then claimed[p.coral] = nil end
end

Core.Functions.CreateCallback('vanta-diving:server:Start', function(source, cb, coral)
    cb(DV.Start(source, coral))
end)

Core.Functions.CreateCallback('vanta-diving:server:Finish', function(source, cb)
    cb(DV.Finish(source))
end)

RegisterNetEvent('vanta-diving:server:Cancel', function() DV.Cancel(source) end)

-- ── Diving gear and air ────────────────────────────────────────────────────
-- The tank's air is kept here per character. The client counts it down underwater and reports it; the
-- server only ever lowers it, and only a diving_fill tube (taken by the server) fills it again.

function DV.Air(src)
    local cid = citizenid(src)
    return cid and (tanks[cid] or 0) or 0
end

function DV.Breathe(src, level)
    local cid = citizenid(src)
    level = tonumber(level)
    if not cid or not level or level ~= level then return end
    tanks[cid] = math.max(0, math.min(tanks[cid] or 0, math.floor(level)))
end

RegisterNetEvent('vanta-diving:server:Breathe', function(level) DV.Breathe(source, level) end)

function DV.Fill(src)
    local cid = citizenid(src)
    if not cid then return false end
    local air = tanks[cid] or 0
    if air > 0 then
        notify(src, 'error.oxygenlevel', 'error', { oxygenlevel = air })
        return false
    end
    if DV.Take(src, 'diving_fill', 1) ~= 1 then
        notify(src, 'error.need_otube', 'error')
        return false
    end
    tanks[cid] = Config.OxygenLevel
    TriggerClientEvent('vanta-diving:client:Air', src, tanks[cid])
    notify(src, 'success.tube_filled', 'success')
    return true
end

Core.Functions.CreateUseableItem('diving_gear', function(source)
    if DV.Count(source, 'diving_gear') < 1 then return end
    TriggerClientEvent('vanta-diving:client:UseGear', source, DV.Air(source))
end)

Core.Functions.CreateUseableItem('diving_fill', function(source)
    DV.Fill(source)
end)

-- ── Selling coral ──────────────────────────────────────────────────────────

local function atSeller(src)
    for _, loc in ipairs(Config.SellLocations) do
        if near(src, loc.coords, Config.Reach.sell) then return true end
    end
    return false
end

--- The price for `amount` coral, with the bonus for selling many at once (rolled here).
function DV.Price(item, amount)
    local total = prices[item] * amount
    local tiers = Config.BonusTiers
    for k, tier in ipairs(tiers) do
        if amount >= tier.minAmount and (k == #tiers or not tier.maxAmount or amount <= tier.maxAmount) then
            total = math.ceil(total + total * math.random(tier.minBonus, tier.maxBonus) / 100)
            break
        end
    end
    return total
end

function DV.PriceList(src)
    if not Core.Functions.GetPlayer(src) or not atSeller(src) then return nil end
    local list = {}
    for _, t in ipairs(Config.CoralTypes) do
        local count = DV.Count(src, t.item)
        if count > 0 then
            local data = Core.Shared.Items[t.item] or {}
            list[#list + 1] = { name = t.item, label = data.label or t.item, image = data.image, price = prices[t.item], count = count }
        end
    end
    return list
end

function DV.Sell(src, item, amount, batch)
    local t = now()
    if not batch then
        if lastSell[src] and t - lastSell[src] < 500 then return nil end
        lastSell[src] = t
    end
    local _, Player = citizenid(src)
    if not Player or type(item) ~= 'string' or not prices[item] then return nil end
    amount = tonumber(amount)
    if not amount or amount ~= math.floor(amount) or amount < 1 or amount > 100000 then return nil end -- whole numbers only (NaN fails too)
    if not atSeller(src) then return nil end
    local has = DV.Count(src, item)
    if has < 1 then
        notify(src, 'error.no_coral', 'error')
        return DV.PriceList(src)
    end
    local sold = DV.Take(src, item, math.min(amount, has))
    if sold < 1 then return DV.PriceList(src) end
    local price = DV.Price(item, sold)
    Player.Functions.AddMoney('cash', price, 'vanta-diving:sell')
    local label = Core.Shared.Items[item] and Core.Shared.Items[item].label or item
    notify(src, 'success.sold', 'success', { amount = sold, item = label, price = price })
    return DV.PriceList(src)
end

Core.Functions.CreateCallback('vanta-diving:server:PriceList', function(source, cb)
    cb(DV.PriceList(source) or false)
end)

Core.Functions.CreateCallback('vanta-diving:server:Sell', function(source, cb, item, amount)
    cb(DV.Sell(source, item, amount) or false)
end)

-- The old qb-diving "sell all my coral" event, through the same checks
RegisterNetEvent('qb-diving:server:SellCorals', function()
    local src, t = source, now()
    if lastSell[src] and t - lastSell[src] < 500 then return end
    lastSell[src] = t
    local any = false
    for _, c in ipairs(Config.CoralTypes) do
        local has = DV.Count(src, c.item)
        if has > 0 then
            any = true
            DV.Sell(src, c.item, has, true)
        end
    end
    if not any then notify(src, 'error.no_coral', 'error') end
end)

AddEventHandler('playerDropped', function()
    local src = source
    DV.Cancel(src)
    alertAt[src], lastSell[src] = nil, nil
end)
