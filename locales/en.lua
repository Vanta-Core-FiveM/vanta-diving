local Translations = {
    error = {
        ['canceled'] = 'Canceled',
        ['not_wearing'] = 'You need diving gear for that ..',
        ['no_coral'] = "You don't have any coral to sell..",
        ['not_standing_up'] = 'You need to be standing up to put on the diving gear',
        ['need_otube'] = 'You need an oxygen tube to fill your empty diving gear',
        ['oxygenlevel'] = 'the gear level is %{oxygenlevel} must be 0%',
        ['pockets_full'] = 'Your pockets are full',
        ['hourly_limit'] = "You've collected enough coral for this hour, come back later",
    },
    success = {
        ['took_out'] = 'You took your wetsuit off',
        ['tube_filled'] = 'The tube has been filled successfully',
        ['sold'] = 'You sold %{amount} %{item} for $%{price}',
    },
    info = {
        ['collecting_coral'] = 'Collecting coral',
        ['diving_area'] = 'Diving Area',
        ['collect_coral'] = 'Collect coral',
        ['collect_coral_dt'] = '[E] - Collect Coral',
        ['sell_coral'] = 'Sell Coral',
        ['sell_coral_dt'] = '[E] - Sell Coral',
        ['put_suit'] = 'Put on a diving suit',
        ['pullout_suit'] = 'Pull out a diving suit ..',
        ['cop_msg'] = 'This coral may be stolen',
        ['cop_title'] = 'Illegal diving',
        ['air'] = 'Air: %{seconds}s',
    },
    warning = {
        ['oxygen_one_minute'] = 'You have less than 1 minute of air remaining',
        ['oxygen_running_out'] = 'Your diving gear is running out of air',
    },
    ui = {
        ['subtitle'] = 'Buys coral, no questions asked',
        ['sell'] = 'Sell',
        ['each'] = 'each',
        ['amount'] = 'Amount',
    },
    progress = {
        ['cancel_hint'] = '[X] Cancel',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
