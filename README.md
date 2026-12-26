# ZoneTimer Redux

ZoneTimer Redux is a rewrite of the original [ZoneTimer](https://www.curseforge.com/wow/addons/zonetimer) by kani__. It tracks the amount of time you spend in each zone and the gold you earn there.

Updated to work on most versions of World of Warcraft.

## Features

- Tracks time spent in each zone
- Tracks gold earned in each zone
- Per-character and account-wide data views
- Zone tally with time and gold totals, sortable by time or gold
- Milestone notifications for time (30m, 1h, 2h, 3h, 5h, then every 10h up to 200h) and gold (every 1,000g; on Forever 1g, 5g, 10g, 25g, 50g, then every 100g)
- Window themes
- Settings in Options -> AddOns -> Zone Timer Redux

## Commands

- `/zt` - Toggle the timer window
- `/zt tally` - Open the zone tally
- `/ztt` - Same as `/zt tally`
- `/zt pause` - Pause the timer
- `/zt resume` - Resume the timer
- `/zt help` - Show available commands

## Moving from ZoneTimer

1. Close World of Warcraft.
2. In `WTF/Account/<YourAccount>/SavedVariables/`, copy `ZoneTimer.lua` and rename the copy to `ZoneTimerRedux.lua`, replacing the existing file.
3. Start the game. Don't run both addons at the same time.

---

Found a bug or have a suggestion? Open an issue on [GitHub](https://github.com/Alniarez/zone-timer-redux/issues) or leave a comment on CurseForge.

More addons: [CurseForge](https://www.curseforge.com/members/alniarez/projects)
