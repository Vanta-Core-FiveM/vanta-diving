-- vanta-diving client: the dive site blips and coral spots, the diving gear and its air, and the coral buyer.
-- It only shows things and asks: the server says which site is active and which coral is gone, how long
-- collecting takes, what you get, how much air is in your tank and what you're paid.

local area = 0          -- the active site (from the server)
local picked = {}       -- [coral] = true
local zoneNames = {}    -- target zones of the active site
local promptZones = {}  -- [E] zones (all of them; the coral ones are switched off when the site moves)
local blips = {}
local sellersMade = false
local busy = false
local prompt = nil

local gear = { mask = 0, tank = 0, on = false, gen = 0 }
local air = 0           -- seconds of air, as the server last said (counted down here underwater)

-- ── Zones: target, or [E] prompts ──────────────────────────────────────────

local function boxZone(name, loc, length, width, heading, minZ, maxZ, label, icon, action, canInteract, text)
    if Config.UseTarget then
        exports['vanta-target']:AddBoxZone(name, vector3(loc.x, loc.y, loc.z), length, width, {
            name = name, heading = heading, minZ = minZ, maxZ = maxZ,
        }, {
            options = { { icon = icon, label = label, action = function() CreateThread(action) end, canInteract = canInteract } },
            distance = 2.5,
        })
        return nil
    end
    local zone = Zones.AddBox(loc, length, width, { heading = heading, minZ = minZ, maxZ = maxZ },
        function(z) z.active = true end, function(z) z.active = false end)
    zone.prompt = { action = action, canInteract = canInteract, text = text }
    promptZones[#promptZones + 1] = zone
    return zone
end

local function watchPrompts()
    CreateThread(function()
        while true do
            local current = nil
            for _, zone in ipairs(promptZones) do
                if zone.active and not zone.off and not busy and (not zone.prompt.canInteract or zone.prompt.canInteract()) then
                    current = zone
                    break
                end
            end
            if current ~= (prompt and prompt.zone) then
                if current then
                    prompt = { zone = current }
                    exports['vanta-core']:DrawText(current.prompt.text, 'left')
                else
                    prompt = nil
                    exports['vanta-core']:HideText()
                end
            end
            if prompt then
                if IsControlJustReleased(0, 38) then
                    exports['vanta-core']:HideText()
                    local action = prompt.zone.prompt.action
                    prompt = nil
                    CreateThread(action)
                    Wait(500)
                end
                Wait(0)
            else
                Wait(250)
            end
        end
    end)
end

-- ── Collecting coral ───────────────────────────────────────────────────────

local function takeCoral(k)
    if busy or picked[k] then return end
    busy = true
    local duration = Core.Functions.TriggerCallback('vanta-diving:server:Start', k)
    if not duration then
        busy = false
        return
    end
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    Util.Progress({
        name = 'take_coral',
        label = Lang:t('info.collecting_coral'),
        duration = duration,
        anim = { dict = 'weapons@first_person@aim_rng@generic@projectile@thermal_charge@', clip = 'plant_floor', flags = 16 },
        disableMovement = true,
        disableCarMovement = true,
    }, function()
        FreezeEntityPosition(ped, false)
        Core.Functions.TriggerCallback('vanta-diving:server:Finish')
        busy = false
    end, function()
        FreezeEntityPosition(ped, false)
        TriggerServerEvent('vanta-diving:server:Cancel')
        busy = false
    end)
end

local function clearSite()
    for _, name in ipairs(zoneNames) do exports['vanta-target']:RemoveZone(name) end
    zoneNames = {}
    for _, zone in ipairs(promptZones) do
        if zone.coral then zone.off = true end
    end
    for _, blip in pairs(blips) do if DoesBlipExist(blip) then RemoveBlip(blip) end end
    blips = {}
end

local function setSite(newArea, newPicked)
    if Config.UseTarget then while GetResourceState('vanta-target') ~= 'started' do Wait(100) end end
    clearSite()
    area, picked = newArea, newPicked or {}
    local site = Config.CoralLocations[area]
    if not site then return end

    local radius = AddBlipForRadius(site.area.x, site.area.y, site.area.z, 100.0)
    SetBlipRotation(radius, 0)
    SetBlipColour(radius, 47)
    blips.radius = radius
    local label = AddBlipForCoord(site.area.x, site.area.y, site.area.z)
    SetBlipSprite(label, 597)
    SetBlipDisplay(label, 4)
    SetBlipScale(label, 0.7)
    SetBlipColour(label, 0)
    SetBlipAsShortRange(label, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Lang:t('info.diving_area'))
    EndTextCommandSetBlipName(label)
    blips.label = label

    local Z = Config.CoralZone
    for k, v in ipairs(site.coral) do
        local name = ('vanta_diving_coral_%d_%d'):format(area, k)
        local open = function() return not picked[k] and not busy end
        local zone = boxZone(name, v, Z.length, Z.width, Z.heading, v.z - 3.0, v.z + 2.0, Lang:t('info.collect_coral'), 'fas fa-water',
            function() takeCoral(k) end, open, Lang:t('info.collect_coral_dt'))
        if zone then zone.coral = true else zoneNames[#zoneNames + 1] = name end
    end
end

RegisterNetEvent('vanta-diving:client:Area', function(newArea, newPicked)
    CreateThread(function() setSite(newArea, newPicked) end)
end)

RegisterNetEvent('vanta-diving:client:Coral', function(k)
    picked[k] = true
end)

-- ── Coral buyer (the page) ─────────────────────────────────────────────────

local function openCounter()
    local list = Core.Functions.TriggerCallback('vanta-diving:server:PriceList')
    if not list then return end
    if #list == 0 then return Util.Notify(Lang:t('error.no_coral'), 'error') end
    SetNuiFocus(true, true)
    Util.Ui('open', { items = list, labels = {
        title = Lang:t('info.sell_coral'),
        subtitle = Lang:t('ui.subtitle'),
        sell = Lang:t('ui.sell'),
        each = Lang:t('ui.each'),
        empty = Lang:t('error.no_coral'),
        amount = Lang:t('ui.amount'),
    } })
end

RegisterNUICallback('sell', function(data, cb)
    if type(data) ~= 'table' then return cb({}) end
    local list = Core.Functions.TriggerCallback('vanta-diving:server:Sell', data.item, data.amount)
    cb({ items = list or nil })
end)

RegisterNUICallback('close', function(_, cb)
    SetNuiFocus(false, false)
    Util.Ui('close', {})
    cb('ok')
end)

local function makeSellers()
    if sellersMade then return end -- once (qb-diving added a new buyer every time you loaded a character)
    sellersMade = true
    if Config.UseTarget then while GetResourceState('vanta-target') ~= 'started' do Wait(100) end end
    for i, loc in ipairs(Config.SellLocations) do
        local model = Util.LoadModel(loc.model)
        if model then
            local ped = CreatePed(0, model, loc.coords.x, loc.coords.y, loc.coords.z - 1.0, loc.coords.w, false, false)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetModelAsNoLongerNeeded(model)
            if Config.UseTarget then
                exports['vanta-target']:AddTargetEntity(ped, {
                    options = { { icon = 'fas fa-dollar-sign', label = Lang:t('info.sell_coral'), action = function() CreateThread(openCounter) end } },
                    distance = 2.0,
                })
            end
        end
        if not Config.UseTarget then
            local c = loc.coords
            boxZone('vanta_diving_seller_' .. i, c, loc.length, loc.width, c.w, c.z - 1.5, c.z + 1.5, nil, nil, openCounter, nil, Lang:t('info.sell_coral_dt'))
        end
    end
end

-- ── Diving gear ────────────────────────────────────────────────────────────

local function sound(name)
    if GetResourceState('interact-sound') == 'started' then TriggerServerEvent('InteractSound_SV:PlayOnSource', name, 0.25) end
end

local function deleteGear()
    for _, key in ipairs({ 'mask', 'tank' }) do
        if gear[key] ~= 0 then
            DetachEntity(gear[key], false, true)
            DeleteEntity(gear[key])
            gear[key] = 0
        end
    end
end

local function gearAnim()
    if Util.LoadAnimDict('clothingshirt') then
        TaskPlayAnim(PlayerPedId(), 'clothingshirt', 'try_shirt_positive_d', 8.0, 1.0, -1, 49, 0, false, false, false)
    end
end

local function attach(modelName, bone, x, y, z)
    local ped = PlayerPedId()
    local model = Util.LoadModel(modelName)
    if not model then return 0 end
    local obj = CreateObject(model, 1.0, 1.0, 1.0, true, true, false)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, bone), x, y, z, 180.0, 90.0, 0.0, true, true, false, false, 2, true)
    SetModelAsNoLongerNeeded(model)
    return obj
end

local function gearOff(notifyText)
    local ped = PlayerPedId()
    SetEnableScuba(ped, false)
    SetPedMaxTimeUnderwater(ped, 50.0)
    gear.on = false
    deleteGear()
    TriggerServerEvent('vanta-diving:server:Breathe', air)
    if notifyText then Util.Notify(notifyText) end
end

local function breathe()
    gear.gen = gear.gen + 1
    local gen = gear.gen -- a newer countdown (gear off and on again) replaces this one
    CreateThread(function()
        local reported = air
        while gear.on and gear.gen == gen do
            if IsPedSwimmingUnderWater(PlayerPedId()) then
                air = air - 1
                if air % 10 == 0 and air <= 90 and air > 0 then sound('breathdivingsuit') end
                if air == 60 then Util.Notify(Lang:t('warning.oxygen_one_minute'), 'error') end
                if air <= 0 then
                    air = 0
                    local ped = PlayerPedId()
                    if Config.RemoveDivingGear then deleteGear() end
                    SetEnableScuba(ped, false)
                    SetPedMaxTimeUnderwater(ped, 1.0)
                    gear.on = false
                    Util.Notify(Lang:t('warning.oxygen_running_out'), 'error')
                    TriggerServerEvent('vanta-diving:server:Breathe', 0)
                    return
                end
                if reported - air >= 10 then
                    reported = air
                    TriggerServerEvent('vanta-diving:server:Breathe', air)
                end
            end
            Wait(1000)
        end
    end)
end

RegisterNetEvent('vanta-diving:client:Air', function(level) air = tonumber(level) or 0 end)

-- Using the diving_gear item: put it on (with the air the server says is in the tank), or take it off
RegisterNetEvent('vanta-diving:client:UseGear', function(level)
    if busy then return end
    local ped = PlayerPedId()
    if gear.on then
        busy = true
        gearAnim()
        Util.Progress({ name = 'remove_gear', label = Lang:t('info.pullout_suit'), duration = 5000 }, function()
            ClearPedTasks(ped)
            gearOff(Lang:t('success.took_out'))
            sound(nil)
            busy = false
        end, function() ClearPedTasks(ped) busy = false end)
        return
    end
    air = tonumber(level) or 0
    if air <= 0 then return Util.Notify(Lang:t('error.need_otube'), 'error') end
    if IsPedSwimming(ped) or IsPedInAnyVehicle(ped, false) then return Util.Notify(Lang:t('error.not_standing_up'), 'error') end
    busy = true
    gearAnim()
    Util.Progress({ name = 'equip_gear', label = Lang:t('info.put_suit'), duration = 5000 }, function()
        deleteGear()
        gear.tank = attach('p_s_scuba_tank_s', 24818, -0.25, -0.25, 0.0)
        gear.mask = attach('p_d_scuba_mask_s', 12844, 0.0, 0.0, 0.0)
        SetEnableScuba(ped, true)
        SetPedMaxTimeUnderwater(ped, 2000.0)
        gear.on = true
        ClearPedTasks(ped)
        sound('breathdivingsuit')
        busy = false
        breathe()
    end, function() ClearPedTasks(ped) busy = false end)
end)

-- Air left, on screen while underwater with the gear on
CreateThread(function()
    while true do
        if gear.on and air > 0 and IsPedSwimmingUnderWater(PlayerPedId()) then
            SetTextFont(4)
            SetTextScale(0.0, 0.45)
            SetTextDropshadow(1, 0, 0, 0, 255)
            SetTextEdge(1, 0, 0, 0, 255)
            SetTextOutline()
            BeginTextCommandDisplayText('STRING')
            AddTextComponentSubstringPlayerName(Lang:t('info.air', { seconds = air }))
            EndTextCommandDisplayText(0.45, 0.90)
            Wait(0)
        else
            Wait(500)
        end
    end
end)

-- ── Start ──────────────────────────────────────────────────────────────────

local function load()
    local a, p = Core.Functions.TriggerCallback('vanta-diving:server:GetArea')
    setSite(a, p)
    makeSellers()
end

RegisterNetEvent('Vanta:Client:OnPlayerLoaded', function() CreateThread(load) end)

RegisterNetEvent('Vanta:Client:OnPlayerUnload', function()
    if gear.on then gearOff() end
end)

CreateThread(function()
    if LocalPlayer.state.isLoggedIn then load() end
    if not Config.UseTarget then watchPrompts() end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    deleteGear()
    clearSite()
    SetNuiFocus(false, false)
end)
