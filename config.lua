Config = Config or {}

-- Target (vanta-target) is used when it's installed; set `setr UseTarget false` for [E] prompts instead.
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

-- ── Diving gear ────────────────────────────────────────────────────────────
Config.OxygenLevel = 200        -- seconds of air in a full tank (a diving_fill tube fills an empty tank)
Config.RemoveDivingGear = false -- take the mask and tank off when the air runs out
Config.RequireGear = true       -- you must carry diving_gear to collect coral

-- ── Coral ──────────────────────────────────────────────────────────────────
Config.PickTime = { 2000, 5000 } -- ms to collect one coral (the server picks)
Config.MaxCoralPerHour = 40      -- corals collected per character per hour
Config.CoralZone = { length = 3.0, width = 3.0, heading = 100.0 }

-- Police: the chance a collected coral alerts them (sent with vanta-policejob's alert event), at most once per
-- player per AlertCooldown seconds. qb-diving's two client-side rolls came to about one in six.
Config.CopsChance = 0.17
Config.AlertCooldown = 60
Config.PoliceAlertEvent = 'vanta-policejob:server:Alert'

-- One dive site is active at a time (the server picks it). When all its coral is gone, it moves to another.
Config.CoralLocations = {
    {
        label = 'Location 1',
        area = vector3(-2838.8, -376.1, 3.55),
        coral = {
            vector3(-2849.25, -377.58, -40.23),
            vector3(-2838.43, -363.63, -39.45),
            vector3(-2887.04, -394.87, -40.91),
            vector3(-2808.99, -385.56, -39.32),
        },
    },
    {
        label = 'Location 2',
        area = vector3(-3288.2, -67.58, 2.79),
        coral = {
            vector3(-3275.03, -38.58, -19.21),
            vector3(-3273.73, -76.0, -26.81),
            vector3(-3346.53, -50.4, -35.84),
        },
    },
    {
        label = 'Location 3',
        area = vector3(-3367.24, 1617.89, 1.39),
        coral = {
            vector3(-3388.01, 1635.88, -39.41),
            vector3(-3354.19, 1549.3, -38.21),
            vector3(-3326.04, 1636.43, -40.98),
        },
    },
    {
        label = 'Location 4',
        area = vector3(3002.5, -1538.28, -27.36),
        coral = {
            vector3(2978.05, -1509.07, -24.96),
            vector3(3004.42, -1576.95, -29.36),
            vector3(2951.65, -1560.69, -28.36),
        },
    },
    {
        label = 'Location 5',
        area = vector3(3421.58, 1975.68, 0.86),
        coral = {
            vector3(3421.69, 1976.54, -50.64),
            vector3(3424.07, 1957.46, -53.04),
            vector3(3434.65, 1993.73, -49.84),
            vector3(3415.42, 1965.25, -52.04),
        },
    },
    {
        label = 'Location 6',
        area = vector3(2720.14, -2136.28, 0.74),
        coral = {
            vector3(2724.0, -2134.95, -19.33),
            vector3(2710.68, -2156.06, -18.63),
            vector3(2702.84, -2139.29, -18.51),
            vector3(2736.27, -2153.91, -20.88),
        },
    },
    {
        label = 'Location 7',
        area = vector3(536.69, 7253.75, 1.69),
        coral = {
            vector3(542.31, 7245.37, -30.01),
            vector3(528.21, 7223.26, -29.51),
            vector3(510.36, 7254.97, -32.11),
            vector3(525.37, 7259.12, -30.51),
        },
    },
}

-- What a coral can be. amount: how many one coral gives; price: cash each, rolled once when the server starts.
Config.CoralTypes = {
    { item = 'dendrogyra_coral', amount = { 1, 3 }, price = { 70, 100 } },
    { item = 'antipatharia_coral', amount = { 1, 4 }, price = { 50, 70 } },
}

-- Selling more at once pays a bonus (percent, rolled by the server). The last tier has no maximum.
Config.BonusTiers = {
    { minAmount = 5, maxAmount = 10, minBonus = 5, maxBonus = 10 },
    { minAmount = 11, maxAmount = 15, minBonus = 10, maxBonus = 15 },
    { minAmount = 16, minBonus = 15, maxBonus = 20 },
}

Config.SellLocations = {
    { coords = vector4(-1684.13, -1068.91, 13.15, 100.0), model = 'a_m_m_salton_01', length = 3.0, width = 3.0 },
}

-- How close (metres) the server wants you to be. A little more than the zones, for lag.
Config.Reach = {
    coral = 5.0,
    sell = 4.0,
}
