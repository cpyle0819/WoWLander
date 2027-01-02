# WoWLander

Shows your ZSA Moonlander on screen as your action bar in World of Warcraft: Forever.

![WoWLander in game](docs/screenshot.png)

## Features

- Every key shows its label and the ability on it, using your own Moonlander layout
- Drag to pick up abilities, click to place or swap them, right-click to discard
- Hold Shift, Ctrl or Alt to see and use that layer, and drop abilities on it. Faded keys have nothing of their own there
- Cooldowns, charges, range, procs and cast effects work like the default action bar
- Drop an ability on an empty key to bind it
- Keys that open a panel, such as the map or spellbook, show its icon and tooltip
- Click a key to use its ability or open its panel
- Blizzard's menu, bags and XP bar stay, without the extra action slots
- Keys light up gold while pressed (turn off under **Options > AddOns > WoWLander**)
- Move and scale it in Edit Mode

## Requirements

- World of Warcraft: Forever on Windows
- A ZSA Moonlander with a layout from [Oryx](https://configure.zsa.io)
- [Keymapp](https://www.zsa.io/keymapp), with its API turned on in the settings (port 50051)
- [PowerShell 7](https://aka.ms/powershell)

Keymapp and PowerShell are only used by the helper, which reads the layout from your keyboard. Without it, WoWLander shows a standard QWERTY layout.

## Install

1. Download this repo (**Code > Download ZIP**) and unzip it.
2. Copy the `WoWLander` folder into `World of Warcraft\_forever_\Interface\AddOns`.
3. Plug in your Moonlander and open Keymapp.
4. Run `helper\Play-WoWLander.cmd`. It syncs your layout and starts the game.

Run it again whenever you flash a new layout. Otherwise you can start WoW as usual.

### Helper options

The helper uses the Oryx layer named `Game`, or your first layer if there isn't one. To use another layer or game folder:

```
Play-WoWLander.cmd -Layer "Gaming" -GameDir "D:\World of Warcraft\_forever_"
```

## WoWLander: Warrior

An optional add-on that sets up comfortable key bindings for Warriors. Copy the `WoWLander_Warrior` folder next to `WoWLander`, then turn on **Auto manage layout** under **Options > AddOns > WoWLander > WoWLander: Warrior**.

- Replaces your current layout with one for each stance, and restores yours when you turn it off
- Places new abilities as you learn them, including in the stances your talents open up (Vanguard puts Charge in Defensive Stance)
- Works around your WASD keys, and keeps Tab, Space, B and any key that opens a panel (such as C for your character) as they are
- A and D strafe, the mouse wheel changes stance, and Shift + wheel zooms

Keys it manages can't be edited by hand. You can still place things on the others.

## Commands

| Command | |
|---|---|
| `/wowlander off` | Bring back the default action bar |
| `/wowlander on` | Show the keyboard |
| `/wowlander reset` | Reset position and scale |
| `/wowlander layout` | Show which layout is loaded |

## Good to know

- Abilities can't be moved during combat.
- Movement and jump keys only work from the keyboard. They appear faded.
