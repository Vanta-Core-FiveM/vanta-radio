# vanta-radio

Handheld radio for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core) on
[pma-voice](https://github.com/AvarianKnight/pma-voice). Forked from qb-radio.

- **Radio:** use the `radio` item (or set `Config.OpenKey`) to open a Vanta UI handheld radio: type a frequency
  on the keypad, join, step channels up and down, change the volume, power off.
- **Channels:** 0.01 to `Config.MaxFrequency` (500) in steps of 0.01.
- **Restricted channels:** 1 to 10 (and their sub-channels, 1.01 to 10.99) for on-duty police and EMS by
  default. Restrict by job name, job type (`leo`, `ems`) or gang in `Config.RestrictedChannels`.
- Dropping the radio, going down or going off duty takes you off the channel.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core)
- [pma-voice](https://github.com/AvarianKnight/pma-voice) (started before this resource)
- [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory) and a `radio` item in
  `vanta-core/shared/items.lua`

## Installation

Put this folder in your `resources` directory and add, after `vanta-core` and `pma-voice`:

```cfg
ensure vanta-radio
```

It also answers to the `qb-radio` name. Settings are in `config.lua`.

### For other resources

```lua
exports['vanta-radio']:IsRadioOn()            -- client
TriggerClientEvent('qb-radio:onRadioDrop', src) -- takes them off the radio (the server also checks every few seconds)
```

## Security

The server decides who is on which channel. The radio asks the server to join; the server checks the radio
item (from vanta-inventory), that the player isn't down, the channel range, and the job, duty or gang for
restricted channels, then moves the player with `pma-voice`'s `setPlayerRadio`.

A client can also call pma-voice's own `pma-voice:setPlayerRadio` event directly, so:

- every 0.01 step of a restricted channel gets a server check with pma-voice's `addChannelCheck`, and
- every `Config.CheckInterval` (3 s) the server checks everyone on a channel (from pma-voice's `radioChannel`
  state) and takes off anyone without a radio, who is down, who lost access to a restricted channel, or who is
  on a channel off the 0.01 grid.

### Changes from qb-radio

1. **Anyone could listen in on police and EMS sub-channels:** only whole channels 1-10 were checked on the
   server, so 1.5 or 2.25 were open to everyone (and the client let anyone join them).
2. **The radio item was only checked on the client:** anyone could join any open channel with pma-voice's
   event without owning a radio, and keep listening after dropping it.
3. **Restricted access was only re-checked on the client:** someone who went off duty or got fired stayed on the
   police channel until they left it themselves.
4. Death and last stand were checked on the client only.
5. Jobs were matched by name only, so `leo`-type jobs (sheriff) couldn't use the police channels.
6. Replaced the qb page (radio images and its script) with the Vanta UI; no external files or CDNs.

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives and a fake pma-voice (44 checks: restricted channels and
sub-channels through pma-voice's own event, job types and duty, the radio item, being kicked for dropping the
radio, going off duty or down, off-grid channels, bad input, the rate limit, gang channels, leaving, the item).

## Credits

Based on qb-radio by the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-radio (see LICENSE).
