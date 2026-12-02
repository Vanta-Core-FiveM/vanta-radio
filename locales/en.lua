local Translations = {
    error = {
        not_on_radio = "You're not connected to a signal",
        restricted_channel = 'You can not connect to this signal!',
        invalid_radio = 'This frequency is not available.',
        you_on_radio = "You're already connected to this channel",
        no_radio = "You don't have a radio",
        cant_use = "You can't use the radio right now",
        slow_down = 'Slow down',
    },
    success = {
        joined_radio = "You're connected to: %{channel}",
    },
    info = {
        you_leave = 'You left the channel.',
        command = 'Open Radio',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
