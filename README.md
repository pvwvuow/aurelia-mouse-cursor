# Mouse Cursor: Aurelia

![Mouse Cursor: Aurelia](docs/banner.png)

An animated mouse cursor for every class in World of Warcraft: drawn light that follows your mouse and answers your clicks. No pictures standing on the screen, no clutter; each cursor is built from what its class does.

## What it does

- **17 cursors for all 13 classes.** Mage and Death Knight have one for each spec.
- **Automatic:** every character gets the cursor of its own class (and spec). Or click any class in the settings window and keep that one everywhere.
- **Yours to trim:** each cursor is made of 4 to 6 parts (the Paladin's wing, its hammer, the Druid's Moonfire, the blood on a Blood Death Knight's path...). Switch off the ones you do not want.
- **It answers you:** a click does something, holding a button does something else, letting go after a long hold something more.
- Size and brightness, hide the game's own arrow (with a helper for clients where it will not hide), only in combat, hide while you turn the camera, a minimap button.
- **Light:** at rest a cursor is drawn about 30 times a second, and it draws more sparingly when the frame rate is low. Parts that are switched off cost nothing.
- Every setting is kept: for every character, after the game is closed, and when the addon is updated.

## The cursors

| Class | Cursor |
| --- | --- |
| Warrior | the point of a sword; a click cuts the screen, three blows are a combo |
| Paladin | a wing of light, a ribbon of light on the path, a hammer on a click |
| Hunter | a sight that never turns: four arrowheads that close in while you hold still |
| Rogue | three blades round the click point, combo points, poison, smoke |
| Priest | a halo and a wheel of rays; a click is a Holy Nova |
| Shaman | lightning orbs and arcs; a click is a chain lightning |
| Mage | Arcane: a star with its charges and missiles. Fire: a living flame. Frost: the heart of a small snowstorm |
| Warlock | fel fire in shadow, tendrils, two captured souls |
| Druid | leaves on the wind, fireflies; a click calls Moonfire down |
| Death Knight | Blood, Frost and Unholy rune circles: blood on the path, frost on the glass, a swarm of plague flies |
| Monk | jade mist and ripples on water |
| Demon Hunter | two fel cuts and embers |
| Evoker | dragon scales and an empower ring |

## Use

`/mca` opens the settings (so does the button at the minimap; right-click it to turn the cursor on or off).

Other commands: `/mca on`, `/mca off`, `/mca look <name>` (`/mca look auto` goes back to your class), `/mca scale 0.5-2`, `/mca intensity 0.1-1`, `/mca arrow test`, `/mca center`, `/mca reset`, `/mca status`.

## Game versions

One download for every current client: Retail (Midnight 12.1.5 / 12.1.7), Mists Classic 5.5.4, Titan Reforged 3.80.2, TBC Anniversary 2.5.6, Classic Era 1.15.9 and WoW Forever 1.60.1. The settings window shows the classes your game version has on the ring and the others under it; every cursor can be used on every version.

## Install

Get it from CurseForge, or take the zip of a [release](../../releases) and put the folder `MouseCursorAurelia` into `Interface/AddOns`. Keep the folder's name: the game keeps the settings under it.

## For developers

`sh ci/test.sh` runs the static checks and every simulator test (`tests/t*.lua`, Lua 5.4, a small fake of the game's UI). The pictures are in `Textures.zip`. A new `## Version:` in `MouseCursorAurelia.toc` on `main` releases to CurseForge and GitHub (`ci/release.py`).

MIT license. Part of [Aurelia](https://github.com/pvwvuow/aurelia-emote-wheel).
