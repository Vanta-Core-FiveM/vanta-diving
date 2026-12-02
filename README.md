# vanta-diving

Diving for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-diving.

- **Dive sites:** one site is active at a time, shown on the map. When all its coral has been collected, the
  site moves somewhere else for everyone.
- **Coral:** dive down to a coral spot and collect it for dendrogyra or antipatharia coral. Collecting coral may
  alert the police.
- **Diving gear:** use `diving_gear` to put the mask and tank on (or take them off). The tank holds
  `Config.OxygenLevel` seconds of air, shown on screen underwater. Use a `diving_fill` tube to fill an empty tank.
- **Coral buyer:** a man on the beach buys coral. A Vanta UI panel lists what you carry with the price; pick how
  many to sell. Selling 5 or more at once pays a bonus.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core)
- [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory)
- [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target) (optional: without it, or with
  `setr UseTarget false`, you get `[E]` prompts)
- [vanta-policejob](https://github.com/Vanta-Core-FiveM/vanta-policejob) for police alerts (optional)
- interact-sound for the breathing sounds (optional)

No PolyZone or progressbar needed. The items (`diving_gear`, `diving_fill`, `dendrogyra_coral`,
`antipatharia_coral`) are in vanta-core's `shared/items.lua`.

## Installation

Put this folder in your `resources` directory and add, after `vanta-core` and `vanta-inventory`:

```cfg
ensure vanta-diving
```

It also answers to the `qb-diving` name. Settings are in `config.lua`: sites, coral types, amounts and prices,
bonus tiers, times, the police chance, `Config.RequireGear` and `Config.MaxCoralPerHour`.

### For other resources

Police alerts are sent on the server as
`TriggerEvent('vanta-policejob:server:Alert', source, message, coords)` (change `Config.PoliceAlertEvent` for
another police resource). The old `qb-diving:server:SellCorals` event still works (sells all your coral) and goes
through the same checks as the buyer.

## Security

The server decides everything that gives items or money. A client can only ask:

- **The site:** the server picks it and keeps which coral is gone. It only accepts coral of the active site that
  is still there, and one diver at a time per coral.
- **Collecting:** started on the server, which checks you're at the coral and carry diving gear, picks the time,
  and only finishes after it has passed while you're still there. The coral type and amount are rolled on the
  server. Full pockets leave the coral where it is.
- **Police:** rolled on the server (`Config.CopsChance`), at most once a minute per diver, with the site's
  coordinates.
- **Air:** kept on the server per character. The client counts it down and reports it; the server only lets it
  go down. A tube is taken by the server before the tank is filled, and only an empty tank can be filled.
- **Hourly limit:** `Config.MaxCoralPerHour` per character (survives relogging).
- **Selling:** only at the buyer, only coral, only whole amounts you carry, at the server's price and bonus,
  rate limited.

### Changes from qb-diving

- **Free coral:** `qb-diving:server:TakeCoral` gave coral to any client, from anywhere, as often as it was sent.
  Nothing checked the distance, the time, or that the coral was still there. The client also chose the site and
  coral numbers, so it could force the site to move for everyone, crash the event with a bad number, or mark
  coral as "not picked" again.
- **Fake police alerts:** `qb-diving:server:CallCops` sent an alert with whatever coordinates a client gave to
  every on-duty officer, and a phone alert to every player on the server. Anyone could spam it. Alerts now come
  only from the server, when coral is actually collected.
- **Selling from anywhere:** `qb-diving:server:SellCorals` had no distance check, and it paid even when removing
  the coral failed.
- **Air for free:** the client filled the tank, then asked the server to remove the tube. Skipping that second
  event kept the tube for the next fill.
- Coral could be collected without diving gear.
- A new coral buyer was spawned every time you loaded a character, and when the site moved, the old coral target
  zones weren't removed (they were removed by the wrong name), so old sites kept their prompts.
- Phone alerts went to every player, not just the police, and the 911 chat message used the chat resource.
- InteractSound was required for the breathing sound; it's optional now.
- Replaced: PolyZone (box zones are in `lib/zones.lua`), the `[E]` loops (vanta-target, or prompts), and the
  progressbar (built in).

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives, a fake Vanta Core and a fake inventory (78 checks: the removed
coral, police and tube events, the server's site, collecting only at the active site's coral with gear, timing
and distance, one diver per coral, the server's rolls, police alerts and their cooldown, full pockets, the site
moving, the hourly limit, air (filling, only going down, bad values), selling with bad amounts, items and
distances, bonus tiers, the old sell event, plus every client file compiling and every text key existing). The
page's script is checked with `node --check html/app.js`, and `html/index.html` opens in a normal browser with
sample data.

## Credits

Based on qb-diving by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-diving (see LICENSE).
