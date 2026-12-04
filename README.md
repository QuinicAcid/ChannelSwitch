<img src="media/logo.png" alt="ChannelSwitch logo" width="160">

# ChannelSwitch

Switch chat channels with the Tab key. No mouse needed.

Open the chat box and press **Tab**, and the channel changes. Press **Shift+Tab** to go backward. It works even when you've already started typing, and your text stays put.

![Pressing Tab switches from Say to Guild to Yell](media/preview.png)

## Features

- Cycles through Say, Party, Raid, Instance, Guild, and Yell
- Includes your numbered channels (General, Trade, LocalDefense, and any others you've joined) if they're ticked in your chat window's channel settings
- Also cycles through the people you've whispered this session, most recent first, including Battle.net (Real ID) whispers
- Skips channels you can't use right now, such as Raid when you're solo
- Keeps your typed text when you switch
- Leaves slash-command autocomplete alone, so Tab still completes commands like /guild
- No settings, no saved data, no slash commands to learn. The whisper list lives in memory only and starts fresh each time you log in

## Customizing

To change the order of the built-in channels, edit the `ORDER` list at the top of `ChannelSwitch.lua`. The same file has `MAX_TELLS` if you want to remember more or fewer whisper targets (the default is 10).

## Compatibility

Works in both WoW: Forever (Interface 16001) and retail World of Warcraft (Interface 120107, patch 12.1.7). The same download covers both; the game picks the right version on its own. Forever is new and its addon API is still changing, so please report anything that breaks after a patch.

## Feedback

If something breaks or Tab does something weird, let me know in the comments. It helps if you tell me what you were doing, which other chat addons you run, and what BugSack says. Forever is still new, so I expect a few rough edges, and I'd rather hear about them than have you quietly uninstall it. Ideas are welcome too.

## License

MIT. Made by Quinic.

---

### Changelog

**1.0.9**

Updated for retail patch 12.1.7. No other changes.

**1.0.8**

Added the logo and screenshots, and set up automatic releases to CurseForge, Wago and WoWInterface. No changes in game.

**1.0.7**

Party and Raid now follow your own group, not an instance group the game put you in. Channel names are matched exactly, so a channel whose name only starts with another's is no longer mixed up with it. Tab now passes slash commands on to other addons that complete them, and with only one choice to cycle to, Tab now switches to it when you're not already there.

**1.0.6**

Pressing Tab through your recent whispers does a little less work.

**1.0.5**

ChannelSwitch now works in retail World of Warcraft as well as WoW: Forever, from the same download. It also keeps up better with newer versions of the game's chat box, so whispers are remembered more reliably.

**1.0.4**

ChannelSwitch now has its own icon in the addon list, a speech bubble, so it's easy to spot.

**1.0.3**
- Tab and Shift+Tab cycle chat channels, including your numbered channels
- Recent whisper targets join the cycle (this session only, nothing saved)
- Works while you're typing, and your text stays put
- Tab also takes you out of a whisper
