# CurseForge listing

Copy-ready text for the CurseForge project form. Keep it aligned with README.md
and the released version.

## Project fields

| Field | Value |
| --- | --- |
| Name | Hunter Tools Forever |
| Project ID | 1880333 |
| Class | Addons |
| Main category | Hunter. Keep it identical to the TOC `## Category`. |
| Additional categories | Buffs & Debuffs, Combat (CurseForge allows up to 4; unrelated ones can send the project back for changes). |
| Relations | Dyre's Toolkit (`dyres-toolkit`), Dyre's Buff Reminders (`dyres-buff-reminders`), Dyre's Debuff Tracker (`dyres-debuff-tracker`), and Dyre's Threat and Combat Tools (`dyres-threat-and-combat-tools`): required dependencies, set by each CI upload; add them by hand on any file uploaded through the website. |
| Author shown | Dyre, set through the CurseForge account's username |
| License | MIT License |
| Logo | artwork/hunter-tools-forever-logo.png (1024 x 1024) |
| Source | https://github.com/Dyres-Addons/HunterToolsForever |
| Issues | https://github.com/Dyres-Addons/HunterToolsForever/issues |
| Donation | Ko-fi, https://ko-fi.com/dyre_janelle (the project's Donation field) |

## Summary

Your whole Hunter kit in one place: pet feeding, pet macros and renaming, an aspect bar, reminders, ammo count, chimes, procs, sting and crowd control timers, and a swing timer. For WoW: Forever and Classic Era.

## Screenshots

Upload these from `artwork/screenshots/`, with these captions:

| File | Title | Caption |
| --- | --- | --- |
| gallery-low-food-warning.png | The feeding button | One click feeds your pet. The face shows its mood, and the red glow means you're low on food. |
| gallery-unhappy-pet.png | A hungry pet | The button glows red when your pet is Unhappy. Hover over it for your pet's damage, loyalty, and diet. |
| gallery-stop-trying-to-make-me-fat.png | Wellington has had enough | Turn on Conserve food, and your pet tells you when it's full. Write your own messages, too. |
| gallery-food-list.png | The food list | Everything in your bags your pet eats, and how much happiness it gives. Drag foods to choose which goes first. |
| gallery-missing-pet-and-aspect.png | No pet, no aspect | Forgot your pet or your aspect? Each gets a glowing icon, and one click fixes it. |
| gallery-pet-died.png | One click brings your pet back | When your pet dies, click the Pet reminder to revive it. If it's dismissed, the same click calls it. |
| forever-hunter-aspect-bar.png (Dyre's Buff Reminders) | Aspect bar | A button for each aspect you know. The one that's up has a gold border. |
| hunter-swing-timer.jpg (Dyre's Threat and Combat Tools) | Swing timer | The red end of the bar is Auto Shot's cast, so hold still while you're in it. |
| range-states.png (Dyre's Threat and Combat Tools) | Range box | One look tells you if you're too far, in range, in the dead zone, or in melee. |

Still wanted: stings on several mobs.

## Description

Paste this with the description editor in Markdown mode. Pasted into the rich
text editor, the headings, bullets, and bold show as raw, escaped markdown.

```markdown
I play a Hunter, and I wanted everything that takes in one place: the pet, the aspects, the ammo, the stings, and the shots. Hunter Tools Forever is that place. It feeds your pet, keeps your pet macros, shows your aspects, reminders, procs, and timers, and you control all of it from one page: `/htf`.

Some of it comes from five of my other AddOns, and the CurseForge app installs all five with Hunter Tools Forever: Dyre's Toolkit, Dyre's Buff Reminders, Dyre's Debuff Tracker, Dyre's Threat and Combat Tools, and Dyre's Sounds. Each one does one job well and works on every class that needs it, and Hunter Tools Forever brings them together as an integrated suite that gives Hunters the tools they need for the best experience possible. The whole suite's settings show right on Hunter Tools Forever's pages. Each part has its own on/off switch on Hunter Tools Forever's main page, so you can turn on only what you want without disabling them in the AddOn list.

### Pet feeding
- **One click, or one key, feeds your pet.** The feeding button finds the food in your bags your pet eats and picks the lowest-level one that still gives the most happiness, so your good food lasts.
- **See your pet's mood.** The button has the face you know from the pet frame and a green, yellow, or red border. Hover over it for your pet's damage, loyalty, and diet.
- **Know when something's wrong.** The button glows red when your pet is Unhappy, and when you're down to your last 5 pieces of food. Pick any number up to 40, or turn it off.
- **The food list** (right-click the button) shows every food you carry that your pet eats, and how much happiness each one gives. Click one to feed it, drag them to choose which goes first, or check **Pet food** to use only the ones you pick. Food that gives you a buff is never used unless you check it.
- **Conserve food** stops the button from feeding a pet that's already Happy. Write your own messages for it, with your pet's name in them, and it picks one at random. My favorite is *Wellington says "Stop trying to make me fat!"*

### Pet macros
Turn on the ones you want, and they show up in your character's macros, ready for your action bars.
- **! Pet Heal** calls your pet, revives it, or heals it, whichever it needs. Shift or right-click always revives.
- **! Send Pet** casts Hunter's Mark, sends your pet to attack, and sets it to Assist. Shift moves your pet to where you click.
- **! Pet Back Off** calls your pet back and sets it to Passive. Shift makes it stay and guard that spot.
- **! Disengage** stops your attacks, casts Disengage, and sets your pet to Passive.
- **! Feed Pet** feeds the same food as the button.

### Pet name
- Click **Rename my pet** in the settings, or type `/htf rename_pet Fluffy`. On Forever you can do it as often as you like. Classic Era gives you one rename per pet, so there it asks first.

### Aspects, reminders, ammo, and warnings, with Dyre's Buff Reminders installed
- The **aspect bar** has a button for each aspect you know, so you can swap with one click.
- An icon shows when you have **no aspect on** or **no pet out**, and a click fixes it.
- Your **ammo count** shows your arrows or bullets, and it turns red when you run low.
- **Weapon stone** and **Weapon oil** show a red icon when your melee weapon has none on and you carry one you can use. **Well Fed** does the same while you have no food buff, and it's off until you turn it on.
- A **low mana warning** tells you to drink before the next fight. It's off until you turn it on.
- A **low health warning** tells you to heal up before the next fight. It's off until you turn it on too.

### Chimes and procs, with Dyre's Buff Reminders installed
- **Cooldown chimes** play a sound just before Feign Death, Freezing Trap, Rapid Fire, and your other key abilities are ready.
- Arcs and a sound tell you when **Mongoose Bite** or **Counterattack** is ready, and when **Quick Shots** comes up.

### Stings, traps, and crowd control, with Dyre's Debuff Tracker installed
- Timer bars show your **Serpent Sting** and **Immolation Trap** on every mob.
- Timer bars show your **Scare Beast** and **Wyvern Sting** too, and your group can get a message when you use your crowd control, **Freezing Trap** included.

### Swing timer, with Dyre's Threat and Combat Tools installed
- A bar for your **Auto Shot** and melee swings, with a box that tells you if you're in range.
- It shows when moving would delay your next shot, and where an Aimed Shot would.
- A warning tells you when **Growl** is on autocast in a group you don't tank.

### Moving things
- Type `/dyre unlock`, or click Dyre's Toolkit's minimap button, and drag the feeding button, its messages, and the bars where you want them. `/dyre lock` locks them again.

### Profiles
- Your settings are part of your Dyre's Toolkit profile. Copy them from another character, or export and import them as one line of text.

### Commands
- `/htf` opens the settings.
- `/htf food` opens the food list.
- `/htf rename_pet <name>` renames your pet.
- `/huntertools` does the same as `/htf`, in case another AddOn uses `/htf`.

### What gets installed with it
- Dyre's Toolkit is the home of all my AddOns. The feeding button and macros need it, and the CurseForge app installs it for you.
- Dyre's Buff Reminders, Dyre's Debuff Tracker, and Dyre's Threat and Combat Tools come with it for the parts marked above. If one is missing, the rest still works, and its page tells you what to install.
- Dyre's Sounds comes with Dyre's Buff Reminders, which plays its sounds through it.

### Compatibility
For WoW: Forever 1.60.1 and Classic Era 1.15.9.

Questions, ideas, or bugs? Tell me in the comments.

Dyre's AddOns are free. If you enjoy them, you can support them on Ko-fi:

[![Buy Me a Coffee at ko-fi.com](https://raw.githubusercontent.com/Dyres-Addons/DyresToolkit/main/artwork/kofi-button.png)](https://ko-fi.com/dyre_janelle)

Source, issues, and license (MIT): https://github.com/Dyres-Addons/HunterToolsForever
```
