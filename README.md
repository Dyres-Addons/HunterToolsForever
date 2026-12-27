# Hunter Tools Forever

Your whole Hunter kit in one place, for WoW: Forever and Classic Era: pet feeding,
pet macros and renaming, and, with the other Dyre's AddOns, an aspect bar,
reminders, an ammo count, chimes, procs, sting and crowd control timers, and a
swing timer. Type `/htf` for the settings.

## Feeding button

Shows while your pet is out. The face and the border are its mood: green for
Happy, yellow for Content, red for Unhappy. A click, or the "Feed your pet" key,
feeds it. Right-click opens the food list.

- It uses the lowest-level food that still gives the most happiness, and the
  smallest stack of it first. Once you drag a food in the list, your order
  counts instead.
- Foods marked "Pet food" are the only ones it uses, for the pets that eat them.
  Food with a buff and quest items are used only when marked.
- It glows red when your pet is Unhappy, and when you are low on food (5 left at
  first, up to 40, 0 is off).
- "Conserve food" keeps it from feeding a Happy pet, with a message of your own.
- You can't feed a pet in combat. That is the game's rule.

One feeding gives happiness 10 times over 20 seconds. How much depends on your
pet's level minus the food's item level:

| Food below your pet | Happiness each time |
| --- | --- |
| Less than 10 levels | 35 |
| 10 to 19 levels | 17 |
| 20 to 29 levels | 8 |
| 30 levels or more | Your pet refuses it |

## Macros

Off at first, one switch each: "! Pet Heal", "! Send Pet", "! Pet Back Off",
"! Disengage", and "! Feed Pet".

## Commands

| Command | What it does |
| --- | --- |
| `/htf` | Opens the settings |
| `/htf food` | Opens or closes the food list |
| `/htf rename_pet <name>` | Renames your pet (up to 12 letters, no spaces) |

The settings page also has a button for the rename. `/huntertools` works the same, in case another AddOn uses `/htf`.

## The other Dyre's AddOns

The feeding button needs [Dyre's Toolkit](https://github.com/Dyres-Addons/DyresToolkit).
Reminders, the aspect bar, ammo, weapon stone, oil, and food reminders, the low mana and low health warnings, chimes, and procs come from
Dyre's Buff Reminders; the DoT
tracker and crowd control from Dyre's Debuff Tracker; the swing timer and the
pet taunt warning from Dyre's Threat and Combat Tools. Their Hunter settings show
on this AddOn's pages. The CurseForge app installs them all.

The low mana warning tells you to drink before the next fight. The low health
warning tells you to heal up first. Both are off until you turn them on.

## Support

Dyre's AddOns are free. If you enjoy them, you can support them on Ko-fi: https://ko-fi.com/dyre_janelle

## License

MIT. See [LICENSE](LICENSE).
